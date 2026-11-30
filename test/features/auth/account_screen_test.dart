import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/app_dependencies.dart';
import 'package:safebus_mobile/app/safebus_app.dart';
import 'package:safebus_mobile/core/config/app_config.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/auth/data/account_profile_controller.dart';
import 'package:safebus_mobile/features/auth/data/session_controller.dart';
import 'package:safebus_mobile/features/auth/domain/session.dart';

import '../../support/fakes.dart';

const _mePath = '/api/v1/passengers/me';
const _photoPath = '/api/v1/passengers/me/photo';

// Datos ficticios: ningún DNI ni foto reales.
const _dniOf = {'1': '10000001', '2': '10000002'};

final _pngBase = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAA'
    'DUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');
final _photoOf = {
  '1': Uint8List.fromList(_pngBase),
  '2': Uint8List.fromList([..._pngBase, 0]),
};

String _tokenOwner(http.Request request) {
  final token = request.headers['Authorization']!.substring('Bearer '.length);
  final payload = token.split('.')[1];
  final json =
      jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(payload))));
  return (json as Map)['sub'] as String;
}

class _Backend {
  final requests = <http.Request>[];
  final heldMe = <String, Completer<void>>{};
  bool failProfile = false;

  Iterable<http.Request> to(String path) =>
      requests.where((r) => r.url.path == path);

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path;
    if (path == '/api/v1/auth/sign-in') {
      final dni = (jsonDecode(request.body) as Map)['loginId'] as String;
      return jsonResponse(
          200, signInBody(token: fakeJwt(dni == _dniOf['1'] ? '1' : '2')));
    }
    if (path == '/api/v1/auth/sign-out') return http.Response('', 204);
    if (path == _mePath || path == _photoPath) {
      final owner = _tokenOwner(request);
      await heldMe[owner]?.future;
      if (failProfile) return jsonResponse(500, {'code': 'INTERNAL'});
      if (path == _mePath) return jsonResponse(200, {'dni': _dniOf[owner]});
      return http.Response.bytes(_photoOf[owner]!, 200,
          headers: {'content-type': 'image/png', 'cache-control': 'no-store'});
    }
    return http.Response('', 404);
  }
}

Future<(AppDependencies, MemorySecureStore)> _pump(
  WidgetTester tester,
  _Backend backend, {
  String owner = '1',
}) async {
  final store = MemorySecureStore();
  store.values[sessionStorageKey] = Session(
    accessToken: fakeJwt(owner),
    role: 'PASSENGER',
    expiresAt: DateTime.now().toUtc().add(const Duration(hours: 5)),
  ).encode();
  final deps = testDependencies(backend.handle, store: store);
  await tester.pumpWidget(SafeBusApp(dependencies: deps));
  await tester.pumpAndSettle();
  return (deps, store);
}

Future<void> _openAccount(WidgetTester tester) async {
  await tester.tap(find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text('Cuenta'),
  ));
  await tester.pumpAndSettle();
}

Uint8List _shownPhoto(WidgetTester tester) {
  final image = tester.widget<Image>(find.byType(Image));
  return (image.image as MemoryImage).bytes;
}

