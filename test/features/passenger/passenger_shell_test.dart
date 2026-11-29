import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/app_dependencies.dart';
import 'package:safebus_mobile/app/safebus_app.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/auth/data/session_controller.dart';
import 'package:safebus_mobile/features/auth/domain/session.dart';

import '../../support/fakes.dart';

const _requestsPath = '/api/v1/passenger-requests/mine';
const _historyPath = '/api/v1/vehicles/7/safety-history';

String _tokenOwner(http.Request request) {
  final token = request.headers['Authorization']!.substring('Bearer '.length);
  final payload = token.split('.')[1];
  final json =
      jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(payload))));
  return (json as Map)['sub'] as String;
}

/// Backend de prueba: cada cuenta recibe datos propios y las respuestas de
/// solicitudes e historial pueden retenerse por cuenta para simular que llegan
/// tarde.
class _Backend {
  final requests = <http.Request>[];
  final heldRequests = <String, Completer<void>>{};
  final heldHistory = <String, Completer<void>>{};
  int journeyId = 41;
  int shiftId = 12;

  Iterable<http.Request> to(String path) =>
      requests.where((r) => r.url.path == path);

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path;
    if (path == '/api/v1/auth/sign-in') {
      final dni = (jsonDecode(request.body) as Map)['loginId'] as String;
      return jsonResponse(
          200, signInBody(token: fakeJwt(dni == '11111111' ? '1' : '2')));
    }
    if (path == '/api/v1/auth/sign-out') return http.Response('', 204);
    if (path.endsWith('/end')) return jsonResponse(200, {'status': 'ENDED'});
    if (path == '/api/v1/journeys') {
      return jsonResponse(
          201, journeyBody(journeyId: journeyId, shiftId: shiftId));
    }
    final owner = _tokenOwner(request);
    if (path == _requestsPath) {
      await heldRequests[owner]?.future;
      return jsonResponse(200, {
        'items': [
          {
            'requestId': 'r-$owner',
            'message': 'Hay una pelea',
            'groupReference': 'GRP-$owner',
            'status': 'ACTIVE',
          },
        ],
      });
    }
    if (path == _historyPath) {
      await heldHistory[owner]?.future;
      return jsonResponse(200, {
        'items': [
          {
            'reference': 'REF-$owner',
            'source': 'PASSENGER_GROUP',
            'state': 'ACTIVE',
            'stateLabel': 'Activa',
            'requestCount': 3,
          },
        ],
      });
    }
    return http.Response('', 404);
  }
}

Future<AppDependencies> _pump(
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
  return deps;
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'en Mi viaje no consulta alertas ni solicitudes, tampoco al iniciar '
      'el viaje', (tester) async {
    final backend = _Backend();
    final deps = await _pump(tester, backend);

    await deps.journey.start('QR-1');
    await tester.pumpAndSettle();

    expect(deps.journey.current, isNotNull);
    expect(backend.to(_historyPath), isEmpty);
    expect(backend.to(_requestsPath), isEmpty);
  });

  testWidgets('cada pestaña consulta al abrirse por primera vez y no repite',
      (tester) async {
    final backend = _Backend();
    final deps = await _pump(tester, backend);
    await deps.journey.start('QR-1');
    await tester.pumpAndSettle();

    await _openTab(tester, 'Alertas del bus');
    expect(backend.to(_historyPath), hasLength(1));
    expect(backend.to(_historyPath).single.url.queryParameters,
        {'shiftId': '12'});
    expect(find.text('Reporte REF-1'), findsOneWidget);

    await _openTab(tester, 'Mis solicitudes');
    expect(backend.to(_requestsPath), hasLength(1));
    expect(find.text('GRP-1'), findsOneWidget);

    await _openTab(tester, 'Mi viaje');
    await _openTab(tester, 'Alertas del bus');
    await _openTab(tester, 'Mis solicitudes');
    expect(backend.to(_historyPath), hasLength(1));
    expect(backend.to(_requestsPath), hasLength(1));
  });

  testWidgets(
      'un viaje nuevo en el mismo bus recarga al abrir las alertas, no antes',
      (tester) async {
    final backend = _Backend();
    final deps = await _pump(tester, backend);
    await deps.journey.start('QR-1');
    await tester.pumpAndSettle();
    await _openTab(tester, 'Alertas del bus');
    await _openTab(tester, 'Mi viaje');
    expect(backend.to(_historyPath), hasLength(1));

    await deps.journey.endManually();
    backend
      ..journeyId = 42
      ..shiftId = 13;
    await deps.journey.start('QR-1');
    await tester.pumpAndSettle();
    expect(backend.to(_historyPath), hasLength(1));

    await _openTab(tester, 'Alertas del bus');
    expect(backend.to(_historyPath), hasLength(2));
    expect(backend.to(_historyPath).last.url.queryParameters,
        {'shiftId': '13'});
  });

  testWidgets(
      'al cambiar de cuenta, solicitudes no muestra datos ni respuestas '
      'tardías de la anterior', (tester) async {
    final backend = _Backend();
    final deps = await _pump(tester, backend);

    await _openTab(tester, 'Mis solicitudes');
    expect(find.text('GRP-1'), findsOneWidget);

    backend.heldRequests['1'] = Completer<void>();
    await tester.tap(find.byTooltip('Actualizar'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await deps.session.signOut();
    await tester.pumpAndSettle();
    await deps.session.signIn(dni: '22222222', password: 'secreto123');
    await tester.pumpAndSettle();
    expect(deps.session.userId, '2');
    expect(find.text('GRP-1'), findsNothing);

    await _openTab(tester, 'Mis solicitudes');
    expect(find.text('GRP-2'), findsOneWidget);
    expect(find.text('GRP-1'), findsNothing);

    backend.heldRequests['1']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('GRP-2'), findsOneWidget);
    expect(find.text('GRP-1'), findsNothing);
  });

  testWidgets(
      'al cambiar de cuenta, alertas no muestra datos ni respuestas tardías '
      'de la anterior aunque B viaje en el mismo bus', (tester) async {
    final backend = _Backend();
    final deps = await _pump(tester, backend);
    await deps.journey.start('QR-1');
    await tester.pumpAndSettle();
    await _openTab(tester, 'Alertas del bus');
    expect(find.text('Reporte REF-1'), findsOneWidget);

    backend.heldHistory['1'] = Completer<void>();
    await tester.tap(find.byTooltip('Actualizar'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await deps.session.signOut();
    await tester.pumpAndSettle();
    await deps.session.signIn(dni: '22222222', password: 'secreto123');
    await tester.pumpAndSettle();
    expect(find.text('Reporte REF-1'), findsNothing);

    await _openTab(tester, 'Alertas del bus');
    expect(find.text('Sin viaje activo'), findsOneWidget);

    backend.journeyId = 50;
    await deps.journey.start('QR-1');
    await tester.pumpAndSettle();
    expect(find.text('Reporte REF-2'), findsOneWidget);
    expect(find.text('Reporte REF-1'), findsNothing);
    expect(backend.to(_historyPath).map(_tokenOwner).last, '2');

    backend.heldHistory['1']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Reporte REF-2'), findsOneWidget);
    expect(find.text('Reporte REF-1'), findsNothing);
  });
}
