import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/app_dependencies.dart';
import 'package:safebus_mobile/core/media/image_validator.dart';
import 'package:safebus_mobile/features/panic_request/data/outbox_database.dart';
import 'package:safebus_mobile/features/panic_request/data/panic_outbox.dart';
import 'package:safebus_mobile/features/panic_request/data/panic_request_controller.dart';
import 'package:safebus_mobile/features/panic_request/domain/panic_request.dart';

import '../../support/fakes.dart';

Map<String, dynamic> resultBody() => {
      'requestId': 'req-1',
      'status': 'COUNTED',
      'receivedAt': '2026-11-28T14:00:00Z',
      'groupStatus': 'COLLECTING',
      'contributorCount': 1,
    };

PanicDraft draft(String id) => PanicDraft(
      id: id,
      journeyId: 41,
      message: 'Hay una pelea',
      photo: validatePhoto(jpegBytes),
      activatedAt: DateTime.utc(2026, 11, 28, 14, 0, 0, 123),
    );

class TwoAccounts {
  TwoAccounts({this.panicHandler}) {
    deps = testDependencies((request) async {
      requests.add(request);
      if (request.url.path.endsWith('sign-in')) {
        return jsonResponse(200, signInBody(token: fakeJwt(account)));
      }
      if (request.url.path == '/api/v1/passenger-requests') {
        return panicHandler!(request);
      }
      return jsonResponse(200, null);
    }, outbox: outbox);
  }

  final Future<http.Response> Function(http.Request)? panicHandler;
  final outbox = MemoryPanicOutbox();
  final requests = <http.Request>[];
  String account = '1';
  late final AppDependencies deps;

  PanicRequestController get controller => deps.panicRequests;
  Iterable<http.Request> get panicPosts =>
      requests.where((r) => r.url.path == '/api/v1/passenger-requests');

  Future<void> signInAs(String sub) async {
    account = sub;
    await deps.session.signIn(dni: '12345678', password: 'secreto123');
  }
}

