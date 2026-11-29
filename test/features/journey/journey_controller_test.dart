import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/app_dependencies.dart';
import 'package:safebus_mobile/core/location/location_gateway.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/journey/data/journey_controller.dart';
import 'package:safebus_mobile/features/journey/domain/active_journey.dart';

import '../../support/fakes.dart';

typedef Handler = Future<http.Response> Function(http.Request request);

class Harness {
  Harness({
    Handler? onStart,
    Handler? onEnd,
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
          return (onStart ?? (_) async => jsonResponse(201, journeyBody()))(
              request);
        }
        if (path.endsWith('/end')) {
          return (onEnd ?? (_) async => jsonResponse(200, {'status': 'ENDED'}))(
              request);
        }
        return http.Response('', 404);
      },
      store: this.store,
      location: location,
    );
  }

  final MemorySecureStore store;
  final FakeLocationGateway location;
  final List<http.Request> requests = [];
  late final AppDependencies deps;

  JourneyController get journey => deps.journey;

  Future<void> signIn() =>
      deps.session.signIn(dni: '12345678', password: 'secreto123');

  List<http.Request> endRequests() =>
      requests.where((r) => r.url.path.endsWith('/end')).toList();
}

Handler failWith(int status, [String? code]) => (_) async => jsonResponse(
    status, code == null ? null : {'code': code, 'detail': 'x'});

Handler offline() => (_) async => throw http.ClientException('sin red');

