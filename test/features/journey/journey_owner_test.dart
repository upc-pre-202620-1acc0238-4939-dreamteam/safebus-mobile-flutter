import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/app_dependencies.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/journey/data/journey_controller.dart';
import 'package:safebus_mobile/features/journey/domain/active_journey.dart';

import '../../support/fakes.dart';

typedef Handler = Future<http.Response> Function(http.Request request);

const _idOf = {'1': 41, '2': 52};

/// Dos cuentas (sub 1 y 2) que comparten el mismo teléfono y almacén seguro.
class TwoAccounts {
  TwoAccounts({this.onEnd, this.onStart, bool autoExit = false}) {
    deps = testDependencies(
      (request) async {
        requests.add(request);
        final path = request.url.path;
        if (path == '/api/v1/auth/sign-in') {
          return jsonResponse(200, signInBody(token: fakeJwt(account)));
        }
        if (path == '/api/v1/auth/sign-out') return http.Response('', 204);
        if (path == '/api/v1/journeys') {
          return (onStart ??
              (_) async => jsonResponse(
                  201, journeyBody(journeyId: _idOf[tokenOwner(request)]!)))(
            request,
          );
        }
        if (path.endsWith('/end')) {
          return (onEnd ??
              (_) async => jsonResponse(200, {'status': 'ENDED'}))(request);
        }
        return http.Response('', 404);
      },
      store: store,
      autoExitEnabled: autoExit,
    );
    addTearDown(deps.autoExit.dispose);
  }

  final Handler? onEnd;
  final Handler? onStart;
  final store = MemorySecureStore();
  final requests = <http.Request>[];
  String account = '1';
  late final AppDependencies deps;

  JourneyController get journey => deps.journey;

  Future<void> signInAs(String sub) async {
    account = sub;
    await deps.session.signIn(dni: '12345678', password: 'secreto123');
  }

  List<http.Request> endRequests() =>
      requests.where((r) => r.url.path.endsWith('/end')).toList();

  List<PendingJourneyEnd> pendingOf(String owner) {
    final raw = store.values[pendingJourneyEndKey(owner)];
    return raw == null ? [] : PendingJourneyEnd.decodeList(raw);
  }
}

/// `sub` del JWT con el que salió la petición.
String tokenOwner(http.Request request) {
  final token = request.headers['Authorization']!.substring('Bearer '.length);
  final payload = token.split('.')[1];
  final json =
      jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(payload))));
  return (json as Map)['sub'] as String;
}

