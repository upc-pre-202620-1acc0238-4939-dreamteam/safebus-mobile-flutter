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

  static const _tabs = <Widget>[
    JourneyScreen(),
    BusAlertsScreen(),
    MyRequestsScreen(),
    AccountScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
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
