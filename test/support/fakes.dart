import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safebus_mobile/app/app_dependencies.dart';
import 'package:safebus_mobile/core/media/image_validator.dart';
import 'package:safebus_mobile/core/media/photo_picker.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';

final Uint8List jpegBytes =
    Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46]);

class FakePhotoPicker implements PhotoPicker {
  FakePhotoPicker([this.photo]);

  PickedPhoto? photo;
  Object? error;

  @override
  Future<PickedPhoto?> pick(PhotoSource source,
      {bool frontCamera = false}) async {
    if (error != null) throw error!;
    return photo;
  }
}

http.Response jsonResponse(int status, Object? body) => http.Response(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

Map<String, dynamic> signInBody({
  String role = 'PASSENGER',
  String token = 'jwt-token',
  String? expiresAt,
}) =>
    {
      'accessToken': token,
      'tokenType': 'Bearer',
      'role': role,
      'expiresAt': expiresAt ??
          DateTime.now().toUtc().add(const Duration(hours: 12)).toIso8601String(),
    };

AppDependencies testDependencies(
  Future<http.Response> Function(http.Request request) handler, {
  MemorySecureStore? store,
  PhotoPicker? photoPicker,
}) {
  return AppDependencies.create(
    baseUrl: 'https://api.test',
    httpClient: MockClient(handler),
    store: store ?? MemorySecureStore(),
    photoPicker: photoPicker ?? FakePhotoPicker(),
  );
}
