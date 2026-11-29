import '../../../core/media/image_validator.dart';

const int maxPanicMessageChars = 500;

/// Contribuyentes necesarios para que el grupo pase a revisión.
const int requiredContributors = 3;

/// Valida el mensaje igual que el backend: sin espacios en los extremos y
/// hasta 500 puntos de código.
String? validatePanicMessage(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return 'Describe brevemente el incidente.';
  if (value.runes.length > maxPanicMessageChars) {
    return 'El mensaje no puede superar los $maxPanicMessageChars caracteres.';
  }
  return null;
}

/// Solicitud lista para enviarse. [id] y [activatedAt] se conservan en cada
/// reintento para que el backend la trate como la misma solicitud.
class PanicDraft {
  const PanicDraft({
    required this.id,
    required this.journeyId,
    required this.message,
    required this.photo,
    required this.activatedAt,
  });

  final String id;
  final int journeyId;
  final String message;
  final PickedPhoto photo;
  final DateTime activatedAt;
}

/// Respuesta de `POST /api/v1/passenger-requests`. [groupStatus] y
/// [contributorCount] son nulos cuando la solicitud llegó tarde (`LATE`).
class PanicRequestResult {
  const PanicRequestResult({
    required this.requestId,
    required this.status,
    required this.receivedAt,
    this.groupStatus,
    this.contributorCount,
  });

  final String requestId;
  final String status;
  final DateTime receivedAt;
  final String? groupStatus;
  final int? contributorCount;

  factory PanicRequestResult.fromApi(Map<String, dynamic> json) {
    final count = json['contributorCount'];
    return PanicRequestResult(
      requestId: json['requestId'] as String,
      status: json['status'] as String,
      receivedAt: DateTime.parse(json['receivedAt'] as String),
      groupStatus: json['groupStatus'] as String?,
      contributorCount: count == null ? null : (count as num).toInt(),
    );
  }

  bool get isLate => status == 'LATE';

  String get statusLabel => switch (status) {
        'COUNTED' => 'Solicitud registrada',
        'ATTACHED' => 'Solicitud sumada a un reporte en curso',
        'LATE' => 'Solicitud recibida fuera de tiempo',
        _ => 'Solicitud recibida',
      };

  String get statusExplanation => switch (status) {
        'COUNTED' => 'Tu solicitud inició o reforzó un reporte de seguridad '
            'para esta unidad.',
        'ATTACHED' => 'Ya había un reporte activo para esta unidad y tu '
            'solicitud se sumó a él.',
        'LATE' => 'Pasaron más de 5 minutos desde que la activaste o tu '
            'viaje ya había terminado, así que quedó guardada sin unirse a '
            'ningún reporte.',
        _ => 'Tu solicitud fue recibida.',
      };

  String? get groupLabel => switch (groupStatus) {
        null => null,
        'COLLECTING' => 'Reuniendo solicitudes de otros pasajeros',
        'AWAITING_APPROVAL' => 'En revisión por la empresa',
        'APPROVED' => 'Aprobado: la empresa atenderá el reporte',
        'NOT_APPROVED' => 'No aprobado por la empresa',
        'EXPIRED' => 'Expiró sin reunir suficientes solicitudes',
        'CLOSED' => 'Reporte cerrado',
        final other => other,
      };

  String? get contributorLabel {
    final count = contributorCount;
    if (count == null) return null;
    return '$count de $requiredContributors pasajeros';
  }
}
