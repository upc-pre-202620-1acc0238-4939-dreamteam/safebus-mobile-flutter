import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/safebus_app.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/auth/data/session_controller.dart';
import 'package:safebus_mobile/features/journey/data/journey_controller.dart';
import 'package:safebus_mobile/features/journey/domain/active_journey.dart';

import '../support/fakes.dart';

Future<String> _savedSession({String? expiresAt}) async {
  final seed = MemorySecureStore();
  final deps = testDependencies(
      (_) async => jsonResponse(200, signInBody(expiresAt: expiresAt)),
      store: seed);
  await deps.session.signIn(dni: '12345678', password: 'secreto123');
  return seed.values[sessionStorageKey]!;
}

Future<void> _pump(WidgetTester tester, MemorySecureStore store,
    [Future<http.Response> Function(http.Request)? handler]) async {
  await tester.pumpWidget(SafeBusApp(
    dependencies:
        testDependencies(handler ?? (_) async => http.Response('', 500),
            store: store),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('con token vigente abre la pantalla principal y el viaje activo',
      (tester) async {
    final store = MemorySecureStore()
      ..values[sessionStorageKey] = await _savedSession()
      ..values[activeJourneyKey('1')] =
          ActiveJourney.fromApi(journeyBody()).encode();
    await _pump(tester, store);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Iniciar sesión'), findsNothing);
    expect(find.text('ABC-123'), findsOneWidget);
  });

  testWidgets('con token vencido muestra el login con "Tu sesión expiró"',
      (tester) async {
    final expired = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
    final store = MemorySecureStore()
      ..values[sessionStorageKey] =
          await _savedSession(expiresAt: expired.toIso8601String());
    await _pump(tester, store);

    expect(find.text('Inicia sesión'), findsWidgets);
    expect(find.textContaining('Tu sesión expiró'), findsOneWidget);
    expect(store.values.containsKey(sessionStorageKey), isFalse);
  });

  testWidgets('si falla la lectura ofrece reintentar y la sesión se recupera',
      (tester) async {
    final store = FaultySecureStore()
      ..values[sessionStorageKey] = await _savedSession()
      ..failRead = true;
    await _pump(tester, store);

    expect(find.text('No pudimos recuperar tu sesión'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Ir a iniciar sesión'), findsOneWidget);
    expect(store.values.containsKey(sessionStorageKey), isTrue);

    store.failRead = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('desde el error de lectura se puede ir al login',
      (tester) async {
    final store = FaultySecureStore()
      ..values[sessionStorageKey] = await _savedSession()
      ..failRead = true
      ..failDelete = true;
    await _pump(tester, store);

    await tester.tap(find.text('Ir a iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Inicia sesión'), findsWidgets);
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('con borrado fallido y sesión corrupta no queda cargando',
      (tester) async {
    final store = FaultySecureStore()
      ..values[sessionStorageKey] = 'no-es-json'
      ..failDelete = true;
    await _pump(tester, store);

    expect(find.text('Inicia sesión'), findsWidgets);
  });

  testWidgets('cerrar sesión borra todo y otra cuenta no ve datos ajenos',
      (tester) async {
    final store = MemorySecureStore()
      ..values[sessionStorageKey] = await _savedSession()
      ..values[activeJourneyKey('1')] =
          ActiveJourney.fromApi(journeyBody()).encode();
    final deps = testDependencies((request) async {
      if (request.url.path.endsWith('sign-in')) {
        return jsonResponse(200, signInBody(token: fakeJwt('2')));
      }
      return http.Response('', 500);
    }, store: store);
    await tester.pumpWidget(SafeBusApp(dependencies: deps));
    await tester.pumpAndSettle();
    expect(find.text('ABC-123'), findsOneWidget);

    await deps.session.signOut();
    await tester.pumpAndSettle();
    expect(store.values.containsKey(sessionStorageKey), isFalse);
    expect(find.text('ABC-123'), findsNothing);

    await deps.session.signIn(dni: '87654321', password: 'secreto123');
    await tester.pumpAndSettle();
    expect(deps.journey.current, isNull);
    expect(find.text('ABC-123'), findsNothing);
  });
}
