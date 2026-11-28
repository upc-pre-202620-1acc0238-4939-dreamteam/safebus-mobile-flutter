import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../core/media/photo_picker.dart';
import '../core/network/api_client.dart';
import '../core/storage/secure_store.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/session_controller.dart';

/// Contenedor de dependencias de la app. [api] es el único cliente HTTP:
/// el resto de las features (incluidas las de Mathias) lo reutilizan.
class AppDependencies {
  AppDependencies({
    required this.api,
    required this.store,
    required this.auth,
    required this.session,
    required this.photoPicker,
  });

  factory AppDependencies.create({
    String? baseUrl,
    http.Client? httpClient,
    SecureStore? store,
    PhotoPicker? photoPicker,
  }) {
    final secureStore = store ?? FlutterSecureStore();
    late final SessionController session;
    final api = ApiClient(
      baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
      httpClient: httpClient,
      tokenProvider: () async => session.accessToken,
      onUnauthorized: () => session.handleUnauthorized(),
    );
    final auth = AuthRepository(api);
    session = SessionController(repository: auth, store: secureStore);
    return AppDependencies(
      api: api,
      store: secureStore,
      auth: auth,
      session: session,
      photoPicker: photoPicker ?? ImagePickerPhotoPicker(),
    );
  }

  final ApiClient api;
  final SecureStore store;
  final AuthRepository auth;
  final SessionController session;
  final PhotoPicker photoPicker;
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
