import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'api_exception.dart';

typedef TokenProvider = Future<String?> Function();

class ApiResponse {
  const ApiResponse(this.statusCode, this.json);

  final int statusCode;

  /// Cuerpo JSON decodificado (`Map`, `List`) o `null` si no había cuerpo.
  final Object? json;

  Map<String, dynamic> get map {
    final body = json;
    if (body is Map<String, dynamic>) return body;
    throw ApiException.malformed();
  }
}

class ApiBytes {
  const ApiBytes(this.bytes, this.contentType);

  final Uint8List bytes;
  final String? contentType;
}

class ApiFile {
  const ApiFile({
    required this.field,
    required this.bytes,
    required this.filename,
    required this.contentType,
  });

  final String field;
  final List<int> bytes;
  final String filename;
  final String contentType;
}

/// Único cliente HTTP de la app: Bearer, timeouts, JSON, multipart y bytes.
/// Nunca registra tokens, DNI ni contraseñas.
class ApiClient {
  ApiClient({
    required this.baseUrl,
    http.Client? httpClient,
    this.tokenProvider,
    this.onUnauthorized,
    this.timeout = const Duration(seconds: 20),
    this.uploadTimeout = const Duration(seconds: 60),
  }) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _http;
  final Duration timeout;
  final Duration uploadTimeout;

  /// Devuelve el token vigente; se consulta en cada petición autenticada.
  final TokenProvider? tokenProvider;

  /// Se invoca cuando una petición con token recibe 401 (sesión expirada),
  /// con el token que esa petición usó.
  final FutureOr<void> Function(String? usedToken)? onUnauthorized;

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final normalized = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$base$normalized');
    return query == null || query.isEmpty
        ? uri
        : uri.replace(queryParameters: query);
  }

  Future<Map<String, String>> _headers({
    required bool auth,
    bool json = false,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (json) headers['Content-Type'] = 'application/json; charset=utf-8';
    if (auth) {
      final token = await tokenProvider?.call();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Future<ApiResponse> getJson(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) async {
    final headers = await _headers(auth: auth);
    final response = await _run(
      auth: auth,
      headers: headers,
      limit: timeout,
      request: () => _http.get(_uri(path, query), headers: headers),
    );
    return _toJsonResponse(response);
  }

  Future<ApiResponse> postJson(
    String path, {
    Object? body,
    bool auth = true,
  }) async {
    final headers = await _headers(auth: auth, json: true);
    final encoded = body == null ? null : jsonEncode(body);
    final response = await _run(
      auth: auth,
      headers: headers,
      limit: timeout,
      request: () => _http.post(_uri(path), headers: headers, body: encoded),
    );
    return _toJsonResponse(response);
  }

  Future<ApiResponse> postMultipart(
    String path, {
    Map<String, String> fields = const {},
    List<ApiFile> files = const [],
    bool auth = true,
  }) async {
    final headers = await _headers(auth: auth);
    final response = await _run(
      auth: auth,
      headers: headers,
      limit: uploadTimeout,
      request: () async {
        final request = http.MultipartRequest('POST', _uri(path))
          ..headers.addAll(headers)
          ..fields.addAll(fields);
        for (final file in files) {
          request.files.add(http.MultipartFile.fromBytes(
            file.field,
            file.bytes,
            filename: file.filename,
            contentType: MediaType.parse(file.contentType),
          ));
        }
        return http.Response.fromStream(await _http.send(request));
      },
    );
    return _toJsonResponse(response);
  }

  /// Descarga binaria autenticada (p. ej. fotos de solicitudes).
  Future<ApiBytes> getBytes(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) async {
    final headers = await _headers(auth: auth);
    final response = await _run(
      auth: auth,
      headers: headers,
      limit: uploadTimeout,
      request: () => _http.get(_uri(path, query), headers: headers),
    );
    _throwIfError(response);
    return ApiBytes(response.bodyBytes, response.headers['content-type']);
  }

  Future<http.Response> _run({
    required bool auth,
    required Duration limit,
    required Map<String, String> headers,
    required Future<http.Response> Function() request,
  }) async {
    final http.Response response;
    try {
      response = await request().timeout(limit);
    } on TimeoutException {
      throw ApiException.timeout();
    } on SocketException {
      throw ApiException.network();
    } on HandshakeException {
      throw ApiException.network();
    } on http.ClientException {
      throw ApiException.network();
    }
    if (response.statusCode == 401 && auth) {
      final authorization = headers['Authorization'];
      await onUnauthorized?.call(authorization?.substring('Bearer '.length));
    }
    return response;
  }

  void _throwIfError(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    throw ApiException.http(response.statusCode, code: _extractCode(response));
  }

  String? _extractCode(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic> && decoded['code'] is String) {
        return decoded['code'] as String;
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  ApiResponse _toJsonResponse(http.Response response) {
    _throwIfError(response);
    if (response.bodyBytes.isEmpty) {
      return ApiResponse(response.statusCode, null);
    }
    try {
      return ApiResponse(
        response.statusCode,
        jsonDecode(utf8.decode(response.bodyBytes)),
      );
    } on FormatException {
      throw ApiException.malformed();
    }
  }

  void close() => _http.close();
}
