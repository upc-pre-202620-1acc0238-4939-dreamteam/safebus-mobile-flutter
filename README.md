# SafeBus Mobile — Flutter (Pasajero)

Aplicación móvil de **SafeBus** (startup **DreamTeam**) en Flutter. Está dirigida **solo al segmento Pasajero** y abre directamente en el flujo del pasajero (inicio de sesión / registro). Ya no existe selector de rol.

## Estado

| Bloque | Contenido | Rama |
|---|---|---|
| 1 | Base de red, registro (US23) y sesión (US16) | `feature/passenger-api-auth` |
| 2 | Viaje por QR (US06) | `feature/passenger-journey` |
| 3 | Solicitud de pánico (US08) | `feature/passenger-panic-request` |
| 4 | Fin automático del viaje (US24) | `feature/passenger-auto-exit` |

Las pestañas **Alertas del bus** y **Mis solicitudes** pertenecen a otro integrante y por ahora son pantallas vacías (`EmptyState`) en sus propios archivos.

## Requisitos

- Flutter SDK ≥ 3.4.0
- Android SDK (la distribución es solo Android)

## Cómo ejecutarlo

```bash
flutter pub get
flutter run                       # usa el backend de producción por defecto
flutter run --dart-define=SAFEBUS_API_URL=http://10.0.2.2:8080   # backend local desde el emulador
```

### Configuración por `--dart-define`

| Variable | Valor por defecto | Uso |
|---|---|---|
| `SAFEBUS_API_URL` | `https://safebus-api-production-cb4d.up.railway.app` | URL base del backend |
| `SAFEBUS_TERMS_VERSION` | `2026-10` | Versión de términos enviada al registrarse |

## Arquitectura

Arquitectura por features (`data` / `domain` / `ui`). Inyección con `AppScope` (`InheritedWidget`) y estado con `ChangeNotifier`; no se usa otro paquete de estado.

```
lib/
├── main.dart
├── app/                       # AppDependencies + AppScope, SafeBusApp (AuthGate)
├── core/
│   ├── config/                # AppConfig (URL base, versión de términos)
│   ├── network/               # ApiClient único, ApiException, mensajes en español
│   ├── location/              # Permisos/posiciones GPS (geolocator) y distancia
│   ├── media/                 # Validación de imágenes y selector de fotos
│   └── storage/               # SecureStore (flutter_secure_storage)
├── theme/  widgets/           # Tema Material 3 claro/oscuro y widgets compartidos
└── features/
    ├── auth/                  # Registro, login, sesión, cuenta
    ├── passenger/             # PassengerShell (barra de navegación con 4 pestañas)
    ├── journey/               # Mi viaje y fin automático (SeparationDetector)
    ├── panic_request/         # Solicitud de seguridad + cola local (Drift)
    ├── bus_alerts/            # Alertas del bus (pendiente, otro integrante)
    └── my_requests/           # Mis solicitudes (pendiente, otro integrante)
```

### Para quien integra las pestañas pendientes

- Obtén el cliente HTTP con `AppScope.of(context).api` (`ApiClient`): ya agrega el `Bearer`, aplica timeouts, soporta multipart (`postMultipart`) y bytes (`getBytes`), y traduce los errores del backend a mensajes en español (`ApiException.message`). Un 401 cierra la sesión automáticamente.
- Reemplaza el contenido de `bus_alerts_screen.dart` o `my_requests_screen.dart`; el shell ya los monta.
- No se registran tokens, DNI ni contraseñas en ningún log.

## Sesión

- El token se guarda en `flutter_secure_storage`. Al abrir la app se restaura y, si expiró o el backend responde 401, se vuelve al login con un aviso.
- Si no se puede leer el almacenamiento seguro al abrir (error o más de 10 s), la sesión guardada **no se borra**: se muestra «No pudimos recuperar tu sesión» con **Reintentar** e **Ir a iniciar sesión**. Solo se borra si está corrupta, es de otro rol o expiró (login con «Tu sesión expiró»). Sin internet no se borra nada.
- Solo se aceptan cuentas con rol `PASSENGER`.
- `SessionController` expone ganchos (`addBeforeSignOutHook`, `addAfterSignInHook`) para que el viaje activo se termine o se encole al cerrar sesión.

## Viaje por QR (US06)

