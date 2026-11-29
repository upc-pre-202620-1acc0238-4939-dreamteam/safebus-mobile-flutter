import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/safebus_app.dart';
import 'package:safebus_mobile/core/media/image_validator.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/auth/data/session_controller.dart';
import 'package:safebus_mobile/features/auth/domain/session.dart';
import 'package:safebus_mobile/features/panic_request/data/panic_outbox.dart';

import '../../support/fakes.dart';

// PNG mínimo válido de 1x1 para que Image.memory pueda decodificarlo.
final _png = validatePhoto(
  Uint8List.fromList(const [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
    0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xFF, 0xFF, 0x3F,
    0x00, 0x05, 0xFE, 0x02, 0xFE, 0xA7, 0x35, 0x81, 0x84, 0x00, 0x00, 0x00,
    0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ]),
);

Future<MemoryPanicOutbox> pumpJourney(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) panicHandler, {
  MemoryPanicOutbox? outbox,
}) async {
  final store = MemorySecureStore();
  store.values[sessionStorageKey] = Session(
    accessToken: 'jwt-token',
    role: 'PASSENGER',
    expiresAt: DateTime.now().toUtc().add(const Duration(hours: 5)),
  ).encode();
  final box = outbox ?? MemoryPanicOutbox();
  final deps = testDependencies((request) async {
    if (request.url.path == '/api/v1/journeys') {
      return jsonResponse(201, journeyBody());
    }
    return panicHandler(request);
  }, store: store, photoPicker: FakePhotoPicker(_png), outbox: box);
  await tester.pumpWidget(SafeBusApp(dependencies: deps));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Ingresar código manualmente'));
  await tester.pumpAndSettle();
  await tester.enterText(find.widgetWithText(TextFormField, 'Código'), 'QR-1');
  await tester.tap(find.widgetWithText(FilledButton, 'Iniciar viaje'));
  await tester.pumpAndSettle();
  return box;
}

Future<void> openPanic(WidgetTester tester) async {
  final button = find.text('Solicitar ayuda de seguridad');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> composeAndReview(WidgetTester tester) async {
  await tester.enterText(
      find.widgetWithText(TextFormField, 'Describe el incidente'),
      'Hay una pelea');
  await tester.tap(find.text('Tomar foto'));
  await tester.pumpAndSettle();
  final review = find.widgetWithText(FilledButton, 'Revisar');
  await tester.ensureVisible(review);
  await tester.tap(review);
  await tester.pumpAndSettle();
}

Future<void> send(WidgetTester tester) async {
  final button = find.text('Enviar solicitud');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('valida mensaje y foto antes de pasar a la revisión',
      (tester) async {
    await pumpJourney(tester, (_) async => http.Response('', 500));
    await openPanic(tester);

    final review = find.widgetWithText(FilledButton, 'Revisar');
    await tester.ensureVisible(review);
    await tester.tap(review);
    await tester.pumpAndSettle();
    expect(find.text('Describe brevemente el incidente.'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Describe el incidente'), 'Pelea');
    await tester.ensureVisible(review);
    await tester.tap(review);
    await tester.pumpAndSettle();
    expect(find.text('Agrega una foto del incidente para continuar.'),
        findsOneWidget);
    expect(find.text('Revisa antes de enviar'), findsNothing);
  });

  testWidgets('redactar, revisar y enviar muestra el estado y los pasajeros',
      (tester) async {
    final box = await pumpJourney(
        tester,
        (_) async => jsonResponse(201, {
              'requestId': 'x',
              'status': 'ATTACHED',
              'receivedAt': '2026-11-28T14:00:00Z',
              'groupStatus': 'AWAITING_APPROVAL',
              'contributorCount': 3,
            }));
    await openPanic(tester);
    await composeAndReview(tester);

    expect(find.text('Revisa antes de enviar'), findsOneWidget);
    expect(find.text('Hay una pelea'), findsOneWidget);

    await send(tester);

    expect(find.text('Solicitud sumada a un reporte en curso'), findsOneWidget);
    expect(find.text('En revisión por la empresa'), findsOneWidget);
    expect(find.text('3 de 3 pasajeros'), findsOneWidget);
    expect(box.entries, isEmpty);
  });

  testWidgets('LATE muestra "No aplica" y sin reporte asociado',
      (tester) async {
    await pumpJourney(
        tester,
        (_) async => jsonResponse(201, {
              'requestId': 'x',
              'status': 'LATE',
              'receivedAt': '2026-11-28T14:00:00Z',
              'groupStatus': null,
              'contributorCount': null,
            }));
    await openPanic(tester);
    await composeAndReview(tester);
    await send(tester);

    expect(find.text('Solicitud recibida fuera de tiempo'), findsOneWidget);
    expect(find.text('Sin reporte asociado'), findsOneWidget);
    expect(find.text('No aplica'), findsOneWidget);
  });

  testWidgets('sin conexión queda guardada y aparece como pendiente',
      (tester) async {
    final box = await pumpJourney(
        tester, (_) async => throw http.ClientException('sin red'));
    await openPanic(tester);
    await composeAndReview(tester);
    await send(tester);

    expect(find.text('Guardada en tu teléfono'), findsOneWidget);
    expect(box.entries, hasLength(1));

    await tester.tap(find.widgetWithText(FilledButton, 'Listo'));
    await tester.pumpAndSettle();
    expect(find.text('1 solicitud pendiente de envío'), findsOneWidget);
  });

  testWidgets('un rechazo del backend se muestra y permite corregir',
      (tester) async {
    await pumpJourney(
        tester,
        (_) async => jsonResponse(
            400, {'code': 'INVALID_PASSENGER_REQUEST', 'detail': 'x'}));
    await openPanic(tester);
    await composeAndReview(tester);
    await send(tester);

    expect(find.text('Solicitud enviada'), findsNothing);
    expect(find.text('Enviar solicitud'), findsOneWidget);
  });
}
