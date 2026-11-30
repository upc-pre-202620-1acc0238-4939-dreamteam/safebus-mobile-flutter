import 'api_error_messages.dart';

enum ApiFailureKind { network, timeout, http, malformed }

/// Error de la API ya traducido a un mensaje en español para el usuario.
class ApiException implements Exception {
  ApiException({
    required this.kind,
    required this.message,
    this.statusCode,
    this.code,
  });

  factory ApiException.http(int statusCode, {String? code}) {
    return ApiException(
      kind: ApiFailureKind.http,
      statusCode: statusCode,
      code: code,
      message: messageForError(statusCode: statusCode, code: code),
    );
  }

  factory ApiException.network() => ApiException(
        kind: ApiFailureKind.network,
        message: 'No hay conexión con el servidor. Revisa tu internet e '
            'inténtalo de nuevo.',
      );

  factory ApiException.timeout() => ApiException(
        kind: ApiFailureKind.timeout,
        message: 'El servidor tardó demasiado en responder. Inténtalo de '
            'nuevo.',
      );

  factory ApiException.malformed() => ApiException(
        kind: ApiFailureKind.malformed,
        message: 'Recibimos una respuesta inesperada del servidor.',
      );

  final ApiFailureKind kind;
  final String message;
  final int? statusCode;
  final String? code;

  /// Sin respuesta del servidor (sin red o timeout): la operación puede
  /// reintentarse sin saber si el servidor la procesó.
  bool get isConnectivity =>
      kind == ApiFailureKind.network || kind == ApiFailureKind.timeout;

  bool get isUnauthorized => statusCode == 401;

  bool get isServerError => (statusCode ?? 0) >= 500;

  @override
  String toString() => 'ApiException($statusCode, $code)';
}
