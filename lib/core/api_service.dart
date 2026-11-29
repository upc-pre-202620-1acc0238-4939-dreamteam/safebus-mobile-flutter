import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'api_config.dart';

/// Genera un UUID v4 en texto (clave de idempotencia para las solicitudes).
String _uuidV4() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int x) => x.toRadixString(16).padLeft(2, '0');
  final s = b.map(h).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}'
      '-${s.substring(16, 20)}-${s.substring(20)}';
}

/// Error de API con un código legible (el que devuelve el backend) y un mensaje.
class ApiException implements Exception {
  ApiException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Cliente único para hablar con el backend SafeBus. Guarda el token JWT en
/// memoria tras iniciar sesión y lo adjunta en las peticiones protegidas.
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  String? _token;

  bool get isAuthenticated => _token != null;

  Uri _uri(String path) => Uri.parse('${ApiConfig.baseUrl}${ApiConfig.apiPrefix}$path');

  Map<String, String> _authHeaders({bool json = false}) {
    final h = <String, String>{};
    if (_token != null) h['Authorization'] = 'Bearer $_token';
    if (json) h['Content-Type'] = 'application/json';
    return h;
  }

  Never _throwFrom(http.Response res) {
    String code = 'HTTP_${res.statusCode}';
    String message = 'Error del servidor (${res.statusCode})';
    try {
      final body = jsonDecode(res.body);
      if (body is Map) {
        code = (body['code'] ?? body['error'] ?? code).toString();
        message = (body['message'] ?? body['detail'] ?? body['title'] ?? message).toString();
      }
    } catch (_) {
      if (res.body.isNotEmpty) message = res.body;
    }
    throw ApiException(code, message);
  }

  // ---------------- Autenticación ----------------

  Future<void> signIn(String loginId, String password) async {
    final res = await http.post(
      _uri('/auth/sign-in'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'loginId': loginId, 'password': password}),
    );
    if (res.statusCode != 200) _throwFrom(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    _token = body['accessToken'] as String?;
    if (_token == null) {
      throw ApiException('NO_TOKEN', 'El servidor no devolvió un token.');
    }
  }

  void signOut() => _token = null;

  // ---------------- Registro de pasajero ----------------

  Future<void> registerPassenger({
    required String dni,
    required String password,
    required List<int> facePhoto,
  }) async {
    final request = http.MultipartRequest('POST', _uri('/passengers'))
      ..fields['dni'] = dni
      ..fields['password'] = password
      ..fields['termsAccepted'] = 'true'
      ..fields['termsVersion'] = ApiConfig.termsVersion
      ..files.add(http.MultipartFile.fromBytes('facePhoto', facePhoto,
          filename: 'face.jpg'));
    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 201) _throwFrom(res);
  }

  // ---------------- Viaje ----------------

  Future<JourneyDto> startJourney(String busQrCode) async {
    final res = await http.post(
      _uri('/journeys'),
      headers: _authHeaders(json: true),
      body: jsonEncode({'busQrCode': busQrCode}),
    );
    if (res.statusCode != 200 && res.statusCode != 201) _throwFrom(res);
    return JourneyDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  // ---------------- Solicitud de pánico ----------------

  Future<PanicResultDto> sendPanicRequest({
    required int journeyId,
    required String message,
    required List<int> photo,
  }) async {
    final request = http.MultipartRequest('POST', _uri('/passenger-requests'))
      ..headers.addAll(_authHeaders())
      ..fields['id'] = _uuidV4()
      ..fields['activatedAt'] = DateTime.now().toUtc().toIso8601String()
      ..fields['journeyId'] = journeyId.toString()
      ..fields['message'] = message
      ..files.add(http.MultipartFile.fromBytes('photo', photo,
          filename: 'evidence.jpg'));
    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200 && res.statusCode != 201) _throwFrom(res);
    return PanicResultDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  // ---------------- Mis solicitudes ----------------

  Future<List<MyRequestDto>> myRequests() async {
    final res = await http.get(_uri('/passenger-requests/mine'), headers: _authHeaders());
    if (res.statusCode != 200) _throwFrom(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (body['items'] as List?) ?? const [];
    return items
        .map((e) => MyRequestDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

// ---------------- DTOs de respuesta ----------------

class JourneyDto {
  JourneyDto({
    required this.journeyId,
    required this.status,
    required this.busPlate,
    required this.companyName,
    required this.routeName,
    required this.origin,
    required this.destination,
    required this.driverName,
  });

  final int journeyId;
  final String status;
  final String busPlate;
  final String companyName;
  final String routeName;
  final String origin;
  final String destination;
  final String driverName;

  factory JourneyDto.fromJson(Map<String, dynamic> j) {
    final bus = (j['bus'] as Map?) ?? const {};
    final route = (j['route'] as Map?) ?? const {};
    return JourneyDto(
      journeyId: (j['journeyId'] as num).toInt(),
      status: (j['status'] ?? '').toString(),
      busPlate: (bus['plate'] ?? '').toString(),
      companyName: (bus['companyName'] ?? '').toString(),
      routeName: (route['name'] ?? '').toString(),
      origin: (route['origin'] ?? '').toString(),
      destination: (route['destination'] ?? '').toString(),
      driverName: (j['driverPublicName'] ?? '').toString(),
    );
  }
}

class PanicResultDto {
  PanicResultDto({required this.requestId, required this.status, this.groupStatus, this.contributorCount});

  final String requestId;
  final String status;
  final String? groupStatus;
  final int? contributorCount;

  factory PanicResultDto.fromJson(Map<String, dynamic> j) => PanicResultDto(
        requestId: (j['requestId'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
        groupStatus: j['groupStatus']?.toString(),
        contributorCount: (j['contributorCount'] as num?)?.toInt(),
      );
}

class MyRequestDto {
  MyRequestDto({
    required this.requestId,
    required this.message,
    required this.status,
    this.submittedAt,
    this.contributorCount,
  });

  final String requestId;
  final String message;
  final String status;
  final String? submittedAt;
  final int? contributorCount;

  factory MyRequestDto.fromJson(Map<String, dynamic> j) => MyRequestDto(
        requestId: (j['requestId'] ?? '').toString(),
        message: (j['message'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
        submittedAt: j['submittedAt']?.toString(),
        contributorCount: (j['contributorCount'] as num?)?.toInt(),
      );
}
