import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/app_dependencies.dart';
import '../../../core/location/location_gateway.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/error_banner.dart';
import '../../panic_request/ui/panic_request_screen.dart';
import '../../panic_request/ui/queued_requests_card.dart';
import '../data/journey_controller.dart';
import '../domain/active_journey.dart';
import 'qr_scanner_screen.dart';

/// Pestaña "Mi viaje": inicio por QR (o código manual) y viaje activo.
class JourneyScreen extends StatelessWidget {
  const JourneyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).journey;
    return Scaffold(
      appBar: AppBar(title: const Text('Mi viaje')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                controller.current == null
                    ? _StartJourneyView(controller: controller)
                    : _ActiveJourneyView(
                        controller: controller, journey: controller.current!),
                const QueuedRequestsCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StartJourneyView extends StatelessWidget {
  const _StartJourneyView({required this.controller});

  final JourneyController controller;

  Future<void> _scan(BuildContext context) async {
    final outcome = await Navigator.of(context).push<ScanOutcome>(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (outcome == null || !context.mounted) return;
    if (outcome.manual) {
      await _manual(context);
    } else {
      await controller.start(outcome.code!);
    }
  }

  Future<void> _manual(BuildContext context) async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _ManualCodeDialog(),
    );
    if (code != null) await controller.start(code);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = controller.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.error != null) ...[
          ErrorBanner(message: controller.error!),
          const SizedBox(height: 16),
        ],
        if (controller.notice != null) ...[
          InfoBanner(
              icon: Icons.check_circle_outline_rounded,
              message: controller.notice!),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: controller.clearNotice,
              child: const Text('Entendido'),
            ),
          ),
        ],
        const SizedBox(height: 24),
        Icon(Icons.qr_code_scanner_rounded,
            size: 96, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(height: 16),
        Text('Inicia tu viaje',
            style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          'Escanea el código QR de la unidad para registrar tu viaje.',
          style: theme.textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        FilledButton.icon(
          onPressed: busy ? null : () => _scan(context),
          icon: busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Icon(Icons.qr_code_scanner_rounded),
          label: Text(busy ? 'Verificando…' : 'Escanear QR'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: busy ? null : () => _manual(context),
          icon: const Icon(Icons.keyboard_alt_outlined),
          label: const Text('Ingresar código manualmente'),
        ),
      ],
    );
  }
}

class _ManualCodeDialog extends StatefulWidget {
  const _ManualCodeDialog();

  @override
  State<_ManualCodeDialog> createState() => _ManualCodeDialogState();
}

class _ManualCodeDialogState extends State<_ManualCodeDialog> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.of(context).pop(normalizeBusQrCode(_code.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Código de la unidad'),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _code,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Código',
            helperText: 'Es el texto que acompaña al QR de la unidad',
            border: OutlineInputBorder(),
          ),
          validator: (value) {
            try {
              return normalizeBusQrCode(value) == null
                  ? 'Ingresa el código de la unidad.'
                  : null;
            } on InvalidBusQrException catch (e) {
              return e.message;
            }
          },
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _submit,
          child: const Text('Iniciar viaje'),
        ),
      ],
    );
  }
}

class _ActiveJourneyView extends StatelessWidget {
  const _ActiveJourneyView({required this.controller, required this.journey});

  final JourneyController controller;
  final ActiveJourney journey;

  Future<void> _confirmEnd(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Finalizar viaje'),
        content: const Text('¿Quieres terminar tu viaje ahora?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Finalizar'),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.endManually();
  }

  String _locationMessage(LocationAccess access) => switch (access) {
        LocationAccess.serviceDisabled =>
          'El GPS está desactivado. Tu viaje continúa, pero no podremos '
              'terminarlo automáticamente; finalízalo tú cuando bajes.',
        _ => 'Sin permiso de ubicación. Tu viaje continúa, pero no podremos '
            'terminarlo automáticamente; finalízalo tú cuando bajes.',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = controller.busy;
    final started =
        DateFormat('dd/MM/yyyy HH:mm').format(journey.startedAt.toLocal());
    final access = controller.locationAccess;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.error != null) ...[
          ErrorBanner(message: controller.error!),
          const SizedBox(height: 16),
        ],
        if (access != LocationAccess.granted) ...[
          InfoBanner(
            icon: Icons.location_off_outlined,
            message: _locationMessage(access),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: access == LocationAccess.deniedForever
                  ? controller.openLocationSettings
                  : controller.requestLocationAgain,
              child: Text(access == LocationAccess.deniedForever
                  ? 'Abrir ajustes'
                  : 'Permitir ubicación'),
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (access == LocationAccess.granted) ...[
          InfoBanner(
            icon: journey.busId == null
                ? Icons.info_outline_rounded
                : Icons.my_location_rounded,
            message: journey.busId == null
                ? 'No pudimos identificar la unidad para terminar el viaje '
                    'automáticamente; finalízalo tú cuando bajes.'
                : 'Terminaremos tu viaje automáticamente cuando te alejes de '
                    'la unidad. Funciona con la app abierta.',
          ),
          const SizedBox(height: 8),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.directions_bus_rounded,
                        color: AppColors.primary, size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Viaje en curso',
                              style: theme.textTheme.labelLarge),
                          Text(journey.plate,
                              style: theme.textTheme.headlineSmall),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 28),
                _DetailRow(
                    icon: Icons.business_rounded,
                    label: 'Empresa',
                    value: journey.companyName),
                _DetailRow(
                  icon: journey.companyValidated
                      ? Icons.verified_rounded
                      : Icons.warning_amber_rounded,
                  label: 'Validación',
                  value: journey.companyValidated
                      ? 'Empresa validada'
                      : 'Empresa no validada',
                ),
                _DetailRow(
                    icon: Icons.route_rounded,
                    label: 'Ruta',
                    value: journey.routeName),
                _DetailRow(
                    icon: Icons.swap_horiz_rounded,
                    label: 'Trayecto',
                    value: '${journey.origin} → ${journey.destination}'),
                _DetailRow(
                    icon: Icons.person_rounded,
                    label: 'Conductor',
                    value: journey.driverPublicName),
                _DetailRow(
                    icon: Icons.schedule_rounded,
                    label: 'Inicio',
                    value: started),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.critical),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => PanicRequestScreen(journeyId: journey.journeyId),
          )),
          icon: const Icon(Icons.warning_amber_rounded),
          label: const Text('Solicitar ayuda de seguridad'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: busy ? null : () => _confirmEnd(context),
          icon: busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Icon(Icons.stop_circle_outlined),
          label: const Text('Finalizar viaje'),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(
      {required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          SizedBox(
            width: 92,
            child: Text(label,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
  }
}
