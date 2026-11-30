class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'SAFEBUS_API_URL',
    defaultValue: 'https://safebus-api-production-cb4d.up.railway.app',
  );

  /// Debe coincidir con `safebus.terms.current-version` del backend.
  static const String termsVersion = String.fromEnvironment(
    'SAFEBUS_TERMS_VERSION',
    defaultValue: '2026-10',
  );
}
