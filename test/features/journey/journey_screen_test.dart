import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/safebus_app.dart';
import 'package:safebus_mobile/core/location/location_gateway.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/auth/domain/session.dart';
import 'package:safebus_mobile/features/auth/data/session_controller.dart';
import 'package:safebus_mobile/features/journey/data/journey_controller.dart';
import 'package:safebus_mobile/features/journey/domain/active_journey.dart';

import '../../support/fakes.dart';

Future<void> pumpSignedIn(
  WidgetTester tester, {
  required Future<http.Response> Function(http.Request) handler,
  MemorySecureStore? store,
  LocationAccess access = LocationAccess.granted,
}) async {
  final secure = store ?? MemorySecureStore();
  secure.values[sessionStorageKey] = Session(
    accessToken: 'jwt-token',
    role: 'PASSENGER',
    expiresAt: DateTime.now().toUtc().add(const Duration(hours: 5)),
  ).encode();
  final deps = testDependencies(handler,
      store: secure, location: FakeLocationGateway(access));
  await tester.pumpWidget(SafeBusApp(dependencies: deps));
  await tester.pumpAndSettle();
}

Future<void> startByManualCode(WidgetTester tester, String code) async {
  await tester.tap(find.text('Ingresar código manualmente'));
  await tester.pumpAndSettle();
  await tester.enterText(find.widgetWithText(TextFormField, 'Código'), code);
  await tester.tap(find.widgetWithText(FilledButton, 'Iniciar viaje'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin viaje activo ofrece escanear o ingresar el código',
      (tester) async {
    await pumpSignedIn(tester, handler: (_) async => http.Response('', 500));

    expect(find.text('Escanear QR'), findsOneWidget);
    expect(find.text('Ingresar código manualmente'), findsOneWidget);
    expect(find.text('Finalizar viaje'), findsNothing);
  });

  testWidgets('el código manual vacío no llama a la API', (tester) async {
    var calls = 0;
    await pumpSignedIn(tester, handler: (_) async {
      calls++;
      return http.Response('', 500);
    });

    await startByManualCode(tester, '   ');

    expect(find.text('Ingresa el código de la unidad.'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('iniciar por código muestra placa, empresa, ruta y conductor',
      (tester) async {
    await pumpSignedIn(tester,
        handler: (_) async => jsonResponse(201, journeyBody()));

    await startByManualCode(tester, ' QR-7 ');

    expect(find.text('ABC-123'), findsOneWidget);
    expect(find.text('Transportes Lima'), findsOneWidget);
    expect(find.text('Empresa validada'), findsOneWidget);
    expect(find.text('Ruta 5'), findsOneWidget);
    expect(find.text('Centro → Norte'), findsOneWidget);
    expect(find.text('Carlos P.'), findsOneWidget);
    expect(find.text('Finalizar viaje'), findsOneWidget);
  });

  testWidgets('empresa no validada se indica', (tester) async {
    await pumpSignedIn(tester,
        handler: (_) async => jsonResponse(201, journeyBody(validated: false)));

    await startByManualCode(tester, 'QR-7');

    expect(find.text('Empresa no validada'), findsOneWidget);
  });

  testWidgets('un QR inválido muestra el error y deja iniciar de nuevo',
      (tester) async {
    await pumpSignedIn(
      tester,
      handler: (_) async =>
          jsonResponse(422, {'code': 'BUS_QR_INVALID', 'detail': 'x'}),
    );

    await startByManualCode(tester, 'MALO');

    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    expect(find.text('Escanear QR'), findsOneWidget);
  });

  testWidgets('sin permiso de ubicación el viaje sigue y se avisa',
      (tester) async {
    await pumpSignedIn(
      tester,
      handler: (_) async => jsonResponse(201, journeyBody()),
      access: LocationAccess.denied,
    );

    await startByManualCode(tester, 'QR-7');

    expect(find.text('ABC-123'), findsOneWidget);
    expect(find.textContaining('Sin permiso de ubicación'), findsOneWidget);
    expect(find.text('Permitir ubicación'), findsOneWidget);
  });

  testWidgets('finalizar pide confirmación y vuelve al inicio', (tester) async {
    await pumpSignedIn(tester, handler: (request) async {
      if (request.url.path.endsWith('/end')) {
        return jsonResponse(200, {'status': 'ENDED'});
      }
      return jsonResponse(201, journeyBody());
    });
    await startByManualCode(tester, 'QR-7');

    final endButton = find.widgetWithText(OutlinedButton, 'Finalizar viaje');
    await tester.ensureVisible(endButton);
    await tester.pumpAndSettle();
    await tester.tap(endButton);
    await tester.pumpAndSettle();
    expect(find.text('¿Quieres terminar tu viaje ahora?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Finalizar'));
    await tester.pumpAndSettle();

    expect(find.text('Escanear QR'), findsOneWidget);
    expect(find.text('ABC-123'), findsNothing);
  });

  testWidgets('al reabrir la app se recupera el viaje activo', (tester) async {
    final store = MemorySecureStore();
    store.values[activeJourneyStorageKey] = _journeyJson();
    await pumpSignedIn(tester,
        handler: (_) async => http.Response('', 500), store: store);

    expect(find.text('ABC-123'), findsOneWidget);
    expect(find.text('Finalizar viaje'), findsOneWidget);
  });

  testWidgets('informa que el fin automático está activo con la app abierta',
      (tester) async {
    await pumpSignedIn(tester,
        handler: (_) async => jsonResponse(201, journeyBody()));
    await startByManualCode(tester, 'QR-7');

    expect(find.textContaining('automáticamente cuando te alejes'),
        findsOneWidget);
  });

  testWidgets('sin busId avisa que el fin automático no está disponible',
      (tester) async {
    await pumpSignedIn(tester,
        handler: (_) async => jsonResponse(201, journeyBody(busId: null)));
    await startByManualCode(tester, 'QR-7');

    expect(find.textContaining('No pudimos identificar la unidad'),
        findsOneWidget);
  });
}

String _journeyJson() => ActiveJourney.fromApi(journeyBody()).encode();
