import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/app_dependencies.dart';
import 'package:safebus_mobile/core/media/image_validator.dart';
import 'package:safebus_mobile/features/auth/domain/session.dart';
import 'package:safebus_mobile/features/auth/data/session_controller.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/panic_request/data/panic_outbox.dart';
import 'package:safebus_mobile/features/panic_request/data/panic_request_controller.dart';
import 'package:safebus_mobile/features/panic_request/domain/panic_request.dart';

import '../../support/fakes.dart';

Map<String, dynamic> resultBody({
  String status = 'COUNTED',
  String? groupStatus = 'COLLECTING',
  int? count = 1,
}) =>
    {
      'requestId': 'req-1',
      'status': status,
      'receivedAt': '2026-11-28T14:00:00Z',
      'groupStatus': groupStatus,
      'contributorCount': count,
    };

PanicDraft draft({String id = 'req-1'}) => PanicDraft(
      id: id,
      journeyId: 41,
      message: 'Hay una pelea',
      photo: validatePhoto(jpegBytes),
      activatedAt: DateTime.utc(2026, 11, 28, 14, 0, 0, 123),
    );

class Harness {
  Harness(this.handler) {
    deps = testDependencies((request) async {
      requests.add(request);
      if (request.url.path.endsWith('sign-in')) {
        return jsonResponse(200, signInBody());
      }
      return handler(request);
    }, outbox: outbox);
  }

  final Future<http.Response> Function(http.Request) handler;
  final outbox = MemoryPanicOutbox();
  final requests = <http.Request>[];
  late final AppDependencies deps;

  PanicRequestController get controller => deps.panicRequests;
  Iterable<http.Request> get panicPosts =>
      requests.where((r) => r.url.path == '/api/v1/passenger-requests');
}

Future<Harness> signedIn(
    Future<http.Response> Function(http.Request) handler) async {
  final h = Harness(handler);
  await h.deps.session.signIn(dni: '12345678', password: 'secreto123');
  return h;
}

