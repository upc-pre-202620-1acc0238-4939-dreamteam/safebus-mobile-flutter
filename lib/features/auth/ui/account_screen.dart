import 'package:flutter/material.dart';

import '../../../app/app_dependencies.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/error_banner.dart';
import '../data/account_profile_controller.dart';
import 'terms_dialog.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _signingOut = false;

  Future<void> _confirmSignOut() async {
    final session = AppScope.of(context).session;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text(
            'Si tienes un viaje activo, se terminará al cerrar sesión.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _signingOut = true);
    try {
      await session.signOut();
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = AppScope.of(context).profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Cuenta')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: _ProfileCard(profile: profile),
              ),
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () => showTermsDialog(context),
              icon: const Icon(Icons.description_outlined),
              label: const Text('Ver términos y uso de datos'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _signingOut ? null : _confirmSignOut,
              icon: _signingOut
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.logout_rounded),
              label: const Text('Cerrar sesión'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile});

  final AccountProfileController profile;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: profile,
      builder: (context, _) {
        if (profile.status == AccountProfileStatus.idle) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            profile.ensureLoaded();
          });
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: switch (profile.status) {
              AccountProfileStatus.ready => _ProfileDetails(profile: profile),
              AccountProfileStatus.error => ErrorBanner(
                  message: profile.error ??
                      'No pudimos cargar los datos de tu cuenta.',
                  onRetry: profile.load,
                ),
              _ => const SizedBox(
                  height: 160,
                  child: Center(child: CircularProgressIndicator()),
                ),
            },
          ),
        );
      },
    );
  }
}

class _ProfileDetails extends StatelessWidget {
  const _ProfileDetails({required this.profile});

  final AccountProfileController profile;

  @override
  Widget build(BuildContext context) {
    final photo = profile.photo;
    return Column(
      children: [
        ClipOval(
          child: SizedBox(
            width: 120,
            height: 120,
            child: photo == null
                ? const _PhotoPlaceholder()
                : Image(
                    image: photo,
                    fit: BoxFit.cover,
                    gaplessPlayback: false,
                    semanticLabel: 'Foto de rostro registrada',
                    errorBuilder: (_, __, ___) => const _PhotoPlaceholder(),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'DNI: ${profile.dni}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ],
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.primary.withValues(alpha: 0.12),
      child: const Icon(Icons.person_rounded,
          size: 64, color: AppColors.primary),
    );
  }
}
