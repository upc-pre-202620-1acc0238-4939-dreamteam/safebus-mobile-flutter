import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/app_dependencies.dart';
import 'package:safebus_mobile/core/location/geo.dart';
import 'package:safebus_mobile/core/location/location_gateway.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/auth/data/session_controller.dart';
import 'package:safebus_mobile/features/journey/data/auto_exit_coordinator.dart';
import 'package:safebus_mobile/features/journey/data/auto_exit_monitor.dart';
import 'package:safebus_mobile/features/journey/data/bus_location_repository.dart';
import 'package:safebus_mobile/features/journey/data/journey_controller.dart';
import 'package:safebus_mobile/features/journey/domain/active_journey.dart';

import '../../support/fakes.dart';

typedef Handler = Future<http.Response> Function(http.Request request);

/// Reloj controlado: cada `advance` mueve la hora, envía la posición del
/// pasajero y ejecuta una comparación.
class AutoExitHarness {
  AutoExitHarness({
    Handler? onEnd,
    Handler? onStart,
    LocationAccess access = LocationAccess.granted,
    MemorySecureStore? store,
  })  : store = store ?? MemorySecureStore(),
        location = FakeLocationGateway(access) {
    deps = testDependencies(
      (request) async {
        requests.add(request);
        final path = request.url.path;
        if (path == '/api/v1/auth/sign-in') {
          return jsonResponse(200, signInBody());
        }
        if (path == '/api/v1/auth/sign-out') return http.Response('', 204);
        if (path == '/api/v1/journeys') {
          return (onStart ??
              (_) async => jsonResponse(201, journeyBody()))(request);
        }
        if (path.endsWith('/end')) {
          return (onEnd ??
              (_) async => jsonResponse(200, {'status': 'ENDED'}))(request);
        }
        if (path == '/api/v1/vehicles/7/location') {
          if (busOffline) throw http.ClientException('sin red');
          if (busMissing) {
            return jsonResponse(
                404, {'code': 'LOCATION_UNAVAILABLE', 'detail': 'x'});
          }
          return jsonResponse(200, {
            'busId': 7,
            'latitude': busLat,
            'longitude': 0.0,
            'capturedAt': now.toIso8601String(),
            'accuracyMeters': 8.0,
          });
        }
        return http.Response('', 404);
      },
      store: this.store,
      location: location,
    );
    monitor = AutoExitMonitor(
      location: location,
      bus: BusLocationRepository(deps.api),
      pollInterval: const Duration(hours: 1),
      now: () => now,
    );
    coordinator = AutoExitCoordinator(
      journey: deps.journey,
      session: deps.session,
      monitor: monitor,
    );
  }

  final MemorySecureStore store;
  final FakeLocationGateway location;
  final requests = <http.Request>[];
  late final AppDependencies deps;
  late final AutoExitMonitor monitor;
  late final AutoExitCoordinator coordinator;

  DateTime now = DateTime.utc(2026, 11, 28, 14);
  double busLat = 0.0;
  double passengerLat = 0.0;
  bool busOffline = false;
  bool busMissing = false;

  JourneyController get journey => deps.journey;

  Future<void> signInAndStart() async {
    await deps.session.signIn(dni: '12345678', password: 'secreto123');
    await journey.start('QR-1');
  }

  /// Avanza [seconds] y hace una comparación con una posición fresca.
  Future<void> step(int seconds, {bool passengerFix = true}) async {
    now = now.add(Duration(seconds: seconds));
    if (passengerFix) {
      location.positions.add(GeoSample(
        latitude: passengerLat,
        longitude: 0,
        accuracyMeters: 10,
        capturedAt: now,
      ));
      await Future<void>.delayed(Duration.zero);
    }
    await monitor.tick();
  }

  /// Bus y pasajero separados ~222 m.
  void separate() => busLat = 0.002;

  List<http.Request> ends() =>
      requests.where((r) => r.url.path.endsWith('/end')).toList();
}

Map<String, dynamic> body(http.Request r) =>
    jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;

