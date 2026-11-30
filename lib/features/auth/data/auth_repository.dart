import '../../../core/config/app_config.dart';
import '../../../core/media/image_validator.dart';
import '../../../core/network/api_client.dart';
import '../domain/session.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => 'AuthException';
}

class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  static const String passengerRole = 'PASSENGER';

  Future<void> register({
    required String dni,
    required String password,
    required PickedPhoto facePhoto,
  }) async {
    await _api.postMultipart(
      '/api/v1/passengers',
      auth: false,
      fields: {
        'dni': dni,
        'password': password,
        'termsAccepted': 'true',
        'termsVersion': AppConfig.termsVersion,
      },
      files: [
        ApiFile(
          field: 'facePhoto',
          bytes: facePhoto.bytes,
          filename: facePhoto.filename,
          contentType: facePhoto.contentType,
        ),
      ],
    );
  }

  /// Inicia sesión y rechaza cuentas que no sean de pasajero sin guardarlas.
  Future<Session> signIn({
    required String loginId,
    required String password,
  }) async {
    final response = await _api.postJson(
      '/api/v1/auth/sign-in',
      auth: false,
      body: {'loginId': loginId, 'password': password},
    );
    final Session session;
    try {
      session = Session.fromJson(response.map);
    } on FormatException {
      throw const AuthException('Recibimos una respuesta inesperada del '
          'servidor.');
    }
    if (session.role != passengerRole) {
      throw const AuthException(
          'Esta aplicación es solo para pasajeros. Usa la aplicación '
          'correspondiente a tu rol.');
    }
    return session;
  }

  Future<void> signOut() async {
    await _api.postJson('/api/v1/auth/sign-out');
  }
}
