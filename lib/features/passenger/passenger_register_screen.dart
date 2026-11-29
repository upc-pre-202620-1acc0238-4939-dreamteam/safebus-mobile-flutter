import 'package:flutter/material.dart';

import '../../core/api_service.dart';
import '../../core/app_assets.dart';
import '../../widgets/safebus_logo.dart';
import 'passenger_home_screen.dart';

/// Registro del pasajero conectado al backend (crea la cuenta e inicia sesión).
class PassengerRegisterScreen extends StatefulWidget {
  const PassengerRegisterScreen({super.key});

  @override
  State<PassengerRegisterScreen> createState() =>
      _PassengerRegisterScreenState();
}

class _PassengerRegisterScreenState extends State<PassengerRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _dni = TextEditingController();
  final _password = TextEditingController();
  bool _terms = false;
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _dni.dispose();
    _password.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _continue() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_terms) {
      _snack('Debes aceptar los términos y condiciones.');
      return;
    }
    setState(() => _loading = true);
    try {
      final photo = await loadPlaceholderPhoto();
      final dni = _dni.text.trim();
      final pass = _password.text;

      try {
        await ApiService.instance
            .registerPassenger(dni: dni, password: pass, facePhoto: photo);
      } on ApiException catch (e) {
        // Si el DNI ya estaba registrado, seguimos directo a iniciar sesión.
        if (e.code != 'DNI_ALREADY_REGISTERED') rethrow;
      }

      await ApiService.instance.signIn(dni, pass);

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PassengerHomeScreen(passengerName: _name.text.trim()),
        ),
      );
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('No se pudo conectar con el servidor. '
          'Verifica que el backend esté corriendo.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                const SafeBusLogo(fontSize: 34),
                const SizedBox(height: 8),
                Text('Registro de pasajero',
                    style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text('Ingresa tus datos para viajar seguro.',
                    style: theme.textTheme.bodyMedium),
                const SizedBox(height: 28),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  enabled: !_loading,
                  decoration: const InputDecoration(
                    labelText: 'Nombre completo',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Ingresa tu nombre'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _dni,
                  keyboardType: TextInputType.number,
                  maxLength: 8,
                  enabled: !_loading,
                  decoration: const InputDecoration(
                    labelText: 'DNI',
                    prefixIcon: Icon(Icons.badge_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().length != 8)
                      ? 'El DNI debe tener 8 dígitos'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  enabled: !_loading,
                  decoration: const InputDecoration(
                    labelText: 'Contraseña',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.length < 8)
                      ? 'La contraseña debe tener al menos 8 caracteres'
                      : null,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.verified_user_outlined,
                        size: 18, color: Colors.grey),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Foto de rostro: adjunta (simulada)',
                          style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
                CheckboxListTile(
                  value: _terms,
                  onChanged: _loading
                      ? null
                      : (v) => setState(() => _terms = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Acepto los términos y condiciones'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _loading ? null : _continue,
                  child: _loading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Registrarme y continuar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
