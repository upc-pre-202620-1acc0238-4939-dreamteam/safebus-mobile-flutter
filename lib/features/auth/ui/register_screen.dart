import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app_dependencies.dart';
import '../../../core/config/app_config.dart';
import '../../../core/media/image_validator.dart';
import '../../../core/media/photo_picker.dart';
import '../../../core/network/api_exception.dart';
import '../../../widgets/error_banner.dart';
import '../data/auth_repository.dart';
import '../data/session_controller.dart';
import '../domain/validators.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static const _titles = ['Crear cuenta', 'Foto de rostro', 'Contraseña y términos'];

  final _dniForm = GlobalKey<FormState>();
  final _passwordForm = GlobalKey<FormState>();
  final _dni = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  int _step = 0;
  PickedPhoto? _photo;
  bool _accepted = false;
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _dni.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _goTo(int step) => setState(() {
        _step = step;
        _error = null;
      });

  Future<void> _pick(PhotoSource source) async {
    final picker = AppScope.of(context).photoPicker;
    try {
      final photo = await picker.pick(source, frontCamera: true);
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

  Future<void> _submit() async {
    if (!_passwordForm.currentState!.validate()) return;
    if (!_accepted) {
      setState(() => _error = 'Debes aceptar los términos para continuar.');
      return;
    }
    final session = AppScope.of(context).session;
    final navigator = Navigator.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await session.register(
        dni: _dni.text.trim(),
        password: _password.text,
        facePhoto: _photo!,
      );
      if (mounted) navigator.popUntil((route) => route.isFirst);
    } on RegistrationCompletedException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
      navigator.popUntil((route) => route.isFirst);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        final code = e.code ?? '';
        if (code == 'INVALID_DNI' || code == 'DNI_ALREADY_REGISTERED') {
          _step = 0;
        } else if (code.startsWith('FACE_PHOTO')) {
          _step = 1;
        }
      });
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0 || _loading,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_step - 1);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_titles[_step]),
          leading: BackButton(
            onPressed: _loading
                ? null
                : () => _step == 0 ? Navigator.of(context).pop() : _goTo(_step - 1),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Paso ${_step + 1} de 3',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: (_step + 1) / 3),
                const SizedBox(height: 24),
                if (_error != null) ...[
                  ErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],
                switch (_step) {
                  0 => _buildDniStep(),
                  1 => _buildPhotoStep(),
                  _ => _buildPasswordStep(),
                },
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDniStep() {
    return Form(
      key: _dniForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _dni,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(8),
            ],
            decoration: const InputDecoration(
              labelText: 'DNI',
              helperText: '8 dígitos',
              prefixIcon: Icon(Icons.badge_outlined),
              border: OutlineInputBorder(),
            ),
            validator: AuthValidators.dni,
            onFieldSubmitted: (_) => _nextFromDni(),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _nextFromDni, child: const Text('Continuar')),
        ],
      ),
    );
  }

  void _nextFromDni() {
    if (_dniForm.currentState!.validate()) _goTo(1);
  }

  Widget _buildPhotoStep() {
    final photo = _photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Necesitamos una foto de tu rostro para identificarte. '
            'Debe ser JPEG o PNG de máximo 5 MB.'),
        const SizedBox(height: 16),
        Center(
          child: CircleAvatar(
            radius: 80,
            backgroundImage: photo == null ? null : MemoryImage(photo.bytes),
            child: photo == null
                ? const Icon(Icons.face_rounded, size: 72)
                : null,
          ),
        ),
        const SizedBox(height: 24),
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
        FilledButton(
          onPressed: photo == null ? null : () => _goTo(2),
          child: const Text('Continuar'),
        ),
      ],
    );
  }

  Widget _buildPasswordStep() {
    return Form(
      key: _passwordForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _password,
            enabled: !_loading,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: 'Contraseña',
              helperText: 'Al menos 8 caracteres',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
                icon: Icon(_obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: AuthValidators.newPassword,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _confirm,
            enabled: !_loading,
            obscureText: _obscure,
            decoration: const InputDecoration(
              labelText: 'Confirmar contraseña',
              prefixIcon: Icon(Icons.lock_outline_rounded),
              border: OutlineInputBorder(),
            ),
            validator: (value) =>
                value == _password.text ? null : 'Las contraseñas no coinciden.',
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  CheckboxListTile(
                    value: _accepted,
                    onChanged: _loading
                        ? null
                        : (value) => setState(() => _accepted = value ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                        'Acepto los términos y el uso de mis datos.'),
                  ),
                  TextButton(
                    onPressed: _showTerms,
                    child: const Text('Ver términos y uso de datos'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : _submit,
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Crear cuenta'),
          ),
        ],
      ),
    );
  }

  void _showTerms() {
    showDialog<void>(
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
}
