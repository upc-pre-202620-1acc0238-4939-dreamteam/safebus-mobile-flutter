import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/app_dependencies.dart';
import '../../core/network/api_exception.dart';
import '../../widgets/error_banner.dart';
import '../journey/data/journey_controller.dart';
import '../journey/domain/active_journey.dart';
import '../shared/safety_ui.dart';
import 'bus_alerts_repository.dart';
import 'bus_safety_history.dart';

/// Pestaña "Alertas del bus" (US07): historial público de seguridad de la
/// unidad del viaje activo. Implementada por Mathias, con el diseño del
/// prototipo nativo.
class BusAlertsScreen extends StatefulWidget {
  const BusAlertsScreen({super.key, this.active = true});

  /// Solo consulta la API mientras la pestaña está a la vista.
  final bool active;

  @override
  State<BusAlertsScreen> createState() => _BusAlertsScreenState();
}

class _BusAlertsScreenState extends State<BusAlertsScreen> {
  JourneyController? _journey;
  BusAlertsRepository? _repo;

  int? _loadedJourneyId;
  Future<BusSafetyHistory>? _future;
  int _tab = 0; // 0 = Todas, 1 = En curso, 2 = Finalizadas

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repo ??= BusAlertsRepository(AppScope.of(context).api);
    final journey = AppScope.of(context).journey;
    if (!identical(_journey, journey)) {
      _journey?.removeListener(_syncWithSetState);
      _journey = journey;
      _journey!.addListener(_syncWithSetState);
    }
    _applyCurrent();
  }

  @override
  void didUpdateWidget(BusAlertsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _applyCurrent();
  }

  @override
  void dispose() {
    _journey?.removeListener(_syncWithSetState);
    super.dispose();
  }

  void _syncWithSetState() {
    if (!mounted) return;
    setState(_applyCurrent);
  }

  void _applyCurrent() {
    if (!widget.active) return;
    final current = _journey?.current;
    final busId = current?.busId;
    final journeyId = busId == null ? null : current!.journeyId;
    if (journeyId != _loadedJourneyId) {
      _loadedJourneyId = journeyId;
      _future = busId == null
          ? null
          : _repo!.history(busId, shiftId: current!.shiftId);
    }
  }

  Future<void> _reload() async {
    final current = _journey?.current;
    final busId = current?.busId;
    if (busId == null) return;
    setState(() {
      _future = _repo!.history(busId, shiftId: current?.shiftId);
    });
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    final current = _journey?.current;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alertas del bus'),
        actions: [
          if (current?.busId != null)
            IconButton(
              tooltip: 'Actualizar',
              onPressed: _reload,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: _buildBody(current),
    );
  }

  Widget _buildBody(ActiveJourney? current) {
    if (current == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          SafetyEmptyCard(
            icon: Icons.route_outlined,
            title: 'Sin viaje activo',
            message:
                'Inicia un viaje verificando tu bus para ver las alertas de '
                'seguridad de esa unidad.',
          ),
        ],
      );
    }
    if (current.busId == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SafetyNoteBanner(
            icon: Icons.directions_bus_outlined,
            message:
                'Viajas en ${current.plate} (${current.companyName}). Las '
                'alertas de esta unidad se mostrarán cuando el servicio '
                'entregue su identificador.',
          ),
          const SizedBox(height: 16),
          const _PublicSummaryBanner(),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: FutureBuilder<BusSafetyHistory>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            final message = error is ApiException
                ? error.message
                : 'No se pudieron cargar las alertas del bus.';
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [ErrorBanner(message: message, onRetry: _reload)],
            );
          }
          final history = snapshot.data;
          final all = history?.items ?? const <SafetyItem>[];
          final visible = all.where(_matchesTab).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SafetyFilterTabs(
                labels: const ['Todas', 'En curso', 'Finalizadas'],
                selected: _tab,
                onSelected: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 16),
              if (visible.isEmpty)
                SafetyEmptyCard(
                  icon: Icons.verified_user_outlined,
                  title: 'Sin alertas',
                  message: _tab == 0
                      ? (history?.message ??
                          'Esta unidad no tiene reportes de seguridad en este '
                              'turno.')
                      : 'No hay alertas en este filtro.',
                )
              else
                for (final item in visible) ...[
                  _AlertCard(item: item),
                  const SizedBox(height: 12),
                ],
              const SizedBox(height: 4),
              const _PublicSummaryBanner(),
            ],
          );
        },
      ),
    );
  }

  bool _matchesTab(SafetyItem item) {
    if (_tab == 0) return true;
    final ongoing = item.state != 'CLOSED' &&
        item.state != 'EXPIRED' &&
        item.state != 'NOT_APPROVED';
    return _tab == 1 ? ongoing : !ongoing;
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.item});

  final SafetyItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final view = busStateView(item.state);
    final time = item.recordedAt == null
        ? null
        : DateFormat('HH:mm').format(item.recordedAt!.toLocal());
    final origin = item.isDriver ? 'conductor' : 'pasajeros';

    return SafetyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              'Reporte ${item.reference}',
              if (time != null) time,
            ].join(' · '),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            item.isDriver
                ? 'Reporte del conductor'
                : '${item.requestCount ?? 0} ${(item.requestCount ?? 0) == 1 ? 'solicitud' : 'solicitudes'}',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: SafetyStatusPill(view: view, compact: true),
          ),
          const SizedBox(height: 12),
          Text(
            'Origen: $origin · Turno actual',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner de cierre: aclara que es un resumen público, igual que el prototipo.
class _PublicSummaryBanner extends StatelessWidget {
  const _PublicSummaryBanner();

  @override
  Widget build(BuildContext context) {
    return const SafetyNoteBanner(
      icon: Icons.lock_outline_rounded,
      message:
          'Resumen público. No se muestran las identidades, los mensajes ni '
          'las fotos de otros pasajeros.',
    );
  }
}
