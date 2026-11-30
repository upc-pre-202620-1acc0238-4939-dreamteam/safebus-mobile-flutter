import 'package:flutter/material.dart';

import '../../core/api_config.dart';
import '../../theme/app_colors.dart';

/// Verificación del bus por QR (simulada): devuelve el código QR del bus demo.
class PassengerScannerScreen extends StatelessWidget {
  const PassengerScannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verificar bus')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.secondary, width: 3),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.qr_code_2_rounded, size: 120),
            ),
            const SizedBox(height: 24),
            Text(
              'Apunta la cámara al código QR del bus. '
              '(Escaneo simulado: se usa el bus de demostración.)',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(ApiConfig.demoBusQr),
              child: const Text('Simular escaneo correcto'),
            ),
          ],
        ),
      ),
    );
  }
}
