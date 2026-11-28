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
    return Session(
      accessToken: token,
      role: role,
      expiresAt: expiresAt is String ? DateTime.parse(expiresAt) : null,
    );
  }

  factory Session.decode(String raw) =>
      Session.fromJson(jsonDecode(raw) as Map<String, dynamic>);

  final String accessToken;
  final String role;
  final DateTime? expiresAt;

  bool isExpiredAt(DateTime now) =>
      expiresAt != null && !now.isBefore(expiresAt!);

  String encode() => jsonEncode({
        'accessToken': accessToken,
        'role': role,
        'expiresAt': expiresAt?.toUtc().toIso8601String(),
      });
}
