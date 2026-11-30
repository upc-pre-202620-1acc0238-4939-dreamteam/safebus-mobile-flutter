import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../core/location/location_gateway.dart';
import '../core/media/photo_picker.dart';
import '../core/network/api_client.dart';
import '../core/storage/secure_store.dart';
import '../features/auth/data/account_profile_controller.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/passenger_profile_repository.dart';
import '../features/auth/data/session_controller.dart';
import '../features/journey/data/auto_exit_coordinator.dart';
import '../features/journey/data/auto_exit_monitor.dart';
import '../features/journey/data/bus_location_repository.dart';
import '../features/journey/data/journey_controller.dart';
import '../features/journey/data/journey_repository.dart';
import '../features/panic_request/data/outbox_database.dart';
import '../features/panic_request/data/panic_outbox.dart';
import '../features/panic_request/data/panic_request_controller.dart';
import '../features/panic_request/data/panic_request_repository.dart';

/// Contenedor de dependencias de la app. [api] es el único cliente HTTP:
/// el resto de las features (incluidas las de Mathias) lo reutilizan.
class AppDependencies {
  AppDependencies({
    required this.api,
    required this.store,
    required this.auth,
    required this.session,
    required this.profile,
    required this.photoPicker,
    required this.location,
    required this.journey,
    required this.panicRequests,
    required this.autoExit,
  });

  factory AppDependencies.create({
    String? baseUrl,
    http.Client? httpClient,
    SecureStore? store,
    PhotoPicker? photoPicker,
    LocationGateway? location,
    PanicOutbox? outbox,
    Duration? outboxRetryInterval = const Duration(seconds: 30),
    Duration autoExitInterval = const Duration(seconds: 10),
    bool autoExitEnabled = true,
  }) {
    final secureStore = store ?? FlutterSecureStore();
    late final SessionController session;
    final api = ApiClient(
      baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
      httpClient: httpClient,
      tokenProvider: () async => session.accessToken,
      onUnauthorized: (token) => session.handleUnauthorized(usedToken: token),
    );
    final auth = AuthRepository(api);
    session = SessionController(repository: auth, store: secureStore);
    final profile = AccountProfileController(
      repository: PassengerProfileRepository(api),
      ownerId: () => session.userId,
    );
    session.addListener(profile.onSessionChanged);
    final locationGateway = location ?? GeolocatorLocationGateway();
    final journey = JourneyController(
      repository: JourneyRepository(api),
      store: secureStore,
      location: locationGateway,
      ownerId: () => session.userId,
    );
    // Antes que el fin automático: limpia el viaje de la cuenta anterior antes
    // de que nadie lo lea con la sesión nueva.
    session.addListener(journey.onSessionChanged);
    final panicRequests = PanicRequestController(
      repository: PanicRequestRepository(api),
      outbox: outbox ?? OutboxDatabase.open(),
      ownerId: () => session.userId,
      retryInterval: outboxRetryInterval,
    );
    session.addListener(panicRequests.onSessionChanged);
    final autoExit = AutoExitCoordinator(
      journey: journey,
      session: session,
      monitor: AutoExitMonitor(
        location: locationGateway,
        bus: BusLocationRepository(api),
        pollInterval: autoExitInterval,
      ),
      enabled: autoExitEnabled,
    );
    // Las solicitudes pendientes se envían antes de terminar el viaje.
    session
      ..addBeforeSignOutHook(panicRequests.retryQueued)
      ..addBeforeSignOutHook(journey.endForSignOut)
      ..addAfterSignInHook(journey.onSessionStarted)
      ..addAfterSignInHook(panicRequests.onSessionStarted);
    return AppDependencies(
      api: api,
      store: secureStore,
      auth: auth,
      session: session,
      profile: profile,
      photoPicker: photoPicker ?? ImagePickerPhotoPicker(),
      location: locationGateway,
      journey: journey,
      panicRequests: panicRequests,
      autoExit: autoExit,
    );
  }

  final ApiClient api;
  final SecureStore store;
  final AuthRepository auth;
  final SessionController session;
  final AccountProfileController profile;
  final PhotoPicker photoPicker;
  final LocationGateway location;
  final JourneyController journey;
  final PanicRequestController panicRequests;
  final AutoExitCoordinator autoExit;
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.dependencies, required super.child});

  final AppDependencies dependencies;

  static AppDependencies of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope no encontrado en el árbol de widgets');
    return scope!.dependencies;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      dependencies != oldWidget.dependencies;
}