void main() {
  test('se enciende al iniciar el viaje y se apaga al terminarlo', () async {
    final h = AutoExitHarness();
    expect(h.monitor.isRunning, isFalse);
    await h.signInAndStart();
    expect(h.monitor.isRunning, isTrue);

    await h.journey.endManually();
    expect(h.monitor.isRunning, isFalse);
  });

  test('no se enciende sin permiso de ubicación', () async {
    final h = AutoExitHarness(access: LocationAccess.denied);
    await h.signInAndStart();
    expect(h.journey.hasActiveJourney, isTrue);
    expect(h.monitor.isRunning, isFalse);
  });

  test('no se enciende si el backend aún no entrega busId', () async {
    final h = AutoExitHarness(
        onStart: (_) async => jsonResponse(201, journeyBody(busId: null)));
    await h.signInAndStart();
    expect(h.monitor.isRunning, isFalse);
  });

  test('se apaga al expirar la sesión y vuelve al iniciar sesión', () async {
    final h = AutoExitHarness();
    await h.signInAndStart();
    expect(h.monitor.isRunning, isTrue);

    await h.deps.session.handleUnauthorized();
    expect(h.deps.session.status, SessionStatus.unauthenticated);
    expect(h.monitor.isRunning, isFalse);

    await h.deps.session.signIn(dni: '12345678', password: 'secreto123');
    expect(h.monitor.isRunning, isTrue);
  });

  test(
      'separado 60 s: termina con AUTOMATIC_SEPARATION, resumen y hora de inicio',
      () async {
    final h = AutoExitHarness();
    await h.signInAndStart();
    h.separate();

    final separationStart = h.now.add(const Duration(seconds: 10));
    for (var i = 0; i < 7; i++) {
      await h.step(10);
    }

    expect(h.journey.hasActiveJourney, isFalse);
    expect(h.monitor.isRunning, isFalse);
    expect(h.journey.notice, contains('automáticamente'));
    final end = h.ends().single;
    expect(end.url.path, '/api/v1/journeys/41/end');
    final json = body(end);
    expect(json['reason'], 'AUTOMATIC_SEPARATION');
    expect(DateTime.parse(json['endedAt'] as String), separationStart);
    final summary = json['summary'] as Map<String, dynamic>;
    expect(summary['separationDistanceMeters'], inInclusiveRange(200, 240));
    expect(summary['separationDurationSeconds'], 60);
    expect(await h.store.read(activeJourneyKey('1')), isNull);
  });

  test('si se vuelve a acercar antes de 60 s el viaje sigue activo', () async {
    final h = AutoExitHarness();
    await h.signInAndStart();
    h.separate();
    for (var i = 0; i < 5; i++) {
      await h.step(10);
    }
    h.busLat = 0.0003;
    await h.step(10);
    h.separate();
    for (var i = 0; i < 5; i++) {
      await h.step(10);
    }
    expect(h.journey.hasActiveJourney, isTrue);
    expect(h.ends(), isEmpty);
  });

  test('sin red no se infiere que bajó: ni siquiera tras mucho tiempo',
      () async {
    final h = AutoExitHarness();
    await h.signInAndStart();
    h.separate();
    await h.step(10);
    await h.step(10);
    h.busOffline = true;
    for (var i = 0; i < 30; i++) {
      await h.step(10);
    }
    expect(h.journey.hasActiveJourney, isTrue);
    expect(h.ends(), isEmpty);

    // Al volver la red, el conteo empieza desde cero.
    h.busOffline = false;
    for (var i = 0; i < 6; i++) {
      await h.step(10);
    }
    expect(h.journey.hasActiveJourney, isTrue);
    await h.step(10);
    expect(h.journey.hasActiveJourney, isFalse);
  });

  test('sin ninguna posición del pasajero (GPS sin señal) no termina el viaje',
      () async {
    final h = AutoExitHarness();
    await h.signInAndStart();
    h.separate();
    for (var i = 0; i < 20; i++) {
      await h.step(10, passengerFix: false);
    }
    expect(h.journey.hasActiveJourney, isTrue);
  });

  test('unidad sin posición registrada (404) no termina el viaje', () async {
    final h = AutoExitHarness();
    await h.signInAndStart();
    h.busMissing = true;
    for (var i = 0; i < 12; i++) {
      await h.step(10);
    }
    expect(h.journey.hasActiveJourney, isTrue);
  });

  test('sin conexión al terminar el fin queda pendiente con la hora original',
      () async {
    var online = false;
    final h = AutoExitHarness(onEnd: (_) async {
      if (!online) throw http.ClientException('sin red');
      return jsonResponse(200, {'status': 'ENDED'});
    });
    await h.signInAndStart();
    h.separate();
    final start = h.now.add(const Duration(seconds: 10));
    for (var i = 0; i < 7; i++) {
      await h.step(10);
    }
    expect(h.journey.hasActiveJourney, isFalse);
    final pending = PendingJourneyEnd.decodeList(
        (await h.store.read(pendingJourneyEndKey('1')))!).single;
    expect(pending.reason, JourneyEndReason.automaticSeparation);
    expect(pending.endedAt, start);
    expect(pending.summary!.durationSeconds, 60);

    online = true;
    await h.journey.flushPendingEnd();
    expect(await h.store.read(pendingJourneyEndKey('1')), isNull);
    final retry = body(h.ends().last);
    expect(DateTime.parse(retry['endedAt'] as String), start);
    expect(retry['summary'], isNotNull);
  });

  test('INVALID_END_SUMMARY reintenta con la hora del servidor', () async {
    final h = AutoExitHarness(onEnd: (request) async {
      if (body(request).containsKey('endedAt')) {
        return jsonResponse(
            422, {'code': 'INVALID_END_SUMMARY', 'detail': 'x'});
      }
      return jsonResponse(200, {'status': 'ENDED'});
    });
    await h.signInAndStart();
    h.separate();
    for (var i = 0; i < 7; i++) {
      await h.step(10);
    }
    expect(h.journey.hasActiveJourney, isFalse);
    expect(h.ends(), hasLength(2));
    final second = body(h.ends().last);
    expect(second.containsKey('endedAt'), isFalse);
    expect(second['summary'], isNotNull);
  });

  test('un fin pendiente se envía antes de iniciar el siguiente viaje',
      () async {
    var online = false;
    final h = AutoExitHarness(onEnd: (_) async {
      if (!online) throw http.ClientException('sin red');
      return jsonResponse(200, {'status': 'ENDED'});
    });
    await h.signInAndStart();
    h.separate();
    for (var i = 0; i < 7; i++) {
      await h.step(10);
    }
    online = true;
    await h.journey.start('QR-2');
    expect(h.ends(), hasLength(2));
    expect(await h.store.read(pendingJourneyEndKey('1')), isNull);
    expect(h.journey.hasActiveJourney, isTrue);
  });

  test('el aviso desaparece al iniciar otro viaje', () async {
    final h = AutoExitHarness();
    await h.signInAndStart();
    h.separate();
    for (var i = 0; i < 7; i++) {
      await h.step(10);
    }
    expect(h.journey.notice, isNotNull);
    await h.journey.start('QR-2');
    expect(h.journey.notice, isNull);
  });
}