void main() {
  test(
      'A encola, cierra sesión y entra B: B no ve ni envía; A recupera la suya',
      () async {
    var online = false;
    final h = TwoAccounts(panicHandler: (_) async {
      if (!online) throw http.ClientException('sin red');
      return jsonResponse(201, resultBody());
    });

    await h.signInAs('1');
    expect(await h.controller.submit(draft('req-a')), isA<SubmitQueued>());
    expect(h.controller.queued, hasLength(1));

    await h.deps.session.signOut();
    expect(h.controller.queued, isEmpty);
    expect(h.outbox.entries.keys, ['req-a']);

    online = true;
    final postsBeforeB = h.panicPosts.length;
    await h.signInAs('2');
    await h.controller.retryQueued();
    expect(h.controller.queued, isEmpty);
    expect(h.controller.rejected, isEmpty);
    expect(h.panicPosts.length, postsBeforeB);
    expect(h.outbox.entries.keys, ['req-a']);

    await h.controller.dismissRejected('req-a');
    expect(h.outbox.entries.keys, ['req-a']);

    await h.deps.session.signOut();
    await h.signInAs('1');
    expect(h.controller.queued, isEmpty);
    expect(h.outbox.entries, isEmpty);
    final post = h.panicPosts.last;
    expect(post.headers['Authorization'], 'Bearer ${fakeJwt('1')}');
    final body = utf8.decode(post.bodyBytes, allowMalformed: true);
    expect(body, contains('req-a'));
    expect(body, contains('2026-11-28T14:00:00.123Z'));
  });

  test('B encola lo suyo sin tocar lo de A', () async {
    final h = TwoAccounts(
        panicHandler: (_) async => throw http.ClientException('sin red'));
    await h.signInAs('1');
    await h.controller.submit(draft('req-a'));
    await h.deps.session.signOut();

    await h.signInAs('2');
    await h.controller.submit(draft('req-b'));
    expect(h.controller.queued.map((e) => e.id), ['req-b']);
    expect(h.outbox.owners, {'req-a': '1', 'req-b': '2'});
  });

  test('sin sesión no se encola y se avisa', () async {
    final h = TwoAccounts(panicHandler: (_) async => jsonResponse(201, {}));
    final outcome = await h.controller.submit(draft('req-x'));
    expect(outcome, isA<SubmitRejected>());
    expect(h.outbox.entries, isEmpty);
  });

  test('un reintento en curso se corta si la sesión cambia de cuenta',
      () async {
    final firstPost = Completer<http.Response>();
    var posts = 0;
    final h = TwoAccounts(panicHandler: (_) {
      posts++;
      if (posts == 1) return firstPost.future;
      return Future.value(jsonResponse(201, resultBody()));
    });
    await h.signInAs('1');
    await h.outbox.add('1', draft('a1'));
    await h.outbox.add(
        '1',
        PanicDraft(
          id: 'a2',
          journeyId: 41,
          message: 'otra',
          photo: validatePhoto(jpegBytes),
          activatedAt: DateTime.utc(2026, 11, 28, 14, 5),
        ));
    final retry = h.controller.retryQueued();
    await Future<void>.delayed(Duration.zero);
    expect(posts, 1);

    await h.deps.session.signOut();
    await h.signInAs('2');
    firstPost.complete(http.Response('', 503));
    await retry;

    expect(posts, 1, reason: 'a2 no debe salir con la sesión de B');
    expect(h.outbox.entries.keys, containsAll(['a1', 'a2']));
    expect(h.controller.queued, isEmpty);
    expect(h.outbox.entries['a1']!.attempts, 1);
  });

  test('un 401 tardío de otra cuenta no cierra la sesión vigente', () async {
    final h = TwoAccounts(panicHandler: (_) async => jsonResponse(201, {}));
    await h.signInAs('2');
    await h.deps.session.handleUnauthorized(usedToken: fakeJwt('1'));
    expect(h.deps.session.userId, '2');
    await h.deps.session.handleUnauthorized(usedToken: fakeJwt('2'));
    expect(h.deps.session.userId, isNull);
  });

  group('Drift', () {
    late OutboxDatabase db;
    setUp(() => db = OutboxDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('cada cuenta solo ve, cuenta y borra lo suyo', () async {
      await db.add('1', draft('r1'));
      await db.add('2', draft('r2'));
      expect((await db.all('1')).map((e) => e.id), ['r1']);
      expect((await db.all('2')).map((e) => e.id), ['r2']);

      await db.recordAttempt('2', 'r1');
      await db.markRejected('2', 'r1', 'x');
      await db.remove('2', 'r1');
      final entry = (await db.all('1')).single;
      expect(entry.attempts, 0);
      expect(entry.isRejected, isFalse);

      await db.add('2', draft('r1'));
      expect((await db.all('2')).map((e) => e.id), ['r2']);
    });
  });

  group('Drift migración', () {
    test('migración 1 -> 2 conserva filas viejas pero no las lista', () async {
      final legacy = NativeDatabase.memory(setup: (raw) {
        raw.execute('''
          CREATE TABLE outbox_requests (
            id TEXT NOT NULL PRIMARY KEY,
            journey_id INTEGER NOT NULL,
            message TEXT NOT NULL,
            activated_at TEXT NOT NULL,
            photo_bytes BLOB NOT NULL,
            photo_content_type TEXT NOT NULL,
            photo_filename TEXT NOT NULL,
            attempts INTEGER NOT NULL DEFAULT 0,
            rejection TEXT NULL
          )''');
        raw.execute(
            "INSERT INTO outbox_requests (id, journey_id, message, activated_at, "
            "photo_bytes, photo_content_type, photo_filename) VALUES "
            "('old', 41, 'm', '2026-11-28T14:00:00.000Z', x'FFD8FF', "
            "'image/jpeg', 'f.jpg')");
        raw.execute('PRAGMA user_version = 1');
      });
      final migrated = OutboxDatabase(legacy);
      addTearDown(migrated.close);

      expect(await migrated.all('1'), isEmpty);
      final rows = await migrated
          .customSelect('SELECT id, owner_id FROM outbox_requests')
          .get();
      expect(rows, hasLength(1));
      expect(rows.single.read<String?>('owner_id'), isNull);

      await migrated.recordAttempt('1', 'old');
      await migrated.remove('1', 'old');
      expect(
          await migrated.customSelect('SELECT id FROM outbox_requests').get(),
          hasLength(1));
      await migrated.add('1', draft('new'));
      expect((await migrated.all('1')).map((e) => e.id), ['new']);
    });
  });

  test('las filas antiguas sin dueño no se muestran ni se envían', () async {
    final h =
        TwoAccounts(panicHandler: (_) async => jsonResponse(201, resultBody()));
    h.outbox.addLegacy(draft('old'));
    await h.signInAs('1');
    await h.controller.retryQueued();
    expect(h.controller.queued, isEmpty);
    expect(h.panicPosts, isEmpty);
    expect(h.outbox.entries.keys, ['old']);
  });
}
