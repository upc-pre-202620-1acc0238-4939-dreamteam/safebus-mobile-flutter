import 'package:flutter/foundation.dart';

import '../../../core/location/location_gateway.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/secure_store.dart';
import '../domain/active_journey.dart';
import '../domain/separation_detector.dart';
import 'journey_repository.dart';

const String activeJourneyStorageKey = 'safebus.activeJourney';
const String pendingJourneyEndStorageKey = 'safebus.pendingJourneyEnd';

/// Claves por cuenta (`sub` del JWT). Las claves sin sufijo son de la versión
/// anterior, sin dueño: ya no se leen.
String activeJourneyKey(String ownerId) =>
    '$activeJourneyStorageKey.${Uri.encodeComponent(ownerId)}';
String pendingJourneyEndKey(String ownerId) =>
    '$pendingJourneyEndStorageKey.${Uri.encodeComponent(ownerId)}';

/// La sesión cambió de cuenta en medio de una operación.
class _SessionChanged implements Exception {
  const _SessionChanged();
}

/// Estado del viaje activo de la cuenta con sesión: se persiste en
/// almacenamiento seguro por cuenta y se recupera al reabrir la app o volver
/// a iniciar sesión. Nunca expone ni opera sobre datos de otra cuenta.
class JourneyController extends ChangeNotifier {
  JourneyController({
    required JourneyRepository repository,
    required SecureStore store,
    required LocationGateway location,
    required String? Function() ownerId,
    DateTime Function()? now,
  })  : _repository = repository,
        _store = store,
        _location = location,
        _ownerId = ownerId,
        _now = now ?? DateTime.now;

  final JourneyRepository _repository;
  final SecureStore _store;
  final LocationGateway _location;

  /// Id de la cuenta con sesión activa, o nulo si no hay sesión.
  final String? Function() _ownerId;
  final DateTime Function() _now;

  ActiveJourney? _current;
  LocationAccess _locationAccess = LocationAccess.granted;
  bool _busy = false;
  String? _error;
  String? _notice;

  /// Cuenta a la que pertenece lo que hay en memoria, y contador que invalida
  /// las operaciones en curso cuando esa cuenta deja de ser la activa.
  String? _stateOwner;
  int _epoch = 0;

  ActiveJourney? get current => _current;
  LocationAccess get locationAccess => _locationAccess;
  bool get busy => _busy;
  String? get error => _error;

  /// Aviso informativo (por ejemplo, que el viaje terminó automáticamente).
  String? get notice => _notice;
  bool get hasActiveJourney => _current != null;

  /// Al cambiar la sesión: si lo que hay en memoria es de otra cuenta (o ya
  /// no hay sesión), lo descarta y anula las operaciones en curso. Lo guardado
  /// en el teléfono se conserva para su dueño. Debe registrarse antes que los
  /// oyentes que leen [current] (p. ej. el fin automático).
  void onSessionChanged() {
    final owner = _stateOwner;
    if (owner == null || owner == _ownerId()) return;
    _current = null;
    _stateOwner = null;
    _locationAccess = LocationAccess.granted;
    _busy = false;
    _error = null;
    _notice = null;
    _epoch++;
    notifyListeners();
  }

  bool _isSame(String owner, int epoch) =>
      _epoch == epoch && _ownerId() == owner;

  /// Se llama tras iniciar o restaurar sesión: reintenta los fines pendientes
  /// de esa cuenta y recupera su viaje guardado.
  Future<void> onSessionStarted() async {
    final owner = _ownerId();
    if (owner == null) return;
    _stateOwner = owner;
    final epoch = _epoch;
    await flushPendingEnd();
    if (!_isSame(owner, epoch) || _current != null) return;
    final key = activeJourneyKey(owner);
    final raw = await _store.read(key);
    if (raw == null || !_isSame(owner, epoch)) return;
    final ActiveJourney journey;
    try {
      journey = ActiveJourney.decode(raw);
    } on Object {
      await _store.delete(key);
      return;
    }
    final access = await _location.check();
    if (!_isSame(owner, epoch)) return;
    _current = journey;
    _locationAccess = access;
    notifyListeners();
  }

