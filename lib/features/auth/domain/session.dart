import 'dart:convert';

class Session {
  const Session({
    required this.accessToken,
    required this.role,
    required this.expiresAt,
  });

  factory Session.fromJson(Map<String, dynamic> json) {
    final token = json['accessToken'];
    final role = json['role'];
    final expiresAt = json['expiresAt'];
    if (token is! String || token.isEmpty || role is! String) {
      throw const FormatException('session');
    }
    final session = Session(
      accessToken: token,
      role: role,
      expiresAt: expiresAt is String ? DateTime.parse(expiresAt) : null,
    );
    if (session.userId == null) throw const FormatException('session');
    return session;
  }

  factory Session.decode(String raw) =>
      Session.fromJson(jsonDecode(raw) as Map<String, dynamic>);

  final String accessToken;
  final String role;
  final DateTime? expiresAt;

  /// Identificador estable de la cuenta: el claim `sub` del JWT (id numérico
  /// de usuario). No es secreto; la firma la valida el backend, no el cliente.
  String? get userId {
    final parts = accessToken.split('.');
    if (parts.length != 3) return null;
    try {
      final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final sub = payload is Map<String, dynamic> ? payload['sub'] : null;
      return sub is String && sub.isNotEmpty ? sub : null;
    } on FormatException {
      return null;
    }
  }

  bool isExpiredAt(DateTime now) =>
      expiresAt != null && !now.isBefore(expiresAt!);

  String encode() => jsonEncode({
        'accessToken': accessToken,
        'role': role,
        'expiresAt': expiresAt?.toUtc().toIso8601String(),
      });
}
