import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../domain/active_journey.dart';

/// Resultado del escáner: un código leído, o el pedido de escribirlo a mano.
class ScanOutcome {
  const ScanOutcome.code(String this.code) : manual = false;
  const ScanOutcome.manual()
      : code = null,
        manual = true;

  final String? code;
  final bool manual;
}

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _done = false;
  String? _invalid;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    String? invalid;
    for (final barcode in capture.barcodes) {
      try {
        final code = normalizeBusQrCode(barcode.rawValue);
        if (code != null) {
          _done = true;
          Navigator.of(context).pop(ScanOutcome.code(code));
          return;
        }
      } on InvalidBusQrException catch (e) {
        invalid = e.message;
      }
    }
    if (invalid != null && invalid != _invalid) {
      setState(() => _invalid = invalid);
    }
  }

  void _manual() {
    if (_done) return;
    _done = true;
    Navigator.of(context).pop(const ScanOutcome.manual());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Escanear QR de la unidad')),
      body: Column(
        children: [
          Expanded(
            child: MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    error.errorCode == MobileScannerErrorCode.permissionDenied
                        ? 'Necesitamos permiso de cámara para escanear el '
                            'código. Actívalo en los ajustes o ingresa el '
                            'código manualmente.'
                        : 'No pudimos usar la cámara. Ingresa el código '
                            'manualmente.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _invalid ??
                        'Apunta la cámara al código QR pegado en la unidad.',
                    textAlign: TextAlign.center,
                    style: _invalid == null
                        ? null
                        : TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _manual,
                    icon: const Icon(Icons.keyboard_alt_outlined),
                    label: const Text('Ingresar código manualmente'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
