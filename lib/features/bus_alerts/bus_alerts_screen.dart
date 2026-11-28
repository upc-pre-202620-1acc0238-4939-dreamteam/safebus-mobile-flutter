import 'package:flutter/material.dart';

import '../../widgets/empty_state.dart';

/// Pestaña "Alertas del bus" (US07). Pendiente: la implementa Mathias.
class BusAlertsScreen extends StatelessWidget {
  const BusAlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alertas del bus')),
      body: const EmptyState(
        icon: Icons.warning_amber_rounded,
        message: 'Esta sección estará disponible próximamente.',
      ),
    );
  }
}
