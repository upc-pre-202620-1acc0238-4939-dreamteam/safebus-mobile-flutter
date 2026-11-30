import 'dart:convert';

enum JourneyEndReason {
  manual('MANUAL'),
  signOut('SIGN_OUT'),
  automaticSeparation('AUTOMATIC_SEPARATION');

  const JourneyEndReason(this.wire);
  final String wire;

  static JourneyEndReason fromWire(String value) => values.firstWhere(
        (r) => r.wire == value,
        orElse: () => JourneyEndReason.manual,
      );
}

/// Viaje activo del pasajero, tal como lo devuelve `POST /api/v1/journeys`.
/// [busId] y [shiftId] pueden ser nulos si el backend aún no los incluye.
class ActiveJourney {
  const ActiveJourney({
    required this.journeyId,
    required this.startedAt,
    required this.plate,
    required this.companyName,
    required this.companyValidated,
    required this.routeName,
    required this.origin,
    required this.destination,
    required this.driverPublicName,
    this.busId,
    this.shiftId,
  });

  final int journeyId;
  final DateTime startedAt;
  final String plate;
  final String companyName;
  final bool companyValidated;
  final String routeName;
  final String origin;
  final String destination;
  final String driverPublicName;
  final int? busId;
  final int? shiftId;

  /// Interpreta la respuesta del backend; lanza [FormatException] si falta
  /// algún dato obligatorio.
  factory ActiveJourney.fromApi(Map<String, dynamic> json) {
    final bus = _map(json['bus']);
    final route = _map(json['route']);
    return ActiveJourney(
      journeyId: _int(json['journeyId']),
      startedAt: DateTime.parse(json['startedAt'] as String),
      plate: bus['plate'] as String,
      companyName: bus['companyName'] as String,
      companyValidated: bus['companyValidationStatus'] == 'VALIDATED',
      routeName: route['name'] as String,
      origin: route['origin'] as String,
      destination: route['destination'] as String,
      driverPublicName: json['driverPublicName'] as String,
      busId: _optInt(json['busId']),
      shiftId: _optInt(json['shiftId']),
    );
  }

  factory ActiveJourney.decode(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return ActiveJourney(
      journeyId: _int(json['journeyId']),
      startedAt: DateTime.parse(json['startedAt'] as String),
      plate: json['plate'] as String,
      companyName: json['companyName'] as String,
      companyValidated: json['companyValidated'] as bool,
      routeName: json['routeName'] as String,
      origin: json['origin'] as String,
      destination: json['destination'] as String,
      driverPublicName: json['driverPublicName'] as String,
      busId: _optInt(json['busId']),
      shiftId: _optInt(json['shiftId']),
    );
  }

  String encode() => jsonEncode({
        'journeyId': journeyId,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'plate': plate,
        'companyName': companyName,
        'companyValidated': companyValidated,
        'routeName': routeName,
        'origin': origin,
        'destination': destination,
        'driverPublicName': driverPublicName,
        'busId': busId,
        'shiftId': shiftId,
      });

  static Map<String, dynamic> _map(Object? value) {
    if (value is Map<String, dynamic>) return value;
    throw const FormatException('objeto esperado');
  }

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    throw const FormatException('entero esperado');
  }

  static int? _optInt(Object? value) => value == null ? null : _int(value);
}

/// Datos de una separación confirmada; solo válidos con
/// [JourneyEndReason.automaticSeparation].
class SeparationSummary {
  const SeparationSummary({
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final int distanceMeters;
  final int durationSeconds;
}

/// Fin de viaje que no pudo enviarse (sin conexión) y se reintenta después.
class PendingJourneyEnd {
  const PendingJourneyEnd({
    required this.journeyId,
    required this.reason,
    required this.endedAt,
    this.summary,
  });

  final int journeyId;
  final JourneyEndReason reason;
  final DateTime endedAt;
  final SeparationSummary? summary;

  factory PendingJourneyEnd.fromJson(Map<String, dynamic> json) =>
      PendingJourneyEnd(
        journeyId: (json['journeyId'] as num).toInt(),
        reason: JourneyEndReason.fromWire(json['reason'] as String),
        endedAt: DateTime.parse(json['endedAt'] as String),
        summary: json['separationDistanceMeters'] == null
            ? null
            : SeparationSummary(
                distanceMeters:
                    (json['separationDistanceMeters'] as num).toInt(),
                durationSeconds:
                    (json['separationDurationSeconds'] as num).toInt(),
              ),
      );

  /// Lista de fines pendientes de una misma cuenta, más antiguos primero.
  static List<PendingJourneyEnd> decodeList(String raw) =>
      (jsonDecode(raw) as List<dynamic>)
          .map((e) => PendingJourneyEnd.fromJson(e as Map<String, dynamic>))
          .toList();

  static String encodeList(List<PendingJourneyEnd> ends) =>
      jsonEncode(ends.map((e) => e.toJson()).toList());

  Map<String, dynamic> toJson() => {
        'journeyId': journeyId,
        'reason': reason.wire,
        'endedAt': endedAt.toUtc().toIso8601String(),
        if (summary != null) ...{
          'separationDistanceMeters': summary!.distanceMeters,
          'separationDurationSeconds': summary!.durationSeconds,
        },
      };
}

/// El texto empieza con `safebus://` pero no es un QR de unidad válido.
class InvalidBusQrException implements Exception {
  const InvalidBusQrException();

  String get message => 'El QR no es válido. Escanea el QR de la unidad o '
      'ingresa su código.';

  @override
  String toString() => 'InvalidBusQrException';
}

final _illegalUriChars = RegExp('[\\s\\x00-\\x1F\\x7F"<>\\\\^`{|}]');
final _badPercent = RegExp(r'%(?![0-9A-Fa-f]{2})');
final _busIdPath = RegExp(r'^/\d+$');

/// Normaliza el código leído o escrito; devuelve `null` si está vacío.
///
/// Sigue `BusQr.parse` de la app de Supervisor: un texto sin el esquema
/// `safebus://` es el código tal cual (recortado); `safebus://bus/{id}?code=…`
/// devuelve solo el `code` decodificado (UTF-8, `+` como espacio). Cualquier
/// otro `safebus://` lanza [InvalidBusQrException]: host distinto de `bus`,
/// id no numérico o no positivo, fragmento, parámetros extra, `code` ausente,
/// vacío o con codificación inválida.
String? normalizeBusQrCode(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty) return null;
  if (!value.startsWith('safebus://')) return value;
  if (_illegalUriChars.hasMatch(value) || _badPercent.hasMatch(value)) {
    throw const InvalidBusQrException();
  }
  final Uri uri;
  try {
    uri = Uri.parse(value);
  } on FormatException {
    throw const InvalidBusQrException();
  }
  final busId = _busIdPath.hasMatch(uri.path)
      ? int.tryParse(uri.path.substring(1))
      : null;
  if (!value.startsWith('safebus://bus') ||
      uri.authority != 'bus' ||
      uri.hasFragment ||
      !uri.query.startsWith('code=') ||
      uri.query.contains('&') ||
      busId == null ||
      busId <= 0) {
    throw const InvalidBusQrException();
  }
  final String code;
  try {
    code = Uri.decodeQueryComponent(uri.query.substring('code='.length));
  } on Object {
    throw const InvalidBusQrException();
  }
  if (code.trim().isEmpty) throw const InvalidBusQrException();
  return code;
}
