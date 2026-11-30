import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';

/// Términos y uso de datos: mismo contenido en el registro y en Cuenta.
Future<void> showTermsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Términos y uso de datos'),
      content: const SingleChildScrollView(
        child: Text(
          'SafeBus usa tu DNI y la foto de tu rostro para identificarte '
          'durante tus viajes. Las solicitudes de seguridad que envíes y '
          'su evidencia solo pueden ser vistas por ti y por la empresa de '
          'transporte autorizada.\n\n'
          'Versión de los términos: ${AppConfig.termsVersion}.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}
