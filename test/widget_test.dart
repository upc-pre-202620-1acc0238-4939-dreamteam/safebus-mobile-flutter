import 'package:flutter_test/flutter_test.dart';

import 'package:safebus_mobile/main.dart';

void main() {
  testWidgets('La app inicia en el registro del pasajero',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SafeBusApp());

    expect(find.text('Registro de pasajero'), findsOneWidget);
    expect(find.text('Nombre completo'), findsOneWidget);
    expect(find.text('DNI'), findsOneWidget);
    expect(find.text('Contraseña'), findsOneWidget);
  });
}