void main() {
  test('iniciar viaje guarda busId y shiftId y lo persiste', () async {
    final h = Harness();
    await h.signIn();

    expect(await h.journey.start('QR-1'), isTrue);

    final j = h.journey.current!;
    expect(j.journeyId, 41);
    expect(j.plate, 'ABC-123');
    expect(j.busId, 7);
    expect(j.shiftId, 12);
    expect(j.companyValidated, isTrue);
    expect(h.store.values[activeJourneyKey('1')], contains('"busId":7'));
    final body = jsonDecode(h.requests
        .firstWhere((r) => r.url.path == '/api/v1/journeys')
        .body) as Map<String, dynamic>;
    expect(body, {'busQrCode': 'QR-1'});
    expect(h.location.requests, 1);
  });

  test('busId y shiftId ausentes (backend sin desplegar) quedan nulos',
      () async {
    final h = Harness(
        onStart: (_) async =>
            jsonResponse(200, journeyBody(busId: null, shiftId: null)));
    await h.signIn();
    await h.journey.start('QR-1');
    expect(h.journey.current!.busId, isNull);
    expect(h.journey.current!.shiftId, isNull);
  });

  test('QR inválido muestra el mensaje y no deja viaje activo', () async {
    final h = Harness(onStart: failWith(422, 'BUS_QR_INVALID'));
    await h.signIn();

    expect(await h.journey.start('X'), isFalse);

    expect(h.journey.current, isNull);
    expect(h.journey.error, isNotNull);
    expect(h.store.values.containsKey(activeJourneyKey('1')), isFalse);
  });

  test('respuesta malformada se trata como error, sin viaje', () async {
    final h = Harness(
        onStart: (_) async => jsonResponse(201, {'journeyId': 1}));
    await h.signIn();
    expect(await h.journey.start('QR'), isFalse);
    expect(h.journey.current, isNull);
    expect(h.journey.error, isNotNull);
  });

  test('sin permiso de ubicación el viaje continúa', () async {
    final h = Harness(access: LocationAccess.denied);
    await h.signIn();

    expect(await h.journey.start('QR-1'), isTrue);

    expect(h.journey.hasActiveJourney, isTrue);
    expect(h.journey.locationAccess, LocationAccess.denied);
  });

  test('se recupera el viaje guardado al volver a abrir la app', () async {
    final store = MemorySecureStore();
    final first = Harness(store: store);
    await first.signIn();
    await first.journey.start('QR-1');

    final second = Harness(store: store);
    await second.deps.session.restore();

    expect(second.journey.current?.journeyId, 41);
    expect(second.journey.current?.plate, 'ABC-123');
  });

  test('un viaje guardado ilegible se descarta', () async {
    final store = MemorySecureStore()
      ..values[activeJourneyKey('1')] = 'no-es-json';
    final h = Harness(store: store);
    await h.signIn();
    expect(h.journey.current, isNull);
    expect(store.values.containsKey(activeJourneyKey('1')), isFalse);
  });

  test('finalizar manualmente envía MANUAL y limpia el viaje', () async {
    final h = Harness();
    await h.signIn();
    await h.journey.start('QR-1');

    expect(await h.journey.endManually(), isTrue);

    expect(h.journey.current, isNull);
    expect(h.store.values.containsKey(activeJourneyKey('1')), isFalse);
    final end = h.endRequests().single;
    expect(end.url.path, '/api/v1/journeys/41/end');
    expect(jsonDecode(end.body), {'reason': 'MANUAL'});
  });

  test('si falla la red al finalizar, el viaje sigue activo', () async {
    final h = Harness(onEnd: offline());
    await h.signIn();
    await h.journey.start('QR-1');

    expect(await h.journey.endManually(), isFalse);

    expect(h.journey.hasActiveJourney, isTrue);
    expect(h.journey.error, isNotNull);
    expect(h.store.values.containsKey(activeJourneyKey('1')), isTrue);
  });

  test('un 403 al finalizar descarta el viaje local', () async {
    final h = Harness(onEnd: failWith(403, 'JOURNEY_ACCESS_DENIED'));
    await h.signIn();
    await h.journey.start('QR-1');

    await h.journey.endManually();

    expect(h.journey.current, isNull);
    expect(h.store.values.containsKey(activeJourneyKey('1')), isFalse);
  });

  test('cerrar sesión termina el viaje con SIGN_OUT', () async {
    final h = Harness();
    await h.signIn();
    await h.journey.start('QR-1');

    await h.deps.session.signOut();

    expect(jsonDecode(h.endRequests().single.body), {'reason': 'SIGN_OUT'});
    expect(h.journey.current, isNull);
    expect(h.store.values.containsKey(pendingJourneyEndKey('1')), isFalse);
    expect(h.store.values.containsKey(activeJourneyKey('1')), isFalse);
    expect(h.store.values.containsKey('safebus.session'), isFalse);
  });

  test('sin conexión al cerrar sesión el fin se encola y se envía al volver',
      () async {
    var online = false;
    final h = Harness(
      onEnd: (request) async {
        if (!online) throw http.ClientException('sin red');
        return jsonResponse(200, {'status': 'ENDED'});
      },
    );
    await h.signIn();
    await h.journey.start('QR-1');

    await h.deps.session.signOut();

    expect(h.journey.current, isNull);
    expect(h.store.values.containsKey(pendingJourneyEndKey('1')), isTrue);
    expect(h.store.values.containsKey('safebus.session'), isFalse);

    online = true;
    await h.signIn();

    expect(h.store.values.containsKey(pendingJourneyEndKey('1')), isFalse);
    final last = jsonDecode(h.endRequests().last.body) as Map<String, dynamic>;
    expect(last['reason'], 'SIGN_OUT');
    expect(last['endedAt'], isNotNull);
  });

  test('el fin pendiente se conserva si sigue sin conexión', () async {
    final h = Harness(onEnd: offline());
    await h.signIn();
    await h.journey.start('QR-1');
    await h.deps.session.signOut();

    await h.signIn();

    expect(h.store.values.containsKey(pendingJourneyEndKey('1')), isTrue);
  });

  test('un fin pendiente de otro usuario (403) se descarta', () async {
    final store = MemorySecureStore()
      ..values[pendingJourneyEndKey('1')] = PendingJourneyEnd.encodeList([
        PendingJourneyEnd(
          journeyId: 99,
          reason: JourneyEndReason.signOut,
          endedAt: DateTime.utc(2026, 11, 28, 15),
        ),
      ]);
    final h = Harness(
        onEnd: failWith(403, 'JOURNEY_ACCESS_DENIED'), store: store);

    await h.signIn();

    expect(store.values.containsKey(pendingJourneyEndKey('1')), isFalse);
  });

  test('INVALID_END_TIME reintenta sin endedAt', () async {
    final store = MemorySecureStore()
      ..values[pendingJourneyEndKey('1')] = PendingJourneyEnd.encodeList([
        PendingJourneyEnd(
          journeyId: 99,
          reason: JourneyEndReason.signOut,
          endedAt: DateTime.utc(2026, 11, 28, 15),
        ),
      ]);
    var calls = 0;
    final h = Harness(
      store: store,
      onEnd: (request) async {
        calls++;
        return calls == 1
            ? jsonResponse(422, {'code': 'INVALID_END_TIME', 'detail': 'x'})
            : jsonResponse(200, {'status': 'ENDED'});
      },
    );

    await h.signIn();

    final bodies =
        h.endRequests().map((r) => jsonDecode(r.body) as Map).toList();
    expect(bodies.first.containsKey('endedAt'), isTrue);
    expect(bodies.last.containsKey('endedAt'), isFalse);
    expect(store.values.containsKey(pendingJourneyEndKey('1')), isFalse);
  });

  test('normalizeBusQrCode recorta y rechaza vacíos', () {
    expect(normalizeBusQrCode('  abc \n'), 'abc');
    expect(normalizeBusQrCode('   '), isNull);
    expect(normalizeBusQrCode(null), isNull);
  });
}