void main() {
  test('envío correcto: multipart con id, hora y foto, y limpia la cola',
      () async {
    final h = await signedIn((_) async => jsonResponse(201, resultBody()));

    final outcome = await h.controller.submit(draft());

    expect(outcome, isA<SubmitSent>());
    final post = h.panicPosts.single;
    expect(post.headers['content-type'], startsWith('multipart/'));
    expect(post.headers['Authorization'], 'Bearer $testJwt');
    final body = utf8.decode(post.bodyBytes, allowMalformed: true);
    expect(body, contains('req-1'));
    expect(body, contains('2026-11-28T14:00:00.123Z'));
    expect(body, contains('Hay una pelea'));
    expect(body, contains('name="photo"'));
    expect(h.outbox.entries, isEmpty);
    expect(h.controller.queued, isEmpty);
  });

  test('200 de un reintento ya registrado se trata como éxito', () async {
    final h = await signedIn(
        (_) async => jsonResponse(200, resultBody(status: 'ATTACHED', count: 3)));
    final outcome = await h.controller.submit(draft());
    expect((outcome as SubmitSent).result.status, 'ATTACHED');
  });

  test('LATE con grupo nulo se muestra sin romperse', () async {
    final h = await signedIn((_) async => jsonResponse(
        201, resultBody(status: 'LATE', groupStatus: null, count: null)));
    final outcome = await h.controller.submit(draft());
    final result = (outcome as SubmitSent).result;
    expect(result.isLate, isTrue);
    expect(result.groupLabel, isNull);
    expect(result.contributorLabel, isNull);
  });

  test('sin red queda en cola y el reintento usa el mismo id y activatedAt',
      () async {
    var online = false;
    final h = await signedIn((_) async {
      if (!online) throw http.ClientException('sin red');
      return jsonResponse(201, resultBody());
    });

    final outcome = await h.controller.submit(draft());
    expect(outcome, isA<SubmitQueued>());
    expect(h.controller.queued.single.id, 'req-1');
    expect(h.outbox.entries['req-1']!.attempts, 1);

    online = true;
    await h.controller.retryQueued();

    expect(h.controller.queued, isEmpty);
    expect(h.outbox.entries, isEmpty);
    final bodies = h.panicPosts
        .map((r) => utf8.decode(r.bodyBytes, allowMalformed: true))
        .toList();
    expect(bodies, hasLength(2));
    for (final body in bodies) {
      expect(body, contains('req-1'));
      expect(body, contains('2026-11-28T14:00:00.123Z'));
    }
  });

  test('error 5xx queda en cola', () async {
    final h = await signedIn((_) async => http.Response('', 503));
    expect(await h.controller.submit(draft()), isA<SubmitQueued>());
    expect(h.controller.queued, hasLength(1));
  });

  test('401 deja la solicitud en cola para después de volver a iniciar sesión',
      () async {
    final h = await signedIn((_) async => jsonResponse(401, null));
    final outcome = await h.controller.submit(draft());
    expect(outcome, isA<SubmitQueued>());
    expect((outcome as SubmitQueued).reason, contains('sesión'));
    expect(h.outbox.entries, hasLength(1));
  });

  test('un rechazo 4xx interactivo no queda en cola', () async {
    final h = await signedIn((_) async => jsonResponse(
        400, {'code': 'INVALID_PASSENGER_REQUEST', 'detail': 'x'}));
    final outcome = await h.controller.submit(draft());
    expect(outcome, isA<SubmitRejected>());
    expect(h.outbox.entries, isEmpty);
    expect(h.controller.queued, isEmpty);
    expect(h.controller.rejected, isEmpty);
  });

  test('un rechazo 4xx al reintentar queda marcado y no se reintenta más',
      () async {
    var reject = false;
    final h = await signedIn((_) async {
      if (!reject) throw http.ClientException('sin red');
      return jsonResponse(403, {'code': 'JOURNEY_ACCESS_DENIED', 'detail': 'x'});
    });
    await h.controller.submit(draft());

    reject = true;
    await h.controller.retryQueued();
    expect(h.controller.queued, isEmpty);
    expect(h.controller.rejected.single.rejection, isNotEmpty);
    final posts = h.panicPosts.length;

    await h.controller.retryQueued();
    expect(h.panicPosts.length, posts);

    await h.controller.dismissRejected('req-1');
    expect(h.controller.rejected, isEmpty);
    expect(h.outbox.entries, isEmpty);
  });

  test('retryQueued se detiene al primer fallo de conexión', () async {
    final h = await signedIn((_) async => throw http.ClientException('x'));
    await h.outbox.add('1', draft(id: 'a'));
    await h.outbox.add('1', PanicDraft(
      id: 'b',
      journeyId: 41,
      message: 'otra',
      photo: validatePhoto(jpegBytes),
      activatedAt: DateTime.utc(2026, 11, 28, 14, 5),
    ));
    await h.controller.onSessionStarted();
    expect(h.panicPosts, hasLength(1));
    expect(h.controller.queued, hasLength(2));
  });

  test('onSessionStarted envía las pendientes guardadas', () async {
    final h = await signedIn((_) async => jsonResponse(201, resultBody()));
    await h.outbox.add('1', draft());
    await h.controller.onSessionStarted();
    expect(h.outbox.entries, isEmpty);
  });

  test('se registra en el gancho de inicio de sesión', () async {
    final store = MemorySecureStore();
    store.values[sessionStorageKey] = Session(
      accessToken: testJwt,
      role: 'PASSENGER',
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 5)),
    ).encode();
    final outbox = MemoryPanicOutbox();
    await outbox.add('1', draft());
    final deps = testDependencies(
        (_) async => jsonResponse(201, resultBody()),
        store: store,
        outbox: outbox);
    await deps.session.restore();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(outbox.entries, isEmpty);
  });
}
