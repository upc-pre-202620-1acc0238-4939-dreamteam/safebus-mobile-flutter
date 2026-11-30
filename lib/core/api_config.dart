/// Configuración de conexión con el backend SafeBus.
class ApiConfig {
  ApiConfig._();

  /// URL base del backend.
  /// - Emulador Android: `http://10.0.2.2:8080` (10.0.2.2 = localhost de tu PC).
  /// - Dispositivo físico: usa la IP de tu PC en la red, ej. `http://192.168.1.X:8080`.
  /// - Web/escritorio: `http://localhost:8080`.
  static const String baseUrl = 'http://10.0.2.2:8080';

  static const String apiPrefix = '/api/v1';

  /// Versión de términos vigente que exige el backend al registrar.
  static const String termsVersion = '2026-10';

  /// QR del bus de demostración sembrado por el backend en perfil dev.
  static const String demoBusQr = 'DEV-BUS-QR-001';
}
