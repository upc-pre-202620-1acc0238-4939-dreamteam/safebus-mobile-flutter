import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../widgets/error_banner.dart';
import '../shared/safety_ui.dart';
import 'my_request.dart';
import 'my_requests_repository.dart';

/// Umbral de pasajeros distintos de la ventana del grupo (regla del backend).
const _groupThreshold = 3;

/// Detalle de una solicitud de pánico (US09): estado, mensaje, decisión de la
/// empresa y la foto de evidencia. Implementada por Mathias, con el diseño del
/// prototipo nativo.
class MyRequestDetailScreen extends StatefulWidget {
  const MyRequestDetailScreen({
    super.key,
    required this.request,
    required this.repo,
  });

  final MyRequest request;
  final MyRequestsRepository repo;

  @override
  State<MyRequestDetailScreen> createState() => _MyRequestDetailScreenState();
}

class _MyRequestDetailScreenState extends State<MyRequestDetailScreen> {
  Future<ApiBytes>? _photo;

  @override
  void initState() {
    super.initState();
    if (widget.request.hasEvidence) {
      _photo = widget.repo.photo(widget.request.requestId);
    }
  }

  String _fmt(DateTime dt) => DateFormat('dd/MM/yyyy HH:mm').format(dt.toLocal());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = widget.request;
    final view = requestStatusView(r.status);
    final note = requestStatusNote(r);
    final isCollecting = r.status == 'COLLECTING';
    final recordedAt =
        r.submittedAt == null ? null : DateFormat('HH:mm').format(r.submittedAt!.toLocal());

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de la solicitud')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: SafetyStatusPill(view: view),
          ),
          const SizedBox(height: 16),
          Text(
            'Solicitud de seguridad',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (recordedAt != null) 'Registrada $recordedAt',
              if (r.groupReference != null) r.groupReference!,
            ].join(' · '),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (isCollecting) ...[
            const SizedBox(height: 18),
            SafetyProgressBar(
              filled: r.contributorCount ?? 1,
              total: _groupThreshold,
            ),
            const SizedBox(height: 12),
            Text(
              '${r.contributorCount ?? 1} de $_groupThreshold pasajeros han '
              'reportado en esta ventana.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Tres pasajeros distintos deben reportar en menos de cinco minutos '
              'antes de que tu empresa pueda revisar el grupo.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ] else if (note != null) ...[
            const SizedBox(height: 18),
            SafetyNoteBanner(message: note),
          ],
          const SizedBox(height: 18),
          SafetyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mensaje del incidente',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(r.message, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
          if (r.decision != null && (r.decision!.decidedAt != null)) ...[
            const SizedBox(height: 14),
            _DecisionBlock(decision: r.decision!, fmt: _fmt),
          ],
          const SizedBox(height: 18),
          _EvidenceView(hasEvidence: r.hasEvidence, photo: _photo),
          const SizedBox(height: 10),
          Text(
            'Solo tú y tu empresa autorizada pueden ver esta evidencia.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (r.contributorCount != null) ...[
            const SizedBox(height: 18),
            _InfoRow(
              label: 'Personas en el grupo',
              value: '${r.contributorCount}',
            ),
          ],
        ],
      ),
    );
  }
}

class _DecisionBlock extends StatelessWidget {
  const _DecisionBlock({required this.decision, required this.fmt});

  final MyRequestDecision decision;
  final String Function(DateTime) fmt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resultLabel = switch (decision.result) {
      'APPROVED' => 'Aprobada por la empresa',
      'NOT_APPROVED' => 'No aprobada por la empresa',
      _ => 'Respuesta de la empresa',
    };
    return SafetyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Respuesta de la empresa',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          _InfoRow(label: 'Resultado', value: resultLabel),
          if (decision.decidedAt != null) ...[
            const SizedBox(height: 6),
            _InfoRow(label: 'Fecha', value: fmt(decision.decidedAt!)),
          ],
          if (decision.response != null && decision.response!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(decision.response!, style: theme.textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _EvidenceView extends StatelessWidget {
  const _EvidenceView({required this.hasEvidence, required this.photo});

  final bool hasEvidence;
  final Future<ApiBytes>? photo;

  @override
  Widget build(BuildContext context) {
    if (!hasEvidence || photo == null) {
      return const SafetyEvidenceBox(caption: 'Sin foto de evidencia');
    }
    return FutureBuilder<ApiBytes>(
      future: photo,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            height: 200,
            decoration: BoxDecoration(
              color: SafetyPalette.evidenceBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          final message = error is ApiException
              ? error.message
              : 'No se pudo cargar la evidencia.';
          return ErrorBanner(message: message);
        }
        final bytes = snapshot.data!.bytes;
        return SafetyEvidenceBox(
          image: Image.memory(
            bytes,
            width: double.infinity,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
        );
      },
    );
  }
}
