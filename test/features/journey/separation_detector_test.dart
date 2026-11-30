import 'package:flutter_test/flutter_test.dart';
import 'package:safebus_mobile/core/location/geo.dart';
import 'package:safebus_mobile/features/journey/domain/separation_detector.dart';

final t0 = DateTime.utc(2026, 11, 28, 14);

// 0.001° de latitud ≈ 111 m.
GeoSample sample({
  double lat = 0,
  double accuracy = 10,
  required DateTime at,
}) =>
    GeoSample(
        latitude: lat, longitude: 0, accuracyMeters: accuracy, capturedAt: at);

/// Evalúa con muestras frescas (capturadas en [now]) salvo que se indique.
SeparationEvaluation evaluate(
  SeparationDetector detector,
  DateTime now, {
  double passengerLat = 0,
  double busLat = 0.002,
  double passengerAccuracy = 10,
  double busAccuracy = 10,
  DateTime? passengerAt,
  DateTime? busAt,
}) =>
    detector.evaluate(
      passenger: sample(
          lat: passengerLat,
          accuracy: passengerAccuracy,
          at: passengerAt ?? now),
      bus: sample(lat: busLat, accuracy: busAccuracy, at: busAt ?? now),
      now: now,
    );

Duration s(int seconds) => Duration(seconds: seconds);

void main() {
  test('distanceMeters: 0.001° de latitud ≈ 111 m', () {
    expect(distanceMeters(0, 0, 0.001, 0), closeTo(111.2, 0.5));
    expect(distanceMeters(10, 20, 10, 20), 0);
  });

  test('separado 60 s continuos termina el viaje', () {
    final d = SeparationDetector();
    SeparationEvaluation? last;
    for (var sec = 0; sec <= 60; sec += 10) {
      last = evaluate(d, t0.add(s(sec)));
      if (sec < 60) expect(last.status, SeparationStatus.separating);
    }
    expect(last!.status, SeparationStatus.separated);
    expect(last.separatedSince, t0);
    expect(last.separatedFor, s(60));
    expect(last.distanceMeters, greaterThan(100));
  });

  test('59 s no basta', () {
    final d = SeparationDetector();
    evaluate(d, t0);
    evaluate(d, t0.add(s(30)));
    expect(evaluate(d, t0.add(s(59))).status, SeparationStatus.separating);
  });

  test('exactamente 100 m o menos cuenta como juntos', () {
    final d = SeparationDetector();
    // 0.0008° ≈ 89 m
    final r = evaluate(d, t0, busLat: 0.0008);
    expect(r.status, SeparationStatus.together);
  });

  test('volver a estar cerca reinicia el contador', () {
    final d = SeparationDetector();
    evaluate(d, t0);
    evaluate(d, t0.add(s(30)));
    expect(evaluate(d, t0.add(s(40)), busLat: 0.0005).status,
        SeparationStatus.together);
    // Vuelve a separarse: debe contar de nuevo desde cero.
    for (var sec = 50; sec < 110; sec += 10) {
      expect(evaluate(d, t0.add(s(sec))).status, SeparationStatus.separating);
    }
    expect(evaluate(d, t0.add(s(110))).status, SeparationStatus.separated);
  });

  test('una muestra de más de 60 s de antigüedad reinicia', () {
    final d = SeparationDetector();
    evaluate(d, t0);
    evaluate(d, t0.add(s(20)));
    final stale =
        evaluate(d, t0.add(s(30)), passengerAt: t0.add(s(30)).subtract(s(61)));
    expect(stale.status, SeparationStatus.insufficientData);
    expect(evaluate(d, t0.add(s(40))).separatedSince, t0.add(s(40)));
  });

  test('una muestra de exactamente 60 s de antigüedad sigue siendo válida', () {
    final d = SeparationDetector();
    final now = t0.add(s(100));
    final r = evaluate(d, now, busAt: now.subtract(s(60)));
    expect(r.status, SeparationStatus.separating);
  });

  test('precisión peor que 30 m reinicia, en cualquiera de las dos posiciones',
      () {
    final d = SeparationDetector();
    evaluate(d, t0);
    expect(evaluate(d, t0.add(s(10)), passengerAccuracy: 30.1).status,
        SeparationStatus.insufficientData);
    evaluate(d, t0.add(s(20)));
    expect(evaluate(d, t0.add(s(30)), busAccuracy: 31).status,
        SeparationStatus.insufficientData);
    expect(d.separatedSince, isNull);
  });

  test('precisión de exactamente 30 m es válida', () {
    final d = SeparationDetector();
    expect(evaluate(d, t0, passengerAccuracy: 30, busAccuracy: 30).status,
        SeparationStatus.separating);
  });

  test('sin una de las posiciones reinicia', () {
    final d = SeparationDetector();
    evaluate(d, t0);
    expect(
        d
            .evaluate(passenger: null, bus: sample(at: t0), now: t0.add(s(10)))
            .status,
        SeparationStatus.insufficientData);
    expect(
        d
            .evaluate(passenger: sample(at: t0), bus: null, now: t0.add(s(10)))
            .status,
        SeparationStatus.insufficientData);
    expect(d.separatedSince, isNull);
  });

  test('más de 30 s entre comparaciones (sin red) reinicia el contador', () {
    final d = SeparationDetector();
    evaluate(d, t0);
    evaluate(d, t0.add(s(25)));
    // Sin red durante 40 s: la siguiente comparación válida empieza de cero.
    final r = evaluate(d, t0.add(s(65)));
    expect(r.status, SeparationStatus.separating);
    expect(r.separatedSince, t0.add(s(65)));
    expect(r.separatedFor, Duration.zero);
  });

  test('exactamente 30 s entre comparaciones no reinicia', () {
    final d = SeparationDetector();
    evaluate(d, t0);
    evaluate(d, t0.add(s(30)));
    expect(evaluate(d, t0.add(s(60))).status, SeparationStatus.separated);
  });

  test('no estar conectado nunca produce una separación', () {
    final d = SeparationDetector();
    var now = t0;
    for (var i = 0; i < 20; i++) {
      now = now.add(s(10));
      final r = d.evaluate(passenger: null, bus: null, now: now);
      expect(r.isSeparated, isFalse);
    }
  });

  test('tras confirmar la separación el detector queda reiniciado', () {
    final d = SeparationDetector();
    for (var sec = 0; sec < 60; sec += 10) {
      evaluate(d, t0.add(s(sec)));
    }
    expect(evaluate(d, t0.add(s(60))).isSeparated, isTrue);
    expect(d.separatedSince, isNull);
  });

  test('coordenadas NaN se descartan', () {
    final d = SeparationDetector();
    final r = d.evaluate(
      passenger: sample(lat: double.nan, at: t0),
      bus: sample(at: t0),
      now: t0,
    );
    expect(r.status, SeparationStatus.insufficientData);
  });
}
