import 'package:flutter/material.dart';

import '../../../app/app_dependencies.dart';
import '../../../theme/app_colors.dart';

/// Solicitudes guardadas sin conexión y las que el backend rechazó.
class QueuedRequestsCard extends StatelessWidget {
  const QueuedRequestsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).panicRequests;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final queued = controller.queued;
        final rejected = controller.rejected;
        if (queued.isEmpty && rejected.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Card(
            child: Column(
              children: [
                if (queued.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.cloud_upload_outlined,
                        color: AppColors.pending),
                    title: Text(queued.length == 1
                        ? '1 solicitud pendiente de envío'
                        : '${queued.length} solicitudes pendientes de envío'),
                    subtitle: const Text(
                        'Se enviarán automáticamente cuando haya conexión.'),
                    trailing: TextButton(
                      onPressed: controller.retryQueued,
                      child: const Text('Reintentar'),
                    ),
                  ),
                for (final entry in rejected)
                  ListTile(
                    leading: const Icon(Icons.error_outline_rounded,
                        color: AppColors.critical),
                    title: const Text('Una solicitud no pudo enviarse'),
                    subtitle: Text(entry.rejection!),
                    trailing: TextButton(
                      onPressed: () => controller.dismissRejected(entry.id),
                      child: const Text('Descartar'),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