- **Mi viaje**: escanear el QR de la unidad (`mobile_scanner`) o ingresar el código manualmente (también se ofrece si la cámara no está disponible). Llama a `POST /api/v1/journeys` y muestra placa, empresa y su validación, ruta, trayecto y conductor.
- El QR de la unidad que emite la app de Supervisor es `safebus://bus/{id}?code={credencial}`: al escanear o escribir, la app envía solo el `code` decodificado (mismas reglas que `BusQr.parse`). Un texto sin ese esquema se envía tal cual; un `safebus://` mal formado se rechaza con un mensaje.
- El viaje activo (incluidos `busId` y `shiftId`) se guarda en almacenamiento seguro, por cuenta (clave con el `sub` del JWT), y se recupera al reabrir la app o volver a iniciar sesión con esa misma cuenta.
- Si se deniega el permiso de ubicación o el GPS está apagado, el viaje continúa y se avisa; se puede finalizar manualmente.
- **Finalizar** envía `reason=MANUAL`. Si falla la red, el viaje sigue activo y se puede reintentar.
- **Cerrar sesión** termina el viaje con `SIGN_OUT`; sin conexión el fin se encola (con la hora, el motivo y el resumen originales) en una lista por cuenta, y se envía cuando esa misma cuenta vuelve a iniciar sesión; el pendiente de una cuenta nunca pisa ni se envía con la sesión de otra. Un 403 `JOURNEY_ACCESS_DENIED` de su propia cuenta descarta el pendiente; un 401 no. Al cambiar de cuenta se limpia de memoria el viaje y se detiene el seguimiento de GPS; las operaciones en curso no continúan con la sesión nueva. Los datos de la versión anterior (claves sin dueño) no se leen ni se envían.
- Dependencia del backend: `busId` y `shiftId` en la respuesta de `POST /api/v1/journeys` requieren la rama `feature/journey-bus-reference` de `safebus-api` desplegada. Sin ella la app funciona, pero `busId` queda nulo.

## Solicitud de seguridad (US08)

- En **Mi viaje**, con un viaje activo, el botón **Solicitar ayuda de seguridad** abre: redactar (mensaje de 1 a 500 caracteres + foto del incidente JPEG/PNG ≤ 5 MB, nunca la de registro) → **revisar** → enviar → resultado.
- Llama a `POST /api/v1/passenger-requests` (multipart). El `id` (UUID) se genera una vez por solicitud y `activatedAt` se fija al confirmar el envío; ambos se conservan en cada reintento, por lo que el backend la trata como la misma solicitud (201 nueva / 200 reintento).
- El resultado muestra el estado (`COUNTED`, `ATTACHED`, `LATE`), el estado del reporte y cuántos pasajeros lo solicitaron (de 3 necesarios). En `LATE` los campos del grupo llegan nulos y se muestran como «Sin reporte asociado» / «No aplica».
- **Sin conexión**: antes de enviar, la solicitud se guarda en una base local (Drift/SQLite, tabla `outbox_requests`). Si el envío falla por red, tiempo agotado, error 5xx, 429 o sesión expirada (401), queda en cola y aparece en **Mi viaje** como pendiente. Se reintenta cada 30 s en primer plano, al iniciar o restaurar sesión, antes de cerrar sesión y con el botón **Reintentar**.
- Un rechazo del backend (4xx distinto de 401/408/429) al enviar se muestra en pantalla para corregirlo; si ocurre al reintentar una solicitud ya en cola, queda marcada como no enviada con el motivo y el pasajero puede descartarla.
- Limitaciones: la foto de las solicitudes en cola se guarda sin cifrar en la base SQLite local de la app; el reintento automático solo corre con la app abierta.
- **Dueño de cada solicitud**: la cola guarda con cada fila el id estable de la cuenta (`owner_id`, el claim `sub` del JWT; no se guarda el token ni el DNI). Listar, reintentar y descartar solo operan sobre las solicitudes de la cuenta con sesión activa. Al cerrar sesión se detiene el temporizador y se limpia la memoria, pero las pendientes se conservan en el teléfono para su dueño y solo se envían cuando esa misma cuenta vuelve a iniciar sesión (US16). Un reintento en curso se corta si la sesión cambia de cuenta, y un 401 tardío de otra cuenta no cierra la sesión vigente. Las filas de la versión 1 (sin dueño) se conservan pero ni se muestran ni se envían (esquema de la base en versión 2, con migración).
- Las pruebas de la cola usan `MemoryPanicOutbox` y `OutboxDatabase` con SQLite en memoria; no se ha probado contra el backend real.

## Fin automático del viaje (US24)

