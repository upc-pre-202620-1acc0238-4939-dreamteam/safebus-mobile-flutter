import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safebus_mobile/app/app_dependencies.dart';
import 'package:safebus_mobile/core/location/geo.dart';
import 'package:safebus_mobile/core/location/location_gateway.dart';
import 'package:safebus_mobile/core/media/image_validator.dart';
import 'package:safebus_mobile/core/media/photo_picker.dart';
import 'package:safebus_mobile/core/storage/secure_store.dart';
import 'package:safebus_mobile/features/panic_request/data/panic_outbox.dart';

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

class FakeLocationGateway implements LocationGateway {
  FakeLocationGateway([this.access = LocationAccess.granted]);

  LocationAccess access;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<LocationAccess> check() async => access;

  @override
  Future<LocationAccess> request() async {
    requests++;
    return access;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  final positions = StreamController<GeoSample>.broadcast();

  @override
  Stream<GeoSample> watchPositions() => positions.stream;
}

/// Almacén que puede fallar al leer o borrar, o quedarse colgado al leer.
class FaultySecureStore extends MemorySecureStore {
  bool failRead = false;
  bool failDelete = false;
  bool hangRead = false;
  int deletes = 0;

  @override
  Future<String?> read(String key) {
    if (hangRead) return Completer<String?>().future;
    if (failRead) return Future.error(StateError('read failed'));
    return super.read(key);
  }

  @override
  Future<void> delete(String key) {
    deletes++;
    if (failDelete) return Future.error(StateError('delete failed'));
    return super.delete(key);
  }
}

Map<String, dynamic> journeyBody({
  int journeyId = 41,
  int? busId = 7,
  int? shiftId = 12,
  bool validated = true,
}) =>
    {
      'journeyId': journeyId,
      'status': 'ACTIVE',
      'startedAt': '2026-11-28T14:00:00Z',
      'bus': {
        'plate': 'ABC-123',
        'companyName': 'Transportes Lima',
        'companyValidationStatus': validated ? 'VALIDATED' : 'NOT_VALIDATED',
      },
      'route': {
        'name': 'Ruta 5',
        'origin': 'Centro',
        'destination': 'Norte',
      },
      'driverPublicName': 'Carlos P.',
      if (busId != null) 'busId': busId,
      if (shiftId != null) 'shiftId': shiftId,
    };

http.Response jsonResponse(int status, Object? body) => http.Response(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

/// JWT sin firma válida, solo con el payload que la app lee (`sub`).
String fakeJwt(String sub) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'sub': sub, 'role': 'PASSENGER'})}.sig';
}

final String testJwt = fakeJwt('1');

Map<String, dynamic> signInBody({
  String role = 'PASSENGER',
  String? token,
  String? expiresAt,
}) =>
    {
      'accessToken': token ?? testJwt,
      'tokenType': 'Bearer',
      'role': role,
      'expiresAt': expiresAt ??
          DateTime.now().toUtc().add(const Duration(hours: 12)).toIso8601String(),
    };

AppDependencies testDependencies(
  Future<http.Response> Function(http.Request request) handler, {
  MemorySecureStore? store,
  PhotoPicker? photoPicker,
  LocationGateway? location,
  PanicOutbox? outbox,
  bool autoExitEnabled = false,
}) {
  return AppDependencies.create(
    baseUrl: 'https://api.test',
    httpClient: MockClient(handler),
    store: store ?? MemorySecureStore(),
    photoPicker: photoPicker ?? FakePhotoPicker(),
    location: location ?? FakeLocationGateway(),
    outbox: outbox ?? MemoryPanicOutbox(),
    outboxRetryInterval: null,
    autoExitEnabled: autoExitEnabled,
  );
}
