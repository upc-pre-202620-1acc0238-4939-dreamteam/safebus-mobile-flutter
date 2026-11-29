import 'package:flutter/material.dart';

import '../../widgets/empty_state.dart';

/// Pestaña "Mis solicitudes" (US09). Pendiente: la implementa Mathias.
class MyRequestsScreen extends StatelessWidget {
  const MyRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mis solicitudes')),
      body: const EmptyState(
        icon: Icons.assignment_outlined,
        message: 'Esta sección estará disponible próximamente.',
      ),
    );
  }
}