Future<void> _confirmSignOut(WidgetTester tester) async {
  await tester.tap(find.text('Cerrar sesión'));
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(FilledButton),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('muestra la foto y el DNI de la cuenta con la sesión actual',
      (tester) async {
    final backend = _Backend();
    final (_, store) = await _pump(tester, backend);

    await _openAccount(tester);

    expect(find.text('DNI: ${_dniOf['1']}'), findsOneWidget);
    expect(_shownPhoto(tester), _photoOf['1']);
    expect(find.text('Pasajero'), findsNothing);
    expect(find.text('Sesión iniciada'), findsNothing);

    for (final path in [_mePath, _photoPath]) {
      final request = backend.to(path).single;
      expect(request.method, 'GET');
      expect(_tokenOwner(request), '1');
      expect(request.url.queryParameters, isEmpty);
    }
    // Nada del perfil toca el disco: solo la sesión está en el almacén.
    expect(store.values.keys, [sessionStorageKey]);
    expect(store.values.values.join(), isNot(contains(_dniOf['1']!)));
  });

  testWidgets('no consulta la API hasta abrir la pestaña Cuenta',
      (tester) async {
    final backend = _Backend();
    await _pump(tester, backend);

    expect(backend.to(_mePath), isEmpty);
    expect(backend.to(_photoPath), isEmpty);
  });

  testWidgets('muestra carga mientras espera la respuesta', (tester) async {
    final backend = _Backend()..heldMe['1'] = Completer<void>();
    await _pump(tester, backend);

    await tester.tap(find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Cuenta'),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.textContaining('DNI:'), findsNothing);

    backend.heldMe['1']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('DNI: ${_dniOf['1']}'), findsOneWidget);
  });

  testWidgets(
      'si falla muestra el error con Reintentar y Cerrar sesión sigue '
      'funcionando', (tester) async {
    final backend = _Backend()..failProfile = true;
    final (deps, _) = await _pump(tester, backend);

    await _openAccount(tester);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.textContaining('DNI:'), findsNothing);
    expect(deps.profile.status, AccountProfileStatus.error);

    backend.failProfile = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsNothing);
    expect(find.text('DNI: ${_dniOf['1']}'), findsOneWidget);

    backend.failProfile = true;
    await deps.profile.load();
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);

    await _confirmSignOut(tester);
    expect(deps.session.status, SessionStatus.unauthenticated);
    expect(deps.profile.status, AccountProfileStatus.idle);
  });

  testWidgets('Cerrar sesión limpia el DNI y la foto de la memoria y la caché',
      (tester) async {
    final backend = _Backend();
    final (deps, _) = await _pump(tester, backend);
    await _openAccount(tester);
    final provider = deps.profile.photo!;
    expect(PaintingBinding.instance.imageCache.containsKey(provider), isTrue);

    await _confirmSignOut(tester);

    expect(deps.profile.dni, isNull);
    expect(deps.profile.photo, isNull);
    expect(deps.profile.status, AccountProfileStatus.idle);
    expect(PaintingBinding.instance.imageCache.containsKey(provider), isFalse);
    expect(find.textContaining('DNI:'), findsNothing);
  });

  testWidgets(
      'al cambiar de cuenta nunca se ven el DNI ni la foto de la anterior',
      (tester) async {
    final backend = _Backend();
    final (deps, _) = await _pump(tester, backend);
    await _openAccount(tester);
    expect(find.text('DNI: ${_dniOf['1']}'), findsOneWidget);
    final previous = deps.profile.photo!;

    await deps.session.signOut();
    await tester.pumpAndSettle();
    await deps.session.signIn(dni: _dniOf['2']!, password: 'secreto123');
    await tester.pumpAndSettle();

    expect(find.textContaining(_dniOf['1']!), findsNothing);
    expect(PaintingBinding.instance.imageCache.containsKey(previous), isFalse);

    await _openAccount(tester);
    expect(find.text('DNI: ${_dniOf['2']}'), findsOneWidget);
    expect(find.textContaining(_dniOf['1']!), findsNothing);
    expect(_shownPhoto(tester), _photoOf['2']);
    expect(_tokenOwner(backend.to(_mePath).last), '2');
  });

  testWidgets(
      'la respuesta tardía de la cuenta anterior no pisa a la cuenta nueva',
      (tester) async {
    final backend = _Backend()..heldMe['1'] = Completer<void>();
    final (deps, _) = await _pump(tester, backend);
    await tester.tap(find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Cuenta'),
    ));
    await tester.pump();
    await tester.pump();
    expect(deps.profile.status, AccountProfileStatus.loading);

    await deps.session.signOut();
    await tester.pumpAndSettle();
    await deps.session.signIn(dni: _dniOf['2']!, password: 'secreto123');
    await tester.pumpAndSettle();
    await _openAccount(tester);
    expect(find.text('DNI: ${_dniOf['2']}'), findsOneWidget);

    backend.heldMe['1']!.complete();
    await tester.pumpAndSettle();

    expect(find.text('DNI: ${_dniOf['2']}'), findsOneWidget);
    expect(find.textContaining(_dniOf['1']!), findsNothing);
    expect(deps.profile.dni, _dniOf['2']);
    expect(deps.profile.photo, isA<MemoryImage>());
    expect((deps.profile.photo as MemoryImage).bytes, _photoOf['2']);
  });

  testWidgets(
      'Ver términos y uso de datos abre el mismo contenido del registro',
      (tester) async {
    final backend = _Backend();
    await _pump(tester, backend);
    await _openAccount(tester);

    await tester.tap(find.text('Ver términos y uso de datos'));
    await tester.pumpAndSettle();

    expect(find.text('Términos y uso de datos'), findsOneWidget);
    expect(find.textContaining('SafeBus usa tu DNI y la foto de tu rostro'),
        findsOneWidget);
    expect(
        find.textContaining(
            'Versión de los términos: ${AppConfig.termsVersion}.'),
        findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Términos y uso de datos'), findsNothing);
  });
}
