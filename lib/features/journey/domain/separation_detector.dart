import '../../../core/location/geo.dart';

enum SeparationStatus {
  /// Faltan datos, están vencidos o son imprecisos: no se infiere nada.
  insufficientData,

  /// El pasajero está a 100 m o menos de la unidad.
  together,

  /// Separado, pero todavía sin cumplir el tiempo continuo requerido.
  separating,

  /// Separación sostenida: el viaje debe terminar.
  separated,
}

class SeparationEvaluation {
  const SeparationEvaluation(
    this.status, {
    this.distanceMeters,
    this.separatedSince,
    this.separatedFor = Duration.zero,
  });

  final SeparationStatus status;
  final double? distanceMeters;
  final DateTime? separatedSince;
  final Duration separatedFor;

  bool get isSeparated => status == SeparationStatus.separated;
}

/// Regla del fin automático del viaje (US24): el pasajero está a más de
/// [separationMeters] de la unidad durante [sustainedFor] de forma continua.
///
/// Solo cuenta una comparación cuando ambas posiciones tienen como máximo
/// [maxSampleAge] de antigüedad y [maxAccuracyMeters] de imprecisión. Si falta
/// una posición, es inválida, el pasajero vuelve a estar cerca o pasan más de
/// [maxComparisonGap] entre dos comparaciones válidas (por ejemplo sin red), el
/// contador se reinicia: no estar conectado nunca se interpreta como bajarse.
class SeparationDetector {
  static const double separationMeters = 100;
  static const Duration sustainedFor = Duration(seconds: 60);
  static const Duration maxSampleAge = Duration(seconds: 60);
  static const double maxAccuracyMeters = 30;
  static const Duration maxComparisonGap = Duration(seconds: 30);

  DateTime? _since;
  DateTime? _lastComparison;

  /// Momento en que empezó la separación en curso, si la hay.
  DateTime? get separatedSince => _since;

  void reset() {
    _since = null;
    _lastComparison = null;
  }

  SeparationEvaluation evaluate({
    required GeoSample? passenger,
    required GeoSample? bus,
    required DateTime now,
  }) {
    if (passenger == null ||
        bus == null ||
        !_isUsable(passenger, now) ||
        !_isUsable(bus, now)) {
      reset();
      return const SeparationEvaluation(SeparationStatus.insufficientData);
    }

    final distance = distanceMeters(
      passenger.latitude,
      passenger.longitude,
      bus.latitude,
      bus.longitude,
    );
    if (!(distance > separationMeters)) {
      reset();
      return SeparationEvaluation(SeparationStatus.together,
          distanceMeters: distance);
    }

    final last = _lastComparison;
    if (_since == null ||
        last == null ||
        now.difference(last) > maxComparisonGap) {
      _since = now;
    }
    _lastComparison = now;

    final since = _since!;
    final elapsed = now.difference(since);
    if (elapsed >= sustainedFor) {
      reset();
      return SeparationEvaluation(
        SeparationStatus.separated,
        distanceMeters: distance,
        separatedSince: since,
        separatedFor: elapsed,
      );
    }
    return SeparationEvaluation(
      SeparationStatus.separating,
      distanceMeters: distance,
      separatedSince: since,
      separatedFor: elapsed,
    );
  }

  bool _isUsable(GeoSample sample, DateTime now) {
    final accuracy = sample.accuracyMeters;
    if (accuracy.isNaN || accuracy < 0 || accuracy > maxAccuracyMeters) {
      return false;
    }
    if (sample.latitude.isNaN || sample.longitude.isNaN) return false;
    return now.difference(sample.capturedAt) <= maxSampleAge;
  }
}
