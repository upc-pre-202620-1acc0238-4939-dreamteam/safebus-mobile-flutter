import 'package:flutter/material.dart';

import '../shared/safety_ui.dart';

/// Vista en español (etiqueta, color de fondo, color de texto e ícono) para el
/// estado de un registro del historial del bus, fiel a las píldoras del
/// prototipo nativo.
StatusView busStateView(String state) {
  const white = Colors.white;
  switch (state) {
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
        fg: SafetyPalette.noteFg,
        icon: Icons.info_outline_rounded,
      );
    default:
      return (
        label: 'Registrado',
        bg: SafetyPalette.info,
        fg: white,
        icon: Icons.info_outline_rounded,
      );
  }
}

/// Un registro del historial de seguridad del bus (emergencia de conductor o
/// grupo de solicitudes que escaló), tal como lo devuelve
/// `GET /api/v1/vehicles/{busId}/safety-history`.
class SafetyItem {
  const SafetyItem({
    required this.reference,
    required this.source,
    required this.state,
    required this.stateLabel,
    this.recordedAt,
    this.requestCount,
  });

  final String reference;
  final String source;
  final String state;
  final String stateLabel;
  final DateTime? recordedAt;
  final int? requestCount;

  bool get isDriver => source.toUpperCase().contains('DRIVER');

  factory SafetyItem.fromApi(Map<String, dynamic> json) => SafetyItem(
        reference: (json['reference'] ?? '') as String,
        source: (json['source'] ?? '') as String,
        state: (json['state'] ?? '') as String,
        stateLabel: (json['stateLabel'] ?? '') as String,
        recordedAt: json['recordedAt'] == null
            ? null
            : DateTime.parse(json['recordedAt'] as String),
        requestCount: (json['requestCount'] as num?)?.toInt(),
      );
}

class BusSafetyHistory {
  const BusSafetyHistory({required this.items, this.message});

  final List<SafetyItem> items;
  final String? message;

  factory BusSafetyHistory.fromApi(Map<String, dynamic> json) =>
      BusSafetyHistory(
        items: ((json['items'] as List?) ?? const [])
            .map((e) => SafetyItem.fromApi(e as Map<String, dynamic>))
            .toList(),
        message: json['message'] as String?,
      );
}
