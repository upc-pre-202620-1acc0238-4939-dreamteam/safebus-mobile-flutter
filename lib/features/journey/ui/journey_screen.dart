import 'package:flutter/material.dart';

import '../../../widgets/empty_state.dart';

/// Pestaña "Mi viaje". El flujo de QR y viaje activo llega en el bloque 2.
class JourneyScreen extends StatelessWidget {
  const JourneyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mi viaje')),
      body: const EmptyState(
        icon: Icons.qr_code_scanner_rounded,
        message: 'Escanea el código QR de la unidad para iniciar tu viaje.',
      ),
    );
  }
}
