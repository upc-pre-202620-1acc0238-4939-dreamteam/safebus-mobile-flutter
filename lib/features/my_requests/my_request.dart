import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../shared/safety_ui.dart';

/// Decisión de la empresa sobre una solicitud, cuando ya fue evaluada.
class MyRequestDecision {
  const MyRequestDecision({this.result, this.decidedAt, this.response});

  final String? result;
  final DateTime? decidedAt;
  final String? response;

  factory MyRequestDecision.fromApi(Map<String, dynamic> json) =>
      MyRequestDecision(
        result: json['result'] as String?,
        decidedAt: json['decidedAt'] == null
            ? null
            : DateTime.parse(json['decidedAt'] as String),
        response: json['response'] as String?,
      );
}

/// Solicitud de pánico enviada por la cuenta, tal como la devuelve
/// `GET /api/v1/passenger-requests/mine`.
class MyRequest {
  const MyRequest({
    required this.requestId,
    required this.message,
    required this.status,
    this.evidenceReference,
    this.submittedAt,
    this.groupReference,
    this.contributorCount,
    this.decision,
  });

  final String requestId;
  final String message;
  final String status;
  final String? evidenceReference;
  final DateTime? submittedAt;
  final String? groupReference;
  final int? contributorCount;
  final MyRequestDecision? decision;

  bool get hasEvidence =>
      evidenceReference != null && evidenceReference!.isNotEmpty;

  factory MyRequest.fromApi(Map<String, dynamic> json) => MyRequest(
        requestId: json['requestId'] as String,
        message: (json['message'] ?? '') as String,
        status: (json['status'] ?? '') as String,
        evidenceReference: json['evidenceReference'] as String?,
        submittedAt: json['submittedAt'] == null
            ? null
            : DateTime.parse(json['submittedAt'] as String),
        groupReference: json['groupReference'] as String?,
        contributorCount: (json['contributorCount'] as num?)?.toInt(),
        decision: json['decision'] is Map<String, dynamic>
            ? MyRequestDecision.fromApi(json['decision'] as Map<String, dynamic>)
            : null,
      );
}

/// Estados de una solicitud que todavía está en curso (los demás son finales).
const ongoingRequestStatuses = {
  'LATE',
  'COLLECTING',
  'AWAITING_APPROVAL',
  'ACTIVE',
  'IN_PROGRESS',
};

/// Vista en español (etiqueta, color de fondo, color de texto e ícono) para un
/// estado de solicitud/emergencia, fiel a las píldoras del prototipo nativo.
StatusView requestStatusView(String status) {
  const white = Colors.white;
  switch (status) {
    case 'COLLECTING':
      return (
        label: 'Agrupándose',
        bg: SafetyPalette.info,
        fg: white,
        icon: Icons.info_outline_rounded,
      );
    case 'AWAITING_APPROVAL':
      return (
        label: 'En revisión',
        bg: SafetyPalette.warn,
        fg: AppColors.primary,
        icon: Icons.info_outline_rounded,
      );
    case 'LATE':
      return (
        label: 'Tardía',
        bg: SafetyPalette.grey,
        fg: white,
        icon: Icons.schedule_rounded,
      );
    case 'EXPIRED':
      return (
        label: 'Expirada',
        bg: SafetyPalette.grey,
        fg: white,
        icon: Icons.timer_off_outlined,
      );
    case 'NOT_APPROVED':
      return (
        label: 'No aprobada',
        bg: SafetyPalette.grey,
        fg: white,
        icon: Icons.cancel_outlined,
      );
    case 'ACTIVE':
      return (
        label: 'Emergencia activa',
        bg: SafetyPalette.critical,
        fg: white,
        icon: Icons.warning_amber_rounded,
      );
    case 'IN_PROGRESS':
      return (
        label: 'En atención',
        bg: SafetyPalette.high,
        fg: white,
        icon: Icons.pending_outlined,
      );
    case 'CLOSED':
      return (
        label: 'Cerrada',
        bg: SafetyPalette.good,
        fg: white,
        icon: Icons.info_outline_rounded,
      );
    default:
      return (
        label: status,
        bg: SafetyPalette.grey,
        fg: white,
        icon: Icons.info_outline_rounded,
      );
  }
}

/// Texto explicativo del estado, mostrado como aviso azul (equivalente al
/// prototipo). Null cuando el estado se explica solo con la barra de progreso.
String? requestStatusNote(MyRequest r) {
  switch (r.status) {
    case 'COLLECTING':
      return null; // Lo explica la barra de progreso.
    case 'AWAITING_APPROVAL':
      return 'El grupo alcanzó el mínimo de pasajeros. Tu empresa está '
          'revisando las solicitudes.';
    case 'LATE':
      return 'Tu solicitud llegó fuera de la ventana de cinco minutos, así que '
          'no se agrupó con otras.';
    case 'EXPIRED':
      return 'La ventana del grupo venció sin alcanzar el mínimo de pasajeros.';
    case 'NOT_APPROVED':
      return r.decision?.response ??
          'Tu empresa revisó el grupo y no lo aprobó como emergencia.';
    case 'ACTIVE':
      return 'Tu empresa confirmó la emergencia y la está atendiendo.';
    case 'IN_PROGRESS':
      return 'Tu empresa está en contacto para atender la emergencia.';
    case 'CLOSED':
      return r.decision?.response ??
          'Contacto establecido. Incidente registrado y seguimiento cerrado '
              'por tu empresa.';
    default:
      return null;
  }
}
