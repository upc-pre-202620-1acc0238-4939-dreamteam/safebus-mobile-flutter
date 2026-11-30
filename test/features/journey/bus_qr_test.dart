import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safebus_mobile/app/safebus_app.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/auth/data/session_controller.dart';
import 'package:safebus_mobile/features/auth/domain/session.dart';
import 'package:safebus_mobile/features/journey/domain/active_journey.dart';

import '../../support/fakes.dart';

void main() {
  group('normalizeBusQrCode', () {
    test('un URI válido envía solo el code', () {
      expect(normalizeBusQrCode('safebus://bus/7?code=ABC-123'), 'ABC-123');
      expect(
          normalizeBusQrCode('  safebus://bus/7?code=ABC-123 \n'), 'ABC-123');
    });

    test('un texto sin el esquema se envía como hoy', () {
      expect(normalizeBusQrCode('  abc \n'), 'abc');
      expect(normalizeBusQrCode('QR-1'), 'QR-1');
      expect(
          normalizeBusQrCode('https://bus/7?code=x'), 'https://bus/7?code=x');
      expect(normalizeBusQrCode('   '), isNull);
      expect(normalizeBusQrCode(''), isNull);
      expect(normalizeBusQrCode(null), isNull);
    });

    test('el code se decodifica (porcentaje UTF-8 y + como espacio)', () {
      expect(
          normalizeBusQrCode('safebus://bus/7?code=a%2Fb%3Dc%26d'), 'a/b=c&d');
      expect(
          normalizeBusQrCode('safebus://bus/7?code=%C3%B1and%C3%BA'), 'ñandú');
      expect(normalizeBusQrCode('safebus://bus/7?code=a+b'), 'a b');
      expect(normalizeBusQrCode('safebus://bus/7?code=a%2Bb'), 'a+b');
      expect(normalizeBusQrCode('safebus://bus/7?code=a%3Fb%23c'), 'a?b#c');
    });

    test('lo que emite BusQr.encoded() de Supervisor se interpreta', () {
      final encoded =
          'safebus://bus/12?code=${Uri.encodeQueryComponent('Ruta 5/ñ&x=1')}';
      expect(normalizeBusQrCode(encoded), 'Ruta 5/ñ&x=1');
    });

    for (final invalid in <String, String>{
      'host distinto': 'safebus://fleet/7?code=abc',
      'host con mayúsculas': 'safebus://BUS/7?code=abc',
      'sin id': 'safebus://bus?code=abc',
      'sin id y con barra': 'safebus://bus/?code=abc',
      'id no numérico': 'safebus://bus/abc?code=abc',
      'id cero': 'safebus://bus/0?code=abc',
      'id negativo': 'safebus://bus/-3?code=abc',
      'id con signo': 'safebus://bus/+3?code=abc',
      'id demasiado grande': 'safebus://bus/99999999999999999999?code=abc',
      'ruta extra': 'safebus://bus/7/extra?code=abc',
      'sin query': 'safebus://bus/7',
      'query vacía': 'safebus://bus/7?',
      'otro parámetro': 'safebus://bus/7?id=abc',
      'parámetro antes': 'safebus://bus/7?x=1&code=abc',
      'parámetro después': 'safebus://bus/7?code=abc&x=1',
      'code vacío': 'safebus://bus/7?code=',
      'code en blanco': 'safebus://bus/7?code=%20%20',
      'code en blanco con +': 'safebus://bus/7?code=+',
      'porcentaje truncado': 'safebus://bus/7?code=ab%2',
      'porcentaje inválido': 'safebus://bus/7?code=ab%zz',
      'UTF-8 inválido': 'safebus://bus/7?code=%FF%FE',
      'fragmento': 'safebus://bus/7?code=abc#x',
      'fragmento vacío': 'safebus://bus/7?code=abc#',
      'espacio sin codificar': 'safebus://bus/7?code=a b',
      'solo el esquema': 'safebus://',
      'esquema sin host': 'safebus:///7?code=abc',
      'con puerto': 'safebus://bus:80/7?code=abc',
      'con usuario': 'safebus://user@bus/7?code=abc',
    }.entries) {
      test('se rechaza un URI mal formado: ${invalid.key}', () {
        expect(() => normalizeBusQrCode(invalid.value),
            throwsA(isA<InvalidBusQrException>()));
      });
    }

    test('el mensaje de error es claro', () {
      expect(
          const InvalidBusQrException().message, contains('QR no es válido'));
    });
  });

  group('pantalla Mi viaje', () {
    Future<List<http.Request>> pump(WidgetTester tester) async {
      final store = MemorySecureStore();
      store.values[sessionStorageKey] = Session(
        accessToken: testJwt,
        role: 'PASSENGER',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 5)),
      ).encode();
      final journeyPosts = <http.Request>[];
      final deps = testDependencies((request) async {
        if (request.url.path == '/api/v1/journeys') {
          journeyPosts.add(request);
          return jsonResponse(201, journeyBody());
        }
        return http.Response('', 404);
      }, store: store);
      await tester.pumpWidget(SafeBusApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ingresar código manualmente'));
      await tester.pumpAndSettle();
      return journeyPosts;
    }

    testWidgets('escribir un URI envía solo el code', (tester) async {
      final posts = await pump(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Código'),
          'safebus://bus/7?code=ABC%2D123');
      await tester.tap(find.widgetWithText(FilledButton, 'Iniciar viaje'));
      await tester.pumpAndSettle();

      expect(jsonDecode(posts.single.body), {'busQrCode': 'ABC-123'});
    });

    testWidgets('un código solo se envía como hoy', (tester) async {
      final posts = await pump(tester);
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Código'), ' QR-1 ');
      await tester.tap(find.widgetWithText(FilledButton, 'Iniciar viaje'));
      await tester.pumpAndSettle();

      expect(jsonDecode(posts.single.body), {'busQrCode': 'QR-1'});
    });

    testWidgets('un URI safebus:// mal formado se rechaza con un mensaje',
        (tester) async {
      final posts = await pump(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Código'),
          'safebus://bus/7?id=ABC');
      await tester.tap(find.widgetWithText(FilledButton, 'Iniciar viaje'));
      await tester.pumpAndSettle();

      expect(find.textContaining('El QR no es válido'), findsOneWidget);
      expect(posts, isEmpty);
    });
  });
}
