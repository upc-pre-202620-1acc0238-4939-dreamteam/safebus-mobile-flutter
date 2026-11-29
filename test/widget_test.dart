import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/safebus_app.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';

import 'support/fakes.dart';

Future<void> pumpApp(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) handler, {
  MemorySecureStore? store,
}) async {
  await tester.pumpWidget(
    SafeBusApp(dependencies: testDependencies(handler, store: store)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('abre directo en el login de pasajero, sin selector de rol',
      (tester) async {
    await pumpApp(tester, (_) async => http.Response('', 500));

    expect(find.text('Inicia sesión'), findsWidgets);
    expect(find.text('Crear cuenta de pasajero'), findsOneWidget);
    expect(find.text('Selecciona tu rol'), findsNothing);
    expect(find.text('Conductor'), findsNothing);
    expect(find.text('Supervisor'), findsNothing);
  });

  testWidgets('valida DNI y contraseña antes de llamar a la API',
      (tester) async {
    var calls = 0;
    await pumpApp(tester, (_) async {
      calls++;
      return http.Response('', 500);
    });

    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa tu DNI.'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña.'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('login correcto muestra la navegación de pasajero',
      (tester) async {
    await pumpApp(tester, (_) async => jsonResponse(200, signInBody()));

    await tester.enterText(find.widgetWithText(TextFormField, 'DNI'), '12345678');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraseña'), 'secreto123');
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Mi viaje'), findsWidgets);
    expect(find.text('Alertas del bus'), findsOneWidget);
    expect(find.text('Mis solicitudes'), findsOneWidget);
    expect(find.text('Cuenta'), findsOneWidget);
  });

  testWidgets('una cuenta que no es de pasajero queda en el login con error',
      (tester) async {
    await pumpApp(
        tester, (_) async => jsonResponse(200, signInBody(role: 'DRIVER')));

    await tester.enterText(find.widgetWithText(TextFormField, 'DNI'), '12345678');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraseña'), 'secreto123');
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pumpAndSettle();

    expect(find.textContaining('solo para pasajeros'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('credenciales incorrectas muestran el mensaje del backend',
      (tester) async {
    await pumpApp(
        tester,
        (_) async => jsonResponse(
            401, {'code': 'INVALID_CREDENTIALS', 'detail': 'Bad credentials'}));

    await tester.enterText(find.widgetWithText(TextFormField, 'DNI'), '12345678');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraseña'), 'incorrecta');
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pumpAndSettle();

    expect(find.text('DNI o contraseña incorrectos.'), findsOneWidget);
  });

  testWidgets('cerrar sesión vuelve al login', (tester) async {
    final store = MemorySecureStore();
    await pumpApp(tester, (request) async {
      if (request.url.path.endsWith('sign-in')) {
        return jsonResponse(200, signInBody());
      }
      return http.Response('', 204);
    }, store: store);
    await tester.enterText(find.widgetWithText(TextFormField, 'DNI'), '12345678');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraseña'), 'secreto123');
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cerrar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cerrar sesión'));
    await tester.pumpAndSettle();

    expect(find.text('Crear cuenta de pasajero'), findsOneWidget);
    expect(store.values, isEmpty);
  });

  testWidgets('el registro avanza por pasos y valida el DNI', (tester) async {
    await pumpApp(tester, (_) async => http.Response('', 500));

    await tester.tap(find.text('Crear cuenta de pasajero'));
    await tester.pumpAndSettle();
    expect(find.text('Paso 1 de 3'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'DNI'), '123');
    await tester.tap(find.widgetWithText(FilledButton, 'Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('El DNI debe tener exactamente 8 dígitos.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'DNI'), '12345678');
    await tester.tap(find.widgetWithText(FilledButton, 'Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Paso 2 de 3'), findsOneWidget);
    expect(find.text('Foto de rostro'), findsOneWidget);
  });
}