  Future<bool> start(String busQrCode) async {
    if (_busy) return false;
    final owner = _ownerId();
    if (owner == null) return false;
    _stateOwner = owner;
    final epoch = _epoch;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await flushPendingEnd();
      // Sin await entre esta comprobación y la lectura del token en ApiClient.
      if (!_isSame(owner, epoch)) return false;
      final journey = await _repository.start(busQrCode);
      // El viaje ya existe en el backend: se guarda para su dueño aunque la
      // sesión haya cambiado, y lo recupera cuando vuelva a entrar.
      await _store.write(activeJourneyKey(owner), journey.encode());
      if (!_isSame(owner, epoch)) return false;
      _current = journey;
      _notice = null;
      final access = await _location.request();
      if (!_isSame(owner, epoch)) return false;
      _locationAccess = access;
      return true;
    } on ApiException catch (e) {
      if (_isSame(owner, epoch)) _error = e.message;
      return false;
    } finally {
      if (_epoch == epoch) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  /// Fin manual: si falla por red el viaje sigue activo y se puede reintentar.
  Future<bool> endManually() async {
    final journey = _current;
    final owner = _stateOwner;
    if (journey == null || owner == null || _busy) return false;
    final epoch = _epoch;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.end(journey.journeyId, JourneyEndReason.manual);
      await _clearActive(owner);
      return true;
    } on ApiException catch (e) {
      if (_isTerminal(e)) await _clearActive(owner);
      if (_epoch != epoch) return false;
      _error = e.message;
      return !hasActiveJourney;
    } finally {
      if (_epoch == epoch) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  /// Gancho previo al cierre de sesión (todavía con la sesión de su dueño):
  /// termina el viaje con `SIGN_OUT` o, si no hay conexión, lo encola para
  /// enviarlo cuando esa cuenta vuelva a iniciar sesión.
  Future<void> endForSignOut() async {
    final journey = _current;
    final owner = _ownerId();
    if (journey == null || owner == null || _stateOwner != owner) return;
    final epoch = _epoch;
    final endedAt = _now();
    try {
      await _repository.end(journey.journeyId, JourneyEndReason.signOut);
    } on ApiException catch (e) {
      if (!_isTerminal(e)) {
        await _addPending(
          owner,
          PendingJourneyEnd(
            journeyId: journey.journeyId,
            reason: JourneyEndReason.signOut,
            endedAt: endedAt,
          ),
        );
      }
    }
    await _clearActive(owner);
    if (_epoch != epoch) return;
    _error = null;
    notifyListeners();
  }

  /// Reintenta los fines pendientes de la cuenta activa, del más antiguo al
  /// más reciente. Un fin se conserva si el fallo es de conexión, del
  /// servidor o de sesión (401), o si la sesión cambió de cuenta; solo otra
  /// respuesta 4xx de su propia cuenta lo descarta.
  Future<void> flushPendingEnd() async {
    final owner = _ownerId();
    if (owner == null) return;
    final key = pendingJourneyEndKey(owner);
    final raw = await _store.read(key);
    if (raw == null) return;
    final List<PendingJourneyEnd> pending;
    try {
      pending = PendingJourneyEnd.decodeList(raw);
    } on Object {
      await _store.delete(key);
      return;
    }
    for (final end in pending) {
      try {
        await _sendEnd(owner, end);
      } on _SessionChanged {
        return;
      } on ApiException catch (e) {
        if (!_isTerminal(e)) return;
      }
      await _removePending(owner, end.journeyId);
    }
  }

  /// Fin automático confirmado por [SeparationDetector]. Se envía con la hora
  /// en que empezó la separación; si no hay conexión queda pendiente con esa
  /// misma hora y se envía tras el siguiente arranque o inicio de sesión de
  /// su dueño.
  Future<void> endAutomatically(SeparationEvaluation separation) async {
    final journey = _current;
    final owner = _stateOwner;
    final since = separation.separatedSince;
    final distance = separation.distanceMeters;
    if (journey == null ||
        owner == null ||
        _ownerId() != owner ||
        _busy ||
        since == null ||
        distance == null) {
      return;
    }
    final end = PendingJourneyEnd(
      journeyId: journey.journeyId,
      reason: JourneyEndReason.automaticSeparation,
      endedAt: since,
      summary: SeparationSummary(
        distanceMeters: distance.round().clamp(1, 1 << 30),
        durationSeconds: separation.separatedFor.inSeconds.clamp(1, 1 << 30),
      ),
    );
    final epoch = _epoch;
    _busy = true;
    notifyListeners();
    try {
      await _sendEnd(owner, end);
    } on _SessionChanged {
      await _addPending(owner, end);
    } on ApiException catch (e) {
      if (!_isTerminal(e)) await _addPending(owner, end);
    }
    await _clearActive(owner);
    if (_epoch != epoch) return;
    _notice = 'Tu viaje terminó automáticamente porque te alejaste de la '
        'unidad.';
    _busy = false;
    notifyListeners();
  }

  void clearNotice() {
    if (_notice == null) return;
    _notice = null;
    notifyListeners();
  }

  /// Envía el fin con su hora original. Si el backend la rechaza
  /// (`INVALID_END_TIME`/`INVALID_END_SUMMARY`), reintenta con la hora del
  /// servidor y, si el resumen sigue siendo inválido, sin resumen.
  ///
  /// Antes de cada petición comprueba (sin await de por medio) que la sesión
  /// siga siendo de [owner]; si no, lanza [_SessionChanged] y nada sale con el
  /// token de otra cuenta.
  Future<void> _sendEnd(String owner, PendingJourneyEnd end) async {
    Future<void> send({DateTime? endedAt, SeparationSummary? summary}) {
      if (_ownerId() != owner) throw const _SessionChanged();
      return _repository.end(end.journeyId, end.reason,
          endedAt: endedAt, summary: summary);
    }

    try {
      await send(endedAt: end.endedAt, summary: end.summary);
    } on ApiException catch (e) {
      if (e.code != 'INVALID_END_TIME' && e.code != 'INVALID_END_SUMMARY') {
        rethrow;
      }
      try {
        await send(summary: end.summary);
      } on ApiException catch (e2) {
        if (e2.code != 'INVALID_END_SUMMARY') rethrow;
        await send();
      }
    }
  }

  Future<void> requestLocationAgain() async {
    _locationAccess = await _location.request();
    notifyListeners();
  }

  Future<void> openLocationSettings() => _location.openSettings();

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  /// Errores que no mejoran reintentando: el viaje ya no es de este usuario o
  /// la petición es inválida. Los de red, 5xx, 401 y 429 sí se reintentan.
  bool _isTerminal(ApiException e) {
    if (e.kind != ApiFailureKind.http) return false;
    final status = e.statusCode ?? 0;
    return status >= 400 &&
        status < 500 &&
        status != 401 &&
        status != 408 &&
        status != 429;
  }

  /// Borra el viaje activo guardado de [owner] y, si es el de la memoria, lo
  /// quita. Nunca toca el de otra cuenta.
  Future<void> _clearActive(String owner) async {
    if (_stateOwner == owner) _current = null;
    await _store.delete(activeJourneyKey(owner));
  }

  Future<List<PendingJourneyEnd>> _readPending(String owner) async {
    final raw = await _store.read(pendingJourneyEndKey(owner));
    if (raw == null) return [];
    try {
      return PendingJourneyEnd.decodeList(raw);
    } on Object {
      return [];
    }
  }

  Future<void> _writePending(
      String owner, List<PendingJourneyEnd> pending) async {
    final key = pendingJourneyEndKey(owner);
    if (pending.isEmpty) {
      await _store.delete(key);
    } else {
      await _store.write(key, PendingJourneyEnd.encodeList(pending));
    }
  }

  /// Agrega un fin pendiente de [owner] sin pisar los demás; si ya había uno
  /// del mismo viaje, lo reemplaza.
  Future<void> _addPending(String owner, PendingJourneyEnd end) async {
    final pending = await _readPending(owner)
      ..removeWhere((e) => e.journeyId == end.journeyId)
      ..add(end);
    await _writePending(owner, pending);
  }

  Future<void> _removePending(String owner, int journeyId) async {
    final pending = await _readPending(owner)
      ..removeWhere((e) => e.journeyId == journeyId);
    await _writePending(owner, pending);
  }
}
