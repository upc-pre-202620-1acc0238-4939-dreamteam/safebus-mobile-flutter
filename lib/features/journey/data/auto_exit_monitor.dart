import 'dart:async';

import '../../../core/location/geo.dart';
import '../../../core/location/location_gateway.dart';
import '../../../core/network/api_exception.dart';
import '../domain/separation_detector.dart';
import 'bus_location_repository.dart';

typedef SeparationCallback = Future<void> Function(SeparationEvaluation result);

/// Compara cada [pollInterval] la posición del pasajero (GPS en primer plano)
/// con la de la unidad (`GET /vehicles/{busId}/location`) y avisa cuando
/// [SeparationDetector] confirma que se bajó. Solo funciona con la app abierta.
class AutoExitMonitor {
  AutoExitMonitor({
    required LocationGateway location,
    required BusLocationRepository bus,
    SeparationDetector? detector,
    Duration pollInterval = const Duration(seconds: 10),
    DateTime Function()? now,
  })  : _location = location,
        _bus = bus,
        _detector = detector ?? SeparationDetector(),
        _pollInterval = pollInterval,
        _now = now ?? DateTime.now;

  final LocationGateway _location;
  final BusLocationRepository _bus;
  final SeparationDetector _detector;
  final Duration _pollInterval;
  final DateTime Function() _now;

  SeparationCallback? onSeparated;

  StreamSubscription<GeoSample>? _positions;
  Timer? _timer;
  GeoSample? _passenger;
  int? _busId;
  bool _ticking = false;

  bool get isRunning => _busId != null;

  void start(int busId) {
    stop();
    _busId = busId;
    _detector.reset();
    _positions = _location.watchPositions().listen(
          (sample) => _passenger = sample,
          onError: (Object _) => _passenger = null,
          cancelOnError: false,
        );
    _timer = Timer.periodic(_pollInterval, (_) => tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _positions?.cancel();
    _positions = null;
    _passenger = null;
    _busId = null;
    _detector.reset();
  }

  /// Una comparación. Pública para poder probarla sin temporizadores.
  Future<void> tick() async {
    final busId = _busId;
    if (busId == null || _ticking) return;
    _ticking = true;
    try {
      GeoSample? bus;
      try {
        bus = await _bus.fetch(busId);
      } on ApiException {
        bus = null;
      }
      if (_busId != busId) return;
      final result = _detector.evaluate(
        passenger: _passenger,
        bus: bus,
        now: _now(),
      );
      if (result.isSeparated) {
        stop();
        await onSeparated?.call(result);
      }
    } finally {
      _ticking = false;
    }
  }
}
