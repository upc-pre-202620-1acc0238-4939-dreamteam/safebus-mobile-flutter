import 'package:flutter/material.dart';

import '../../core/app_assets.dart';
import '../../theme/app_colors.dart';

/// Resultado devuelto al enviar una solicitud de pánico.
class PanicRequestResult {
  const PanicRequestResult({required this.message, required this.photo});

  final String message;
  final List<int> photo;
}

/// Formulario de solicitud de pánico del pasajero (mensaje + evidencia simulada).
class PassengerPanicRequestScreen extends StatefulWidget {
  const PassengerPanicRequestScreen({super.key});

  @override
  State<PassengerPanicRequestScreen> createState() =>
      _PassengerPanicRequestScreenState();
}

class _PassengerPanicRequestScreenState
    extends State<PassengerPanicRequestScreen> {
  final _message = TextEditingController();
  final bool _hasPhoto = true; // evidencia simulada adjunta por defecto

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final msg = _message.text.trim();
    if (msg.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Describe brevemente lo que ocurre.')),
      );
      return;
    }
    final photo = await loadPlaceholderPhoto();
    if (!mounted) return;
    Navigator.of(context).pop(PanicRequestResult(message: msg, photo: photo));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Solicitud de pánico')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.pending.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: AppColors.high),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Una solicitud todavía no es una emergencia: se agrupa '
                      'con otras del mismo bus antes de escalar.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text('¿Qué está ocurriendo?', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              controller: _message,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Describe la situación...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(
                  _hasPhoto
                      ? Icons.check_circle_rounded
                      : Icons.photo_camera_outlined,
                  color: _hasPhoto ? AppColors.secondary : Colors.grey,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Evidencia (foto): adjunta (simulada)',
                      style: theme.textTheme.bodyMedium),
                ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.send_rounded),
              label: const Text('Enviar solicitud'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.high),
            ),
          ],
        ),
      ),
    );
  }
}
