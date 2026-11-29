import 'package:flutter/foundation.dart';

import '../../../core/location/location_gateway.dart';
import '../../auth/data/session_controller.dart';
import '../domain/separation_detector.dart';
import 'auto_exit_monitor.dart';
import 'journey_controller.dart';

/// Mantiene el [AutoExitMonitor] encendido solo mientras hay sesión, un viaje
/// activo con unidad conocida y permiso de ubicación; al confirmarse la
/// separación termina el viaje.
class AutoExitCoordinator {
  AutoExitCoordinator({
    required JourneyController journey,
    required SessionController session,
    required AutoExitMonitor monitor,
    bool enabled = true,
  })  : _journey = journey,
        _session = session,
        _monitor = monitor,
        _enabled = enabled {
    _monitor.onSeparated = _handleSeparated;
    _journey.addListener(sync);
    _session.addListener(sync);
  }

  final JourneyController _journey;
  final SessionController _session;
  final AutoExitMonitor _monitor;
  final bool _enabled;

  int? _runningFor;

  bool get isActive => _runningFor != null;

  @visibleForTesting
  AutoExitMonitor get monitor => _monitor;

  void sync() {
    final journey = _journey.current;
    final busId = journey?.busId;
    final shouldRun = _enabled &&
        _session.status == SessionStatus.authenticated &&
        !_journey.busy &&
        journey != null &&
        busId != null &&
        _journey.locationAccess == LocationAccess.granted;
    if (!shouldRun) {
      if (_runningFor != null) {
        _monitor.stop();
        _runningFor = null;
      }
      return;
    }
    if (_runningFor == journey.journeyId) return;
    _monitor.start(busId);
    _runningFor = journey.journeyId;
  }

  Future<void> _handleSeparated(SeparationEvaluation result) async {
    _runningFor = null;
    await _journey.endAutomatically(result);
    sync();
  }

  void dispose() {
    _journey.removeListener(sync);
    _session.removeListener(sync);
    _monitor.stop();
  }
}