void main() {
  test(
      'A deja un fin pendiente, B entra y no se envía ni se pierde; A lo envía '
      'con la hora y el motivo originales', () async {
    var online = false;
    final h = TwoAccounts(
      onEnd: (request) async {
        // Un 403 por cambiar de cuenta no debe poder descartar el de A.
        if (tokenOwner(request) == '2') {
          return jsonResponse(
              403, {'code': 'JOURNEY_ACCESS_DENIED', 'detail': 'x'});
        }
        if (!online) throw http.ClientException('sin red');
        return jsonResponse(200, {'status': 'ENDED'});
      },
    );
    await h.signInAs('1');
    await h.journey.start('QR-1');
    await h.deps.session.signOut();

    final pending = h.pendingOf('1').single;
    expect(pending.journeyId, 41);
    expect(pending.reason, JourneyEndReason.signOut);
    final sentBeforeB = h.endRequests().length;

    await h.signInAs('2');
    expect(h.journey.current, isNull);
    expect(h.endRequests().length, sentBeforeB);
    expect(h.pendingOf('1').single.journeyId, 41);

    await h.deps.session.signOut();
    online = true;
    await h.signInAs('1');

    expect(h.pendingOf('1'), isEmpty);
    expect(h.store.values.containsKey(pendingJourneyEndKey('1')), isFalse);
    final sent = h.endRequests().last;
    expect(sent.url.path, '/api/v1/journeys/41/end');
    final body = jsonDecode(sent.body) as Map<String, dynamic>;
    expect(body['reason'], 'SIGN_OUT');
    expect(body['endedAt'], pending.endedAt.toUtc().toIso8601String());
  });

  test('B no pisa el pendiente de A: cada cuenta conserva el suyo', () async {
    final h =
        TwoAccounts(onEnd: (_) async => throw http.ClientException('sin red'));
    await h.signInAs('1');
    await h.journey.start('QR-1');
    await h.deps.session.signOut();
    final a = h.pendingOf('1').single;

    await h.signInAs('2');
    await h.journey.start('QR-2');
    await h.deps.session.signOut();

    final b = h.pendingOf('2').single;
    expect(b.journeyId, 52);
    final againA = h.pendingOf('1').single;
    expect(againA.journeyId, 41);
    expect(againA.reason, a.reason);
    expect(againA.endedAt, a.endedAt);
  });

  test('un mismo dueño con varios pendientes los conserva todos', () async {
    final h = TwoAccounts(onEnd: (_) async => throw http.ClientException('x'));
    h.store.values[pendingJourneyEndKey('1')] = PendingJourneyEnd.encodeList([
      PendingJourneyEnd(
        journeyId: 30,
        reason: JourneyEndReason.automaticSeparation,
        endedAt: DateTime.utc(2026, 11, 28, 13),
        summary:
            const SeparationSummary(distanceMeters: 120, durationSeconds: 95),
      ),
    ]);
    await h.signInAs('1');
    await h.journey.start('QR-1');
    await h.deps.session.signOut();

    final all = h.pendingOf('1');
    expect(all.map((e) => e.journeyId), [30, 41]);
    expect(all.first.reason, JourneyEndReason.automaticSeparation);
    expect(all.first.summary!.distanceMeters, 120);
    expect(all.first.summary!.durationSeconds, 95);
    expect(all.first.endedAt, DateTime.utc(2026, 11, 28, 13));
  });

  test('B no ve, termina ni rastrea el viaje de A, y A lo recupera', () async {
    final h = TwoAccounts(autoExit: true);
    await h.signInAs('1');
    await h.journey.start('QR-1');
    expect(h.deps.autoExit.isActive, isTrue);

    // La sesión de A expira: el viaje queda guardado para A.
    await h.deps.session.handleUnauthorized();
    expect(h.journey.current, isNull);
    expect(h.deps.autoExit.isActive, isFalse);
    expect(h.store.values.containsKey(activeJourneyKey('1')), isTrue);

    await h.signInAs('2');
    expect(h.journey.current, isNull);
    expect(h.deps.autoExit.isActive, isFalse);
    expect(await h.journey.endManually(), isFalse);
    expect(h.endRequests(), isEmpty);
    expect(h.store.values.containsKey(activeJourneyKey('1')), isTrue);

    await h.deps.session.signOut();
    await h.signInAs('1');
    expect(h.journey.current?.journeyId, 41);
    expect(h.deps.autoExit.isActive, isTrue);
  });

  test('iniciar sesión como B directamente sobre A limpia el viaje de A',
      () async {
    final h = TwoAccounts(autoExit: true);
    await h.signInAs('1');
    await h.journey.start('QR-1');

    await h.signInAs('2');

    expect(h.journey.current, isNull);
    expect(h.deps.autoExit.isActive, isFalse);
    expect(h.store.values.containsKey(activeJourneyKey('1')), isTrue);
  });

  test('un viaje que se inicia mientras cambia la sesión queda para su dueño',
      () async {
    final startGate = Completer<http.Response>();
    final h = TwoAccounts(onStart: (_) => startGate.future);
    await h.signInAs('1');
    final starting = h.journey.start('QR-1');
    await pumpEventQueue();

    await h.deps.session.signOut();
    await h.signInAs('2');
    startGate.complete(jsonResponse(201, journeyBody(journeyId: 41)));
    expect(await starting, isFalse);

    expect(h.journey.current, isNull);
    expect(h.journey.busy, isFalse);
    expect(h.store.values.containsKey(activeJourneyKey('1')), isTrue);
    expect(h.store.values.containsKey(activeJourneyKey('2')), isFalse);

    await h.deps.session.signOut();
    await h.signInAs('1');
    expect(h.journey.current?.journeyId, 41);
  });

  test('un reintento de pendientes en curso no sigue con la sesión de B',
      () async {
    final gate = Completer<http.Response>();
    var calls = 0;
    final h = TwoAccounts(onEnd: (request) {
      calls++;
      if (calls == 1) return gate.future;
      return Future.value(jsonResponse(200, {'status': 'ENDED'}));
    });
    h.store.values[pendingJourneyEndKey('1')] = PendingJourneyEnd.encodeList([
      PendingJourneyEnd(
        journeyId: 30,
        reason: JourneyEndReason.signOut,
        endedAt: DateTime.utc(2026, 11, 28, 13),
      ),
      PendingJourneyEnd(
        journeyId: 31,
        reason: JourneyEndReason.signOut,
        endedAt: DateTime.utc(2026, 11, 28, 13, 5),
      ),
    ]);

    final signingIn = h.signInAs('1');
    await pumpEventQueue();
    expect(calls, 1);

    await h.deps.session.signOut();
    await h.signInAs('2');
    gate.complete(jsonResponse(200, {'status': 'ENDED'}));
    await signingIn;
    await pumpEventQueue();

    expect(calls, 1, reason: 'el segundo fin no debe salir con el token de B');
    expect(h.pendingOf('1').map((e) => e.journeyId), [31]);
  });

  test('un reintento en curso que falla con 5xx conserva el pendiente',
      () async {
    final gate = Completer<http.Response>();
    final h = TwoAccounts(onEnd: (_) => gate.future);
    h.store.values[pendingJourneyEndKey('1')] = PendingJourneyEnd.encodeList([
      PendingJourneyEnd(
        journeyId: 30,
        reason: JourneyEndReason.signOut,
        endedAt: DateTime.utc(2026, 11, 28, 13),
      ),
    ]);
    final signingIn = h.signInAs('1');
    await pumpEventQueue();

    await h.deps.session.signOut();
    await h.signInAs('2');
    gate.complete(http.Response('', 503));
    await signingIn;

    expect(h.pendingOf('1').single.journeyId, 30);
  });

  test(
      'un reintento con INVALID_END_TIME no sigue con la sesión de otra cuenta',
      () async {
    final gate = Completer<http.Response>();
    var calls = 0;
    final h = TwoAccounts(onEnd: (_) {
      calls++;
      return calls == 1
          ? gate.future
          : Future.value(jsonResponse(200, {'status': 'ENDED'}));
    });
    h.store.values[pendingJourneyEndKey('1')] = PendingJourneyEnd.encodeList([
      PendingJourneyEnd(
        journeyId: 30,
        reason: JourneyEndReason.signOut,
        endedAt: DateTime.utc(2026, 11, 28, 13),
      ),
    ]);
    final signingIn = h.signInAs('1');
    await pumpEventQueue();

    await h.deps.session.signOut();
    await h.signInAs('2');
    gate.complete(
        jsonResponse(422, {'code': 'INVALID_END_TIME', 'detail': 'x'}));
    await signingIn;
    await pumpEventQueue();

    expect(calls, 1);
    expect(h.pendingOf('1').single.endedAt, DateTime.utc(2026, 11, 28, 13));
  });

  test('los datos antiguos sin dueño no se envían ni se muestran', () async {
    final h = TwoAccounts();
    h.store.values[activeJourneyStorageKey] =
        ActiveJourney.fromApi(journeyBody()).encode();
    h.store.values[pendingJourneyEndStorageKey] = jsonEncode({
      'journeyId': 99,
      'reason': 'SIGN_OUT',
      'endedAt': '2026-11-28T15:00:00.000Z',
    });

    await h.signInAs('1');

    expect(h.journey.current, isNull);
    expect(h.endRequests(), isEmpty);
    expect(h.store.values.containsKey(activeJourneyStorageKey), isTrue);
    expect(h.store.values.containsKey(pendingJourneyEndStorageKey), isTrue);
  });
}
