# SafeBus Mobile — Flutter (Pasajero)

Versión en **Flutter** de la aplicación **SafeBus** (startup **DreamTeam**), enfocada **exclusivamente en el rol del Pasajero**.

## Flujo del pasajero

1. **Registro** del pasajero con nombre y DNI.
2. **Mi viaje:** verificación del bus mediante QR (simulado) para iniciar el viaje.
3. **Solicitud de pánico:** envío de un reporte con mensaje y evidencia (foto). Una solicitud aún no es una emergencia: se agrupa con otras del mismo bus antes de escalar.
4. **Alertas del bus:** avisos relevantes de la ruta y la unidad.
5. **Mis solicitudes:** seguimiento del estado de cada solicitud enviada.

## Características

- Arquitectura por features (`lib/features/passenger`).
- Tema **Material 3** con la paleta y tipografía oficiales de SafeBus.
- Tema claro y oscuro (`ThemeMode.system`).
- Navegación inferior: Mi viaje · Alertas · Solicitudes.
- Datos y escaneo **simulados** (prototipo, sin backend).

## Estructura

```
lib/
├── main.dart                         # Entry point + MaterialApp
├── theme/                            # Paleta y tema (Material 3 + Inter)
├── models/
│   └── passenger_request.dart        # Solicitud de pánico y su estado
├── widgets/
│   └── safebus_logo.dart             # Marca SafeBus
└── features/passenger/
    ├── passenger_register_screen.dart      # Registro (nombre + DNI)
    ├── passenger_home_screen.dart          # Mi viaje / Alertas / Solicitudes
    ├── passenger_scanner_screen.dart       # Verificación del bus por QR
    └── passenger_panic_request_screen.dart # Formulario de solicitud de pánico
```

## Cómo ejecutarlo

```bash
flutter pub get
flutter run
```

---

Proyecto académico — DreamTeam · SafeBus.
