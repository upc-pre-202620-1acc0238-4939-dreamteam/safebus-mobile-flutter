import 'package:flutter/foundation.dart';

import '../../../core/location/location_gateway.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/secure_store.dart';
import '../domain/active_journey.dart';
import 'journey_repository.dart';

const String activeJourneyStorageKey = 'safebus.activeJourney';
const String pendingJourneyEndStorageKey = 'safebus.pendingJourneyEnd';

/// Estado del viaje activo: se persiste en almacenamiento seguro y se recupera
/// al reabrir la app o volver a iniciar sesión.
class JourneyController extends ChangeNotifier {
  JourneyController({
    required JourneyRepository repository,
    required SecureStore store,
    required LocationGateway location,
    DateTime Function()? now,
  })  : _repository = repository,
        _store = store,
        _location = location,
        _now = now ?? DateTime.now;

  final JourneyRepository _repository;
  final SecureStore _store;
  final LocationGateway _location;
  final DateTime Function() _now;

  ActiveJourney? _current;
  LocationAccess _locationAccess = LocationAccess.granted;
  bool _busy = false;
  String? _error;

  ActiveJourney? get current => _current;
  LocationAccess get locationAccess => _locationAccess;
  bool get busy => _busy;
  String? get error => _error;
  bool get hasActiveJourney => _current != null;

  /// Se llama tras iniciar o restaurar sesión: reintenta fines pendientes y
  /// recupera el viaje guardado.
  Future<void> onSessionStarted() async {
    await flushPendingEnd();
    if (_current != null) return;
    final raw = await _store.read(activeJourneyStorageKey);
    if (raw == null) return;
    try {
      _current = ActiveJourney.decode(raw);
    } on Object {
      await _store.delete(activeJourneyStorageKey);
      return;
    }
    _locationAccess = await _location.check();
    notifyListeners();
  }

  Future<bool> start(String busQrCode) async {
    if (_busy) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final journey = await _repository.start(busQrCode);
      await _store.write(activeJourneyStorageKey, journey.encode());
      _current = journey;
      _locationAccess = await _location.request();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Fin manual: si falla por red el viaje sigue activo y se puede reintentar.
  Future<bool> endManually() async {
    final journey = _current;
    if (journey == null || _busy) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.end(journey.journeyId, JourneyEndReason.manual);
      await _clearActive();
      return true;
    } on ApiException catch (e) {
      if (_isTerminal(e)) {
        await _clearActive();
        _error = e.message;
      } else {
        _error = e.message;
      }
      return !hasActiveJourney;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Gancho previo al cierre de sesión: termina el viaje con `SIGN_OUT` o, si
  /// no hay conexión, lo encola para enviarlo tras el próximo inicio de sesión.
  Future<void> endForSignOut() async {
    final journey = _current;
    if (journey == null) return;
    final endedAt = _now();
    try {
      await _repository.end(journey.journeyId, JourneyEndReason.signOut);
    } on ApiException catch (e) {
      if (!_isTerminal(e)) {
        await _store.write(
          pendingJourneyEndStorageKey,
          PendingJourneyEnd(
            journeyId: journey.journeyId,
            reason: JourneyEndReason.signOut,
            endedAt: endedAt,
          ).encode(),
        );
      }
    }
    await _clearActive();
    _error = null;
    notifyListeners();
  }

  /// Reintenta el fin pendiente. Se conserva solo si el fallo es de conexión o
  /// del servidor; cualquier otra respuesta lo descarta.
  Future<void> flushPendingEnd() async {
    final raw = await _store.read(pendingJourneyEndStorageKey);
    if (raw == null) return;
    final PendingJourneyEnd pending;
    try {
      pending = PendingJourneyEnd.decode(raw);
    } on Object {
      await _store.delete(pendingJourneyEndStorageKey);
      return;
    }
    try {
      try {
        await _repository.end(pending.journeyId, pending.reason,
            endedAt: pending.endedAt);
      } on ApiException catch (e) {
        if (e.code != 'INVALID_END_TIME') rethrow;
        await _repository.end(pending.journeyId, pending.reason);
      }
      await _store.delete(pendingJourneyEndStorageKey);
    } on ApiException catch (e) {
      if (_isTerminal(e)) await _store.delete(pendingJourneyEndStorageKey);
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

  Future<void> _clearActive() async {
    _current = null;
    await _store.delete(activeJourneyStorageKey);
  }
}
