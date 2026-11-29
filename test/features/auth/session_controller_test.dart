import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/core/media/image_validator.dart';
import 'package:safebus_mobile/core/network/api_exception.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/auth/data/auth_repository.dart';
import 'package:safebus_mobile/features/auth/data/session_controller.dart';

import '../../support/fakes.dart';

void main() {
  final photo = validatePhoto(jpegBytes);

  test('signIn guarda el token en el almacén seguro y marca autenticado',
      () async {
    final store = MemorySecureStore();
    final deps = testDependencies((_) async => jsonResponse(200, signInBody()),
        store: store);
    await deps.session.signIn(dni: '12345678', password: 'secreto123');
    expect(deps.session.status, SessionStatus.authenticated);
    expect(deps.session.accessToken, 'jwt-token');
    expect(store.values[sessionStorageKey], contains('jwt-token'));
  });

  test('rechaza roles distintos de PASSENGER y no guarda nada', () async {
    final store = MemorySecureStore();
    final deps = testDependencies(
        (_) async => jsonResponse(200, signInBody(role: 'SUPERVISOR')),
        store: store);
    await expectLater(
      deps.session.signIn(dni: '12345678', password: 'secreto123'),
      throwsA(isA<AuthException>()
          .having((e) => e.message, 'message', contains('solo para pasajeros'))),
    );
    expect(store.values, isEmpty);
    expect(deps.session.accessToken, isNull);
  });

  test('credenciales inválidas se traducen al español', () async {
    final deps = testDependencies((_) async =>
        jsonResponse(401, {'code': 'INVALID_CREDENTIALS', 'detail': 'x'}));
    await expectLater(
      deps.session.signIn(dni: '12345678', password: 'mala'),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'DNI o contraseña incorrectos.')),
    );
  });

  test('restore recupera una sesión vigente', () async {
    final store = MemorySecureStore();
    final first = testDependencies((_) async => jsonResponse(200, signInBody()),
        store: store);
    await first.session.signIn(dni: '12345678', password: 'secreto123');

    final reopened = testDependencies((_) async => http.Response('', 500),
        store: store);
    await reopened.session.restore();
    expect(reopened.session.status, SessionStatus.authenticated);
    expect(reopened.session.accessToken, 'jwt-token');
  });

  test('restore descarta una sesión expirada con aviso', () async {
    final store = MemorySecureStore();
    final expired = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
    final first = testDependencies(
        (_) async => jsonResponse(
            200, signInBody(expiresAt: expired.toIso8601String())),
        store: store);
    await first.session.signIn(dni: '12345678', password: 'secreto123');

    final reopened = testDependencies((_) async => http.Response('', 500),
        store: store);
    await reopened.session.restore();
    expect(reopened.session.status, SessionStatus.unauthenticated);
    expect(reopened.session.notice, contains('expiró'));
    expect(store.values, isEmpty);
  });

  test('un 401 en una petición autenticada cierra la sesión local', () async {
    final store = MemorySecureStore();
    final deps = testDependencies((request) async {
      if (request.url.path.endsWith('sign-in')) {
        return jsonResponse(200, signInBody());
      }
      return jsonResponse(401, null);
    }, store: store);
    await deps.session.signIn(dni: '12345678', password: 'secreto123');
    await expectLater(deps.api.getJson('/api/v1/vehicles/1/location'),
        throwsA(isA<ApiException>()));
    expect(deps.session.status, SessionStatus.unauthenticated);
    expect(deps.session.notice, contains('expiró'));
    expect(store.values, isEmpty);
  });

  test('signOut ejecuta ganchos, llama a la API y borra credenciales aunque '
      'la API falle', () async {
    final store = MemorySecureStore();
    final calls = <String>[];
    final deps = testDependencies((request) async {
      calls.add(request.url.path);
      if (request.url.path.endsWith('sign-in')) {
        return jsonResponse(200, signInBody());
      }
      return http.Response('', 500);
    }, store: store);
    var hookRan = false;
    deps.session.addBeforeSignOutHook(() async => hookRan = true);
    await deps.session.signIn(dni: '12345678', password: 'secreto123');
    await deps.session.signOut();
    expect(hookRan, isTrue);
    expect(calls, contains('/api/v1/auth/sign-out'));
    expect(deps.session.status, SessionStatus.unauthenticated);
    expect(deps.session.notice, isNull);
    expect(store.values, isEmpty);
  });

  test('register envía multipart y luego inicia sesión automáticamente',
      () async {
    final paths = <String>[];
    final deps = testDependencies((request) async {
      paths.add('${request.method} ${request.url.path}');
      if (request.url.path == '/api/v1/passengers') {
        expect(request.headers['content-type'], startsWith('multipart/'));
        expect(request.headers.containsKey('Authorization'), isFalse);
        return jsonResponse(201, {'id': 1});
      }
      return jsonResponse(200, signInBody());
    });
    await deps.session
        .register(dni: '12345678', password: 'secreto123', facePhoto: photo);
    expect(paths, ['POST /api/v1/passengers', 'POST /api/v1/auth/sign-in']);
    expect(deps.session.status, SessionStatus.authenticated);
  });

  test('register: errores del backend llegan traducidos y sin sesión',
      () async {
    final deps = testDependencies((_) async =>
        jsonResponse(409, {'code': 'DNI_ALREADY_REGISTERED', 'detail': 'x'}));
    await expectLater(
      deps.session
          .register(dni: '12345678', password: 'secreto123', facePhoto: photo),
      throwsA(isA<ApiException>().having(
          (e) => e.message, 'message', 'Ya existe una cuenta con este DNI.')),
    );
    expect(deps.session.status, isNot(SessionStatus.authenticated));
  });

  test('register: cuenta creada pero login fallido se informa aparte',
      () async {
    final deps = testDependencies((request) async {
      if (request.url.path == '/api/v1/passengers') {
        return jsonResponse(201, {'id': 1});
      }
      return http.Response('', 503);
    });
    await expectLater(
      deps.session
          .register(dni: '12345678', password: 'secreto123', facePhoto: photo),
      throwsA(isA<RegistrationCompletedException>()),
    );
  });
}
