import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import 'features/passenger/passenger_register_screen.dart';

void main() {
  runApp(const SafeBusApp());
}

/// Aplicación SafeBus — versión enfocada exclusivamente en el PASAJERO.
class SafeBusApp extends StatelessWidget {
  const SafeBusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SafeBus Pasajero',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const PassengerRegisterScreen(),
    );
  }
}