- Con un viaje activo, permiso de ubicación y `busId` conocido, la app lee el GPS del teléfono (primer plano) y cada 10 s consulta `GET /api/v1/vehicles/{busId}/location` para comparar ambas posiciones.
- Regla (`SeparationDetector`, clase Dart pura con pruebas): el pasajero está a **más de 100 m** de la unidad durante **60 s continuos**. Solo cuenta una comparación si ambas posiciones tienen **≤ 60 s** de antigüedad y **≤ 30 m** de imprecisión. Cualquier fallo reinicia el contador: falta una posición, posición vieja o imprecisa, el pasajero vuelve a estar cerca, o pasan **más de 30 s** entre dos comparaciones válidas.
- Estar sin conexión nunca se interpreta como bajarse: sin respuesta del backend no hay comparación y, al volver la red, el conteo empieza de cero. Un 404 `LOCATION_UNAVAILABLE` (unidad sin posición) tampoco cuenta.
- Al confirmarse, se envía `POST /api/v1/journeys/{id}/end` con `reason=AUTOMATIC_SEPARATION`, `endedAt` = momento en que empezó la separación y `summary` (distancia al confirmar y segundos separado). Si falla la conexión, el fin queda pendiente con esa misma hora y se envía antes de iniciar otro viaje, al iniciar o restaurar sesión. Si el backend rechaza la hora o el resumen (`INVALID_END_TIME` / `INVALID_END_SUMMARY`), se reintenta con la hora del servidor y, si hace falta, sin resumen.
- El GPS se detiene al terminar el viaje (manual, automático o al cerrar sesión) y al expirar la sesión; se reanuda al volver a iniciar sesión con el viaje aún activo.
- La pantalla informa si el fin automático está disponible: falta permiso o GPS apagado, `busId` desconocido, o activo.
- **Limitación (segundo plano)**: el seguimiento solo funciona con la app abierta. No hay servicio en primer plano ni permiso de ubicación en segundo plano; si Android suspende la app, no hay comparaciones, el contador se reinicia y el viaje no se termina solo (el pasajero puede finalizarlo manualmente).
- Limitación: la antigüedad de las posiciones usa el reloj del teléfono contra `capturedAt` del servidor; un reloj muy desfasado impediría el fin automático (nunca lo provocaría).
- Requiere `busId` en `POST /api/v1/journeys` (rama `feature/journey-bus-reference` de `safebus-api`). Al 2026-11-28 el backend de producción **aún no la tiene desplegada**, por lo que el flujo no se ha probado de punta a punta contra el API real; solo con pruebas automáticas (`MockClient`, reloj y GPS simulados).

## Firma release y distribución (Firebase App Distribution, solo Android)

Railway aloja únicamente el backend. La app se distribuye como APK subido **manualmente** desde la consola de Firebase App Distribution (no se usa el SDK de Firebase).

- `applicationId` / `namespace`: `com.dreamteam.safebus.flutter`.
- La firma release se lee de `android/keystore.properties`, que **no se versiona** (tampoco `*.jks`, `*.keystore` ni `google-services.json`).
- Si falta `keystore.properties`, `flutter build apk --release` **falla con un mensaje claro**: el APK de distribución nunca se firma con la clave de debug.

### 1. Generar el keystore (una sola vez)

```bash
keytool -genkeypair -v \
  -keystore android/safebus-release.jks \
  -alias safebus-release \
  -keyalg RSA -keysize 2048 -validity 10000
```

`keytool` pedirá las contraseñas de forma interactiva. Guarda el `.jks` y las contraseñas en un lugar seguro: si se pierden no podrás publicar actualizaciones firmadas con la misma clave.

### 2. Crear `android/keystore.properties`

```bash
cp android/keystore.properties.example android/keystore.properties
```

Edita el archivo y reemplaza los `CHANGE_ME_*` con tus contraseñas. `storeFile` es relativo a la carpeta `android/`.

### 3. Generar el APK apuntando a Railway

```bash
flutter build apk --release \
  --dart-define=SAFEBUS_API_URL=https://safebus-api-production-cb4d.up.railway.app
```

Resultado: `build/app/outputs/flutter-apk/app-release.apk`. Para comprobar la firma:

```bash
$ANDROID_HOME/build-tools/<version>/apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
```

### 4. Subirlo a Firebase App Distribution

1. Abre la consola de Firebase → proyecto → **App Distribution**.
2. Selecciona la app Android registrada con el id `com.dreamteam.safebus.flutter`.
3. En **Versiones**, arrastra `app-release.apk`.
4. Añade testers o grupos, escribe las notas de la versión y pulsa **Distribuir**.

Antes de cada subida incrementa `version:` (nombre+código) en `pubspec.yaml`.

> iOS no se distribuye: el bundle id de `ios/` sigue siendo el de la plantilla.

## Archivos sin uso tras quitar el selector de rol

No se eliminaron (pertenecen a la versión anterior de 30%), pero la app de pasajero ya no los referencia:

- `lib/features/role_selection/role_selection_screen.dart`
- `lib/features/driver/*` (3 archivos)
- `lib/features/supervisor/supervisor_placeholder_screen.dart`
- `lib/models/emergency.dart`, `lib/models/shift.dart`
- `lib/widgets/priority_chip.dart`
- `lib/widgets/role_pending_body.dart` (solo lo usa el placeholder de supervisor)

## Pruebas y calidad

```bash
flutter analyze
flutter test
```

Las pruebas usan `MockClient` y `MemorySecureStore`; no llaman al backend real.
