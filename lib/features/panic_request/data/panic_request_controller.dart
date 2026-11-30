import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_exception.dart';
import '../domain/panic_request.dart';
import 'panic_outbox.dart';
import 'panic_request_repository.dart';

sealed class SubmitOutcome {
  const SubmitOutcome();
}

/// El backend registró la solicitud.
class SubmitSent extends SubmitOutcome {
  const SubmitSent(this.result);
  final PanicRequestResult result;
}

/// No se pudo enviar ahora; quedó guardada y se reintentará con el mismo id.
class SubmitQueued extends SubmitOutcome {
  const SubmitQueued(this.reason);
  final String reason;
}

/// El backend la rechazó: hay que corregir los datos.
class SubmitRejected extends SubmitOutcome {
  const SubmitRejected(this.message);
  final String message;
}

/// Envía solicitudes de seguridad y mantiene la cola local (Drift) de las que
/// no pudieron enviarse por falta de conexión.
class PanicRequestController extends ChangeNotifier {
  PanicRequestController({
    required PanicRequestRepository repository,
    required PanicOutbox outbox,
    required String? Function() ownerId,
    Duration? retryInterval,
    DateTime Function()? now,
    String Function()? newId,
  })  : _repository = repository,
        _outbox = outbox,
        _ownerId = ownerId,
        _retryInterval = retryInterval,
        _now = now ?? DateTime.now,
        _newId = newId ?? (() => const Uuid().v4());

  final PanicRequestRepository _repository;
  final PanicOutbox _outbox;

  /// Id de la cuenta con sesión activa, o nulo si no hay sesión.
  final String? Function() _ownerId;
  final Duration? _retryInterval;
  final DateTime Function() _now;
  final String Function() _newId;

  final Set<String> _inFlight = {};
  List<OutboxEntry> _entries = const [];
  String? _entriesOwner;
  Timer? _timer;
  bool _retrying = false;

  List<OutboxEntry> get queued =>
      _entries.where((e) => !e.isRejected).toList(growable: false);
  List<OutboxEntry> get rejected =>
      _entries.where((e) => e.isRejected).toList(growable: false);

  String newRequestId() => _newId();

  /// Hora en la que el pasajero confirma el envío.
  DateTime activationTime() => _now();

  /// Tras iniciar o restaurar sesión: carga la cola de esa cuenta y reintenta.
  Future<void> onSessionStarted() async {
    await _reload();
    await retryQueued();
  }

  /// Al cambiar la sesión: si la cola cargada es de otra cuenta (o ya no hay
  /// sesión), detiene el temporizador y limpia la memoria. Lo guardado en el
  /// teléfono se conserva para su dueño.
  void onSessionChanged() {
    final owner = _ownerId();
    if (_entriesOwner == null || owner == _entriesOwner) return;
    _timer?.cancel();
    _timer = null;
    _entries = const [];
    _entriesOwner = null;
    notifyListeners();
  }

  /// Guarda la solicitud en la cola local y la envía. Si el envío falla por
  /// red, servidor o sesión, queda guardada con el mismo id y la misma hora.
  Future<SubmitOutcome> submit(PanicDraft draft) async {
    final owner = _ownerId();
    if (owner == null) {
      return const SubmitRejected(
          'Tu sesión no está activa. Inicia sesión para enviar la solicitud.');
    }
    await _outbox.add(owner, draft);
    await _reload();
    return _send(owner, draft, interactive: true);
  }

  /// Reintenta las solicitudes en cola de la cuenta activa, de la más antigua
  /// a la más reciente. Se detiene al primer fallo de conexión o si la sesión
  /// cambia de cuenta.
  Future<void> retryQueued() async {
    if (_retrying) return;
    final owner = _ownerId();
    if (owner == null) return;
    _retrying = true;
    try {
      final pending = (await _outbox.all(owner)).where((e) => !e.isRejected);
      for (final entry in pending) {
        if (_ownerId() != owner) break;
        final outcome = await _send(owner, entry.draft, interactive: false);
        if (outcome is SubmitQueued) break;
      }
    } finally {
      _retrying = false;
    }
  }

  Future<void> dismissRejected(String id) async {
    final owner = _ownerId();
    if (owner == null) return;
    await _outbox.remove(owner, id);
    await _reload();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<SubmitOutcome> _send(String owner, PanicDraft draft,
      {required bool interactive}) async {
    if (!_inFlight.add(draft.id)) {
      return const SubmitQueued('La solicitud ya se está enviando.');
    }
    try {
      // Sin ningún await entre esta comprobación y la lectura del token en
      // ApiClient: la petición solo sale con la sesión de su dueño.
      if (_ownerId() != owner) {
        return const SubmitQueued(
            'La sesión cambió. Se enviará cuando su dueño vuelva a entrar.');
      }
      final result = await _repository.send(draft);
      await _outbox.remove(owner, draft.id);
      await _reload();
      return SubmitSent(result);
    } on ApiException catch (e) {
      await _outbox.recordAttempt(owner, draft.id);
      if (_isRetryable(e)) {
        await _reload();
        return SubmitQueued(_queuedReason(e));
      }
      if (interactive) {
        await _outbox.remove(owner, draft.id);
      } else {
        await _outbox.markRejected(owner, draft.id, e.message);
      }
      await _reload();
      return SubmitRejected(e.message);
    } finally {
      _inFlight.remove(draft.id);
    }
  }

  /// Red, tiempo agotado, respuesta ilegible (el envío es idempotente por id),
  /// errores del servidor, sesión expirada (401) y límite de peticiones (429)
  /// se reintentan; el resto es un rechazo.
  bool _isRetryable(ApiException e) {
    if (e.kind != ApiFailureKind.http) return true;
    final status = e.statusCode ?? 0;
    return status >= 500 || status == 401 || status == 408 || status == 429;
  }

  String _queuedReason(ApiException e) {
    if (e.isUnauthorized) {
      return 'Tu sesión expiró. Se enviará cuando vuelvas a iniciar sesión.';
    }
    return 'No pudimos enviarla ahora. La enviaremos automáticamente cuando '
        'haya conexión.';
  }

  Future<void> _reload() async {
    final owner = _ownerId();
    if (owner == null) return;
    final loaded = await _outbox.all(owner);
    if (_ownerId() != owner) return;
    _entries = loaded;
    _entriesOwner = owner;
    _syncTimer();
    notifyListeners();
  }

  void _syncTimer() {
    final interval = _retryInterval;
    if (interval == null) return;
    if (queued.isEmpty) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(interval, (_) => retryQueued());
    }
  }
}
