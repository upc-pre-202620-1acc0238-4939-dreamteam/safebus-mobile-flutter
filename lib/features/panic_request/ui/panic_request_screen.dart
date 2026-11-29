import 'package:flutter/material.dart';

import '../../../app/app_dependencies.dart';
import '../../../core/media/image_validator.dart';
import '../../../core/media/photo_picker.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/error_banner.dart';
import '../data/panic_request_controller.dart';
import '../domain/panic_request.dart';

enum _Step { compose, review, done }

/// Solicitud de seguridad: redactar → revisar → resultado. El `id` se genera
/// una vez por solicitud para que cualquier reintento sea idempotente.
class PanicRequestScreen extends StatefulWidget {
  const PanicRequestScreen({super.key, required this.journeyId});

  final int journeyId;

  @override
  State<PanicRequestScreen> createState() => _PanicRequestScreenState();
}

class _PanicRequestScreenState extends State<PanicRequestScreen> {
  final _form = GlobalKey<FormState>();
  final _message = TextEditingController();

  _Step _step = _Step.compose;
  PickedPhoto? _photo;
  PanicDraft? _draft;
  SubmitOutcome? _outcome;
  String? _requestId;
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _pick(PhotoSource source) async {
    final picker = AppScope.of(context).photoPicker;
    try {
      final photo = await picker.pick(source);
      if (photo != null && mounted) {
        setState(() {
          _photo = photo;
          _error = null;
        });
      }
    } on PhotoValidationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object {
      if (mounted) {
        setState(() => _error = 'No pudimos acceder a la cámara o a la '
            'galería. Revisa los permisos de la aplicación.');
      }
    }
  }

  void _review() {
    if (!_form.currentState!.validate()) return;
    if (_photo == null) {
      setState(() => _error = 'Agrega una foto del incidente para continuar.');
      return;
    }
    setState(() {
      _error = null;
      _step = _Step.review;
    });
  }

  Future<void> _send() async {
    final controller = AppScope.of(context).panicRequests;
    // El id se conserva si el pasajero vuelve a editar tras un rechazo.
    final id = _requestId ??= controller.newRequestId();
    final draft = PanicDraft(
      id: id,
      journeyId: widget.journeyId,
      message: _message.text.trim(),
      photo: _photo!,
      activatedAt: controller.activationTime(),
    );
    setState(() {
      _sending = true;
      _error = null;
      _draft = draft;
    });
    final outcome = await controller.submit(draft);
    if (!mounted) return;
    setState(() {
      _sending = false;
      switch (outcome) {
        case SubmitRejected(:final message):
          _error = message;
          _requestId = null;
        case SubmitSent() || SubmitQueued():
          _outcome = outcome;
          _step = _Step.done;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step != _Step.review || _sending,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step = _Step.compose);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(switch (_step) {
            _Step.compose => 'Solicitar ayuda',
            _Step.review => 'Revisar solicitud',
            _Step.done => 'Solicitud enviada',
          }),
          automaticallyImplyLeading: _step != _Step.done,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  ErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],
                switch (_step) {
                  _Step.compose => _buildCompose(),
                  _Step.review => _buildReview(),
                  _Step.done => _buildDone(),
                },
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompose() {
    final photo = _photo;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InfoBanner(
            icon: Icons.shield_outlined,
            message: 'Tu solicitud solo la ven la empresa de transporte '
                'autorizada y tú.',
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _message,
            minLines: 4,
            maxLines: 6,
            maxLength: maxPanicMessageChars,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Describe el incidente',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
            validator: validatePanicMessage,
          ),
          const SizedBox(height: 8),
          Text('Foto del incidente',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text('JPEG o PNG de máximo 5 MB. No uses tu foto de registro.'),
          const SizedBox(height: 12),
          if (photo != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(photo.bytes,
                  height: 200, fit: BoxFit.cover, gaplessPlayback: true),
            ),
          if (photo != null) const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _pick(PhotoSource.camera),
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(photo == null ? 'Tomar foto' : 'Tomar otra foto'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _pick(PhotoSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Elegir de la galería'),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _review, child: const Text('Revisar')),
        ],
      ),
    );
  }

  Widget _buildReview() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Revisa antes de enviar', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mensaje', style: theme.textTheme.labelLarge),
                const SizedBox(height: 4),
                Text(_message.text.trim(), style: theme.textTheme.bodyLarge),
                const SizedBox(height: 16),
                Text('Foto del incidente', style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(_photo!.bytes,
                      height: 200, fit: BoxFit.cover, gaplessPlayback: true),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.critical),
          onPressed: _sending ? null : _send,
          icon: _sending
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Icon(Icons.send_rounded),
          label: const Text('Enviar solicitud'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed:
              _sending ? null : () => setState(() => _step = _Step.compose),
          child: const Text('Volver a editar'),
        ),
      ],
    );
  }

  Widget _buildDone() {
    final theme = Theme.of(context);
    final outcome = _outcome;
    final Widget body;
    if (outcome is SubmitSent) {
      body = _SentSummary(result: outcome.result);
    } else {
      final reason = outcome is SubmitQueued ? outcome.reason : '';
      body = Column(
        children: [
          const Icon(Icons.cloud_off_rounded,
              size: 72, color: AppColors.pending),
          const SizedBox(height: 16),
          Text('Guardada en tu teléfono',
              style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(reason, textAlign: TextAlign.center),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        body,
        const SizedBox(height: 32),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Listo'),
        ),
        if (_draft != null && outcome is SubmitQueued) ...[
          const SizedBox(height: 8),
          const Text(
            'La verás en "Mi viaje" como pendiente hasta que se envíe.',
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

class _SentSummary extends StatelessWidget {
  const _SentSummary({required this.result});

  final PanicRequestResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final group = result.groupLabel;
    final contributors = result.contributorLabel;
    return Column(
      children: [
        Icon(
          result.isLate
              ? Icons.history_toggle_off_rounded
              : Icons.check_circle_rounded,
          size: 72,
          color: result.isLate ? AppColors.pending : AppColors.secondary,
        ),
        const SizedBox(height: 16),
        Text(result.statusLabel,
            style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(result.statusExplanation, textAlign: TextAlign.center),
        const SizedBox(height: 20),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Estado del reporte'),
                subtitle: Text(group ?? 'Sin reporte asociado'),
              ),
              ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: const Text('Pasajeros que lo solicitaron'),
                subtitle: Text(contributors ?? 'No aplica'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
