import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/app_dependencies.dart';
import '../../core/network/api_exception.dart';
import '../../widgets/error_banner.dart';
import '../shared/safety_ui.dart';
import 'my_request.dart';
import 'my_request_detail_screen.dart';
import 'my_requests_repository.dart';

/// Umbral de pasajeros distintos que deben reportar dentro de la ventana para
/// que la empresa pueda revisar el grupo (regla del backend).
const _groupThreshold = 3;

/// Pestaña "Mis solicitudes" (US09): lista las solicitudes de pánico de la
/// cuenta, con su estado y seguimiento. Implementada por Mathias, con el diseño
/// del prototipo nativo.
class MyRequestsScreen extends StatefulWidget {
  const MyRequestsScreen({super.key});

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  MyRequestsRepository? _repo;
  Future<List<MyRequest>>? _future;
  int _tab = 0; // 0 = Vigentes, 1 = Finalizadas

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repo ??= MyRequestsRepository(AppScope.of(context).api);
    _future ??= _repo!.list();
  }

  Future<void> _reload() async {
    setState(() {
      _future = _repo!.list();
    });
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis solicitudes'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<List<MyRequest>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              final error = snapshot.error;
              final message = error is ApiException
                  ? error.message
                  : 'No se pudieron cargar tus solicitudes.';
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [ErrorBanner(message: message, onRetry: _reload)],
              );
            }
            final all = snapshot.data ?? const <MyRequest>[];
            final visible = all
                .where((r) => _tab == 0
                    ? ongoingRequestStatuses.contains(r.status)
                    : !ongoingRequestStatuses.contains(r.status))
                .toList();
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SafetyFilterTabs(
                  labels: const ['Vigentes', 'Finalizadas'],
                  selected: _tab,
                  onSelected: (i) => setState(() => _tab = i),
                ),
                const SizedBox(height: 16),
                if (visible.isEmpty)
                  SafetyEmptyCard(
                    icon: Icons.assignment_outlined,
                    title: _tab == 0
                        ? 'Sin solicitudes vigentes'
                        : 'Sin solicitudes finalizadas',
                    message: _tab == 0
                        ? 'Cuando envíes una solicitud de pánico aparecerá aquí '
                            'con su seguimiento en vivo.'
                        : 'Aquí verás tus solicitudes ya resueltas o cerradas.',
                  )
                else
                  for (final r in visible) ...[
                    _RequestCard(request: r, repo: _repo!),
                    const SizedBox(height: 12),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.repo});

  final MyRequest request;
  final MyRequestsRepository repo;

  void _openDetail(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MyRequestDetailScreen(request: request, repo: repo),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final view = requestStatusView(request.status);
    final note = requestStatusNote(request);
    final isCollecting = request.status == 'COLLECTING';
    final reportedAt = request.submittedAt == null
        ? null
        : DateFormat('HH:mm').format(request.submittedAt!.toLocal());

    return SafetyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Solicitud de seguridad',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: SafetyStatusPill(view: view),
          ),
          const SizedBox(height: 10),
          Text(
            [
              if (reportedAt != null) 'Registrada $reportedAt',
              if (request.groupReference != null) request.groupReference!,
            ].join(' · '),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (isCollecting) ...[
            const SizedBox(height: 14),
            SafetyProgressBar(
              filled: request.contributorCount ?? 1,
              total: _groupThreshold,
            ),
            const SizedBox(height: 12),
            Text(
              '${request.contributorCount ?? 1} de $_groupThreshold pasajeros '
              'han reportado en esta ventana.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Tres pasajeros distintos deben reportar en menos de cinco '
              'minutos antes de que tu empresa pueda revisar el grupo.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ] else if (note != null) ...[
            const SizedBox(height: 14),
            SafetyNoteBanner(message: note),
          ],
          const SizedBox(height: 14),
          SafetyEvidenceBox(
            caption: request.hasEvidence
                ? 'Foto de evidencia · toca Ver detalle'
                : 'Sin foto de evidencia',
          ),
          const SizedBox(height: 10),
          Text(
            'Solo tú y tu empresa autorizada pueden ver esta evidencia.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => _openDetail(context),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                side: const BorderSide(color: SafetyPalette.cardBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Ver detalle'),
            ),
          ),
        ],
      ),
    );
  }
}
