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
    Duration? retryInterval,
    DateTime Function()? now,
    String Function()? newId,
  })  : _repository = repository,
        _outbox = outbox,
        _retryInterval = retryInterval,
        _now = now ?? DateTime.now,
        _newId = newId ?? (() => const Uuid().v4());

  final PanicRequestRepository _repository;
  final PanicOutbox _outbox;
  final Duration? _retryInterval;
  final DateTime Function() _now;
  final String Function() _newId;

  final Set<String> _inFlight = {};
  List<OutboxEntry> _entries = const [];
  Timer? _timer;
  bool _retrying = false;

  List<OutboxEntry> get queued =>
      _entries.where((e) => !e.isRejected).toList(growable: false);
  List<OutboxEntry> get rejected =>
      _entries.where((e) => e.isRejected).toList(growable: false);

  String newRequestId() => _newId();

  /// Hora en la que el pasajero confirma el envío.
  DateTime activationTime() => _now();

  /// Tras iniciar o restaurar sesión: carga la cola y reintenta.
  Future<void> onSessionStarted() async {
    await _reload();
    await retryQueued();
  }

  /// Guarda la solicitud en la cola local y la envía. Si el envío falla por
  /// red, servidor o sesión, queda guardada con el mismo id y la misma hora.
  Future<SubmitOutcome> submit(PanicDraft draft) async {
    await _outbox.add(draft);
    await _reload();
    return _send(draft, interactive: true);
  }

  /// Reintenta las solicitudes en cola, de la más antigua a la más reciente.
  /// Se detiene al primer fallo de conexión.
  Future<void> retryQueued() async {
    if (_retrying) return;
    _retrying = true;
    try {
      for (final entry in List.of(queued)) {
        final outcome = await _send(entry.draft, interactive: false);
        if (outcome is SubmitQueued) break;
      }
    } finally {
      _retrying = false;
    }
  }

  Future<void> dismissRejected(String id) async {
    await _outbox.remove(id);
    await _reload();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<SubmitOutcome> _send(PanicDraft draft,
      {required bool interactive}) async {
    if (!_inFlight.add(draft.id)) {
      return const SubmitQueued('La solicitud ya se está enviando.');
    }
    try {
      final result = await _repository.send(draft);
      await _outbox.remove(draft.id);
      await _reload();
      return SubmitSent(result);
    } on ApiException catch (e) {
      await _outbox.recordAttempt(draft.id);
      if (_isRetryable(e)) {
        await _reload();
        return SubmitQueued(_queuedReason(e));
      }
      if (interactive) {
        await _outbox.remove(draft.id);
      } else {
        await _outbox.markRejected(draft.id, e.message);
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
    _entries = await _outbox.all();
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
