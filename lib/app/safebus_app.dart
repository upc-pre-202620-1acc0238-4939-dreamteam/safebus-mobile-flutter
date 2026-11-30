import 'package:flutter/material.dart';

import '../features/auth/data/session_controller.dart';
import '../features/auth/ui/login_screen.dart';
import '../features/passenger/passenger_shell.dart';
import '../theme/app_theme.dart';
import '../widgets/safebus_logo.dart';
import 'app_dependencies.dart';

class SafeBusApp extends StatefulWidget {
  const SafeBusApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<SafeBusApp> createState() => _SafeBusAppState();
}

class _SafeBusAppState extends State<SafeBusApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  SessionStatus? _lastStatus;

  SessionController get _session => widget.dependencies.session;

  @override
  void initState() {
    super.initState();
    _session.addListener(_onSessionChanged);
    _session.restore();
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }

  // Al perder la sesión (cierre o expiración) se descartan las pantallas
  // apiladas para que el usuario vea el login y no una pantalla huérfana.
  void _onSessionChanged() {
    final status = _session.status;
    if (status == SessionStatus.unauthenticated &&
        _lastStatus == SessionStatus.authenticated) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
    _lastStatus = status;
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      dependencies: widget.dependencies,
      child: MaterialApp(
        title: 'SafeBus',
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: ListenableBuilder(
          listenable: _session,
          builder: (context, _) => switch (_session.status) {
            SessionStatus.restoring => const _SplashScreen(),
            SessionStatus.restoreFailed => _RestoreFailedScreen(
                onRetry: _session.restore,
                onLogin: _session.continueToLogin,
              ),
            SessionStatus.unauthenticated => const LoginScreen(),
            SessionStatus.authenticated => const PassengerShell(),
          },
        ),
      ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: SafeBusLogo(fontSize: 40)),
    );
  }
}

class _RestoreFailedScreen extends StatelessWidget {
  const _RestoreFailedScreen({required this.onRetry, required this.onLogin});

  final VoidCallback onRetry;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SafeBusLogo(fontSize: 40),
                const SizedBox(height: 32),
                Text(
                  'No pudimos recuperar tu sesión',
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tu sesión sigue guardada. Reintenta o inicia sesión de nuevo.',
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onLogin,
                  child: const Text('Ir a iniciar sesión'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
