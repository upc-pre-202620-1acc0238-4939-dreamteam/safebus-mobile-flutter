import 'package:flutter/material.dart';

import '../../core/api_service.dart';
import '../../theme/app_colors.dart';
import 'passenger_scanner_screen.dart';
import 'passenger_panic_request_screen.dart';

/// Pantalla principal del pasajero, conectada al backend.
class PassengerHomeScreen extends StatefulWidget {
  const PassengerHomeScreen({super.key, required this.passengerName});

  final String passengerName;

  @override
  State<PassengerHomeScreen> createState() => _PassengerHomeScreenState();
}

class _PassengerHomeScreenState extends State<PassengerHomeScreen> {
  int _tab = 0;

  JourneyDto? _journey;
  bool _starting = false;

  List<MyRequestDto> _requests = [];
  bool _loadingRequests = false;
  String? _requestsError;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _scan() async {
    final qr = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const PassengerScannerScreen()),
    );
    if (qr == null) return;
    setState(() => _starting = true);
    try {
      final journey = await ApiService.instance.startJourney(qr);
      if (!mounted) return;
      setState(() => _journey = journey);
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('No se pudo conectar con el servidor.');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _sendRequest() async {
    final journey = _journey;
    if (journey == null) return;
    final result = await Navigator.of(context).push<PanicRequestResult>(
      MaterialPageRoute(builder: (_) => const PassengerPanicRequestScreen()),
    );
    if (result == null) return;
    try {
      await ApiService.instance.sendPanicRequest(
        journeyId: journey.journeyId,
        message: result.message,
        photo: result.photo,
      );
      _snack('Solicitud enviada.');
      await _loadRequests();
      if (mounted) setState(() => _tab = 2);
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('No se pudo conectar con el servidor.');
    }
  }

  Future<void> _loadRequests() async {
    setState(() {
      _loadingRequests = true;
      _requestsError = null;
    });
    try {
      final items = await ApiService.instance.myRequests();
      if (!mounted) return;
      setState(() => _requests = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _requestsError = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _requestsError = 'No se pudo conectar con el servidor.');
      }
    } finally {
      if (mounted) setState(() => _loadingRequests = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['Mi viaje', 'Alertas del bus', 'Mis solicitudes'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
        actions: [
          if (_tab == 2)
            IconButton(
              onPressed: _loadingRequests ? null : _loadRequests,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Actualizar',
            ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          _JourneyTab(
            passengerName: widget.passengerName,
            journey: _journey,
            starting: _starting,
            onScan: _scan,
            onSendRequest: _sendRequest,
          ),
          const _AlertsTab(),
          _RequestsTab(
            requests: _requests,
            loading: _loadingRequests,
            error: _requestsError,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.directions_bus_outlined),
            selectedIcon: Icon(Icons.directions_bus_rounded),
            label: 'Mi viaje',
          ),
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign_rounded),
            label: 'Alertas',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_rounded),
            label: 'Solicitudes',
          ),
        ],
      ),
    );
  }
}

class _JourneyTab extends StatelessWidget {
  const _JourneyTab({
    required this.passengerName,
    required this.journey,
    required this.starting,
    required this.onScan,
    required this.onSendRequest,
  });

  final String passengerName;
  final JourneyDto? journey;
  final bool starting;
  final VoidCallback onScan;
  final VoidCallback onSendRequest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final verified = journey != null;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Hola, $passengerName', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            verified
                ? 'Estás en un viaje verificado.'
                : 'Verifica tu bus para iniciar el viaje.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        verified
                            ? Icons.verified_rounded
                            : Icons.qr_code_scanner_rounded,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        verified ? 'Bus verificado' : 'Sin viaje activo',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (verified) ...[
                    Text('${journey!.busPlate} · ${journey!.companyName}',
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text('Ruta: ${journey!.routeName}',
                        style: theme.textTheme.bodyMedium),
                    Text('${journey!.origin} → ${journey!.destination}',
                        style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text('Conductor: ${journey!.driverName}',
                        style: theme.textTheme.bodyMedium),
                  ] else
                    Text(
                      'Escanea el código QR del bus para confirmar la unidad.',
                      style: theme.textTheme.bodyMedium,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!verified)
            FilledButton.icon(
              onPressed: starting ? null : onScan,
              icon: starting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Icon(Icons.qr_code_scanner_rounded),
              label: Text(starting ? 'Verificando...' : 'Verificar bus por QR'),
            ),
          const Spacer(),
          if (verified)
            FilledButton.icon(
              onPressed: onSendRequest,
              icon: const Icon(Icons.warning_amber_rounded),
              label: const Text('Enviar solicitud de pánico'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.high),
            ),
          const SizedBox(height: 8),
          Text(
            'Conectado al backend SafeBus.',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _AlertsTab extends StatelessWidget {
  const _AlertsTab();

  @override
  Widget build(BuildContext context) {
    const alerts = [
      ('Ruta con tránsito lento', 'Av. Javier Prado, sentido este', '14:10'),
      ('Paradero temporal reubicado', 'Estación Naranjal', '13:40'),
      ('Unidad en mantenimiento', 'Ruta 107', '12:55'),
    ];
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: alerts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final a = alerts[i];
        return Card(
          child: ListTile(
            leading:
                const Icon(Icons.campaign_rounded, color: AppColors.pending),
            title: Text(a.$1),
            subtitle: Text(a.$2),
            trailing: Text(a.$3),
          ),
        );
      },
    );
  }
}

class _RequestsTab extends StatelessWidget {
  const _RequestsTab({
    required this.requests,
    required this.loading,
    required this.error,
  });

  final List<MyRequestDto> requests;
  final bool loading;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (loading && requests.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (error != null && requests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.muted),
              const SizedBox(height: 12),
              Text(error!,
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    if (requests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.inbox_rounded, size: 56, color: AppColors.muted),
              const SizedBox(height: 12),
              Text('Aún no has enviado solicitudes.',
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: requests.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final r = requests[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _StatusChip(status: r.status),
                    if (r.contributorCount != null)
                      Text('${r.contributorCount} en el grupo',
                          style: theme.textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 10),
                Text(r.message, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'COLLECTING' => ('Agrupándose', AppColors.pending),
      'AWAITING_APPROVAL' => ('En revisión', AppColors.pending),
      'LATE' => ('Tardía', AppColors.muted),
      'EXPIRED' => ('Expirada', AppColors.muted),
      'NOT_APPROVED' => ('No aprobada', AppColors.muted),
      'ACTIVE' => ('Emergencia activa', AppColors.high),
      'IN_PROGRESS' => ('En atención', AppColors.high),
      'CLOSED' => ('Cerrada', AppColors.secondary),
      _ => (status, AppColors.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
  }
}
