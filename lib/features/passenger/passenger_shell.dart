import 'package:flutter/material.dart';

import '../auth/ui/account_screen.dart';
import '../bus_alerts/bus_alerts_screen.dart';
import '../journey/ui/journey_screen.dart';
import '../my_requests/my_requests_screen.dart';

/// Navegación principal del pasajero. Cada pestaña vive en su feature, de
/// modo que cada integrante reemplaza su pantalla sin tocar las demás.
class PassengerShell extends StatefulWidget {
  const PassengerShell({super.key});

  @override
  State<PassengerShell> createState() => _PassengerShellState();
}

class _PassengerShellState extends State<PassengerShell> {
  int _index = 0;

  // Una pestaña se construye al abrirla por primera vez: así no consulta la
  // API (alertas, solicitudes) mientras el usuario está en otra.
  final _visited = <int>{0};

  Widget _tab(int i) {
    if (!_visited.contains(i)) return const SizedBox.shrink();
    return switch (i) {
      0 => const JourneyScreen(),
      1 => BusAlertsScreen(active: _index == 1),
      2 => const MyRequestsScreen(),
      _ => const AccountScreen(),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [for (var i = 0; i < 4; i++) _tab(i)],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() {
          _index = i;
          _visited.add(i);
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route_rounded),
            label: 'Mi viaje',
          ),
          NavigationDestination(
            icon: Icon(Icons.warning_amber_outlined),
            selectedIcon: Icon(Icons.warning_amber_rounded),
            label: 'Alertas del bus',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_rounded),
            label: 'Mis solicitudes',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_circle_outlined),
            selectedIcon: Icon(Icons.account_circle_rounded),
            label: 'Cuenta',
          ),
        ],
      ),
    );
  }
}
