import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safebus_mobile/core/network/api_client.dart';
import 'package:safebus_mobile/core/network/api_error_messages.dart';
import 'package:safebus_mobile/core/network/api_exception.dart';

import '../../support/fakes.dart';

ApiClient clientFor(
  Future<http.Response> Function(http.Request) handler, {
  String? token = 'abc123',
  FutureOr<void> Function(String? usedToken)? onUnauthorized,
  Duration timeout = const Duration(seconds: 5),
}) =>
    ApiClient(
      baseUrl: 'https://api.test/',
      httpClient: MockClient(handler),
      tokenProvider: () async => token,
      onUnauthorized: onUnauthorized,
      timeout: timeout,
      uploadTimeout: timeout,
    );

void main() {
  group('ApiClient', () {
    test('envía Bearer y arma la URL sin doble barra', () async {
      late http.Request seen;
      final api = clientFor((request) async {
        seen = request;
        return jsonResponse(200, {'ok': true});
      });
      final response = await api.getJson('/api/v1/health');
      expect(seen.url.toString(), 'https://api.test/api/v1/health');
      expect(seen.headers['Authorization'], 'Bearer abc123');
      expect(response.map['ok'], true);
    });

    test('no envía Bearer cuando auth es false', () async {
      late http.Request seen;
      final api = clientFor((request) async {
        seen = request;
        return jsonResponse(200, {});
      });
      await api.postJson('/api/v1/auth/sign-in', auth: false, body: {'a': 1});
      expect(seen.headers.containsKey('Authorization'), isFalse);
      expect(seen.headers['Content-Type'], contains('application/json'));
      expect(jsonDecode(seen.body), {'a': 1});
    });

    test('traduce el código del backend a un mensaje en español', () async {
      final api = clientFor((_) async => jsonResponse(
          409, {'code': 'ACTIVE_JOURNEY_EXISTS', 'detail': 'english'}));
      await expectLater(
        api.postJson('/api/v1/journeys', body: {}),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'ACTIVE_JOURNEY_EXISTS')
            .having((e) => e.statusCode, 'status', 409)
            .having((e) => e.message, 'message', contains('viaje activo'))),
      );
    });

    test('usa el estado HTTP cuando no hay código', () async {
      final api = clientFor((_) async => http.Response('', 403));
      await expectLater(
        api.getJson('/x'),
        throwsA(isA<ApiException>().having(
            (e) => e.message, 'message', contains('No tienes permiso'))),
      );
    });

    test('401 con token invoca onUnauthorized; sin auth no', () async {
      var calls = 0;
      final api = clientFor(
        (_) async => jsonResponse(401, {'code': 'INVALID_CREDENTIALS'}),
        onUnauthorized: (_) => calls++,
      );
      await expectLater(api.getJson('/x'), throwsA(isA<ApiException>()));
      expect(calls, 1);
      await expectLater(
        api.postJson('/api/v1/auth/sign-in', auth: false),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', contains('DNI o contraseña'))),
      );
      expect(calls, 1);
    });

    test('errores de red y timeout son de conectividad', () async {
      final offline = clientFor((_) async => throw const SocketException('x'));
      await expectLater(
        offline.getJson('/x'),
        throwsA(isA<ApiException>()
            .having((e) => e.isConnectivity, 'isConnectivity', true)
            .having((e) => e.kind, 'kind', ApiFailureKind.network)),
      );
      final slow = clientFor(
        (_) => Completer<http.Response>().future,
        timeout: const Duration(milliseconds: 20),
      );
      await expectLater(
        slow.getJson('/x'),
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiFailureKind.timeout)),
      );
    });

    test('cuerpo no JSON es una respuesta inesperada', () async {
      final api = clientFor((_) async => http.Response('<html>', 200));
      await expectLater(
        api.getJson('/x'),
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiFailureKind.malformed)),
      );
    });

    test('multipart envía campos y archivo con su content-type', () async {
      late http.Request seen;
      final api = clientFor((request) async {
        seen = request;
        return jsonResponse(201, {'id': 7});
      });
      final response = await api.postMultipart(
        '/api/v1/passengers',
        auth: false,
        fields: {'dni': '12345678', 'termsAccepted': 'true'},
        files: [
          ApiFile(
            field: 'facePhoto',
            bytes: jpegBytes,
            filename: 'face.jpg',
            contentType: 'image/jpeg',
          ),
        ],
      );
      expect(response.statusCode, 201);
      expect(seen.headers['content-type'], startsWith('multipart/form-data'));
      final body = latin1.decode(seen.bodyBytes);
      expect(body, contains('name="dni"'));
      expect(body, contains('12345678'));
      expect(body, contains('name="facePhoto"; filename="face.jpg"'));
      expect(body.toLowerCase(), contains('content-type: image/jpeg'));
      expect(seen.headers.containsKey('Authorization'), isFalse);
    });

    test('getBytes devuelve bytes y content-type', () async {
      final api = clientFor((_) async => http.Response.bytes(
          jpegBytes, 200,
          headers: {'content-type': 'image/jpeg'}));
      final result = await api.getBytes('/photo');
      expect(result.bytes, jpegBytes);
      expect(result.contentType, 'image/jpeg');
    });
  });

  group('messageForError', () {
    test('el código tiene prioridad sobre el estado', () {
      expect(messageForError(statusCode: 422, code: 'MESSAGE_TOO_LONG'),
          contains('500 caracteres'));
    });

    test('cae al mensaje por estado y por defecto', () {
      expect(messageForError(statusCode: 500), contains('servidor'));
      expect(messageForError(statusCode: 422, code: 'DESCONOCIDO'),
          'Revisa los datos ingresados.');
      expect(messageForError(statusCode: 418), contains('418'));
    });
  });
}
