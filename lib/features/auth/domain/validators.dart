import 'dart:convert';

/// Mismas reglas que el backend (DNI de 8 dígitos ASCII; contraseña de 8 o
/// más caracteres y hasta 72 bytes UTF-8).
class AuthValidators {
  AuthValidators._();

  static final RegExp _dni = RegExp(r'^[0-9]{8}$');

  static String? dni(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Ingresa tu DNI.';
    if (!_dni.hasMatch(text)) return 'El DNI debe tener exactamente 8 dígitos.';
    return null;
  }

  static String? newPassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Ingresa una contraseña.';
    if (text.runes.length < 8) {
      return 'La contraseña debe tener al menos 8 caracteres.';
    }
    if (utf8.encode(text).length > 72) {
      return 'La contraseña es demasiado larga.';
    }
    return null;
  }

  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Ingresa tu contraseña.';
    return null;
  }
}
