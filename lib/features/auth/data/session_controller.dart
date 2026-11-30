import 'package:flutter/foundation.dart';

import '../../../core/media/image_validator.dart';
import '../../../core/storage/secure_store.dart';
import '../domain/session.dart';
import 'auth_repository.dart';

enum SessionStatus {
  restoring,

  /// No se pudo leer el almacenamiento seguro: la sesión guardada se conserva
  /// y el usuario elige reintentar o ir al login.
  restoreFailed,
  unauthenticated,
  authenticated,
}

typedef SessionHook = Future<void> Function();

const String sessionStorageKey = 'safebus.session';

/// La cuenta se creó pero el inicio de sesión automático falló.
class RegistrationCompletedException implements Exception {
  const RegistrationCompletedException();

  String get message => 'Tu cuenta se creó, pero no pudimos iniciar sesión '
      'automáticamente. Inicia sesión con tu DNI y contraseña.';

  @override
  String toString() => 'RegistrationCompletedException';
}

class SessionController extends ChangeNotifier {
  SessionController({
    required AuthRepository repository,
    required SecureStore store,
    DateTime Function()? now,
    Duration storageTimeout = const Duration(seconds: 10),
  })  : _repository = repository,
        _store = store,
        _now = now ?? DateTime.now,
        _storageTimeout = storageTimeout;

  final AuthRepository _repository;
  final SecureStore _store;
  final DateTime Function() _now;
  final Duration _storageTimeout;
  final List<SessionHook> _beforeSignOut = [];
  final List<SessionHook> _afterSignIn = [];

  bool _signingOut = false;
  bool _restoring = false;
  SessionStatus _status = SessionStatus.restoring;
  Session? _session;
  String? _notice;

  SessionStatus get status => _status;
  String? get accessToken => _session?.accessToken;

  /// Identificador estable de la cuenta con sesión activa (claim `sub`).
  String? get userId => _session?.userId;

  /// Aviso para mostrar en el login (p. ej. sesión expirada). Se consume una
  /// vez con [clearNotice].
  String? get notice => _notice;

  /// Se ejecuta antes de borrar credenciales al cerrar sesión (terminar o
  /// encolar el viaje activo, detener GPS). Los errores se ignoran.
  void addBeforeSignOutHook(SessionHook hook) => _beforeSignOut.add(hook);

  /// Se ejecuta tras iniciar o restaurar sesión (reintentos pendientes).
  void addAfterSignInHook(SessionHook hook) => _afterSignIn.add(hook);

  /// Recupera la sesión guardada. Solo borra credenciales si están corruptas,
  /// son de otro rol o ya expiraron; un fallo de lectura las conserva y deja
  /// el estado en [SessionStatus.restoreFailed] para reintentar.
  Future<void> restore() async {
    if (_restoring) return;
    _restoring = true;
    try {
      if (_status != SessionStatus.restoring) {
        _status = SessionStatus.restoring;
        notifyListeners();
      }
      final String? raw;
      try {
        raw = await _store.read(sessionStorageKey).timeout(_storageTimeout);
      } on Object {
        _status = SessionStatus.restoreFailed;
        notifyListeners();
        return;
      }
      if (raw == null) {
        _setUnauthenticated();
        return;
      }
      final Session stored;
      try {
        stored = Session.decode(raw);
      } on Object {
        await _deleteStoredSession();
        _setUnauthenticated();
        return;
      }
      final expired = stored.isExpiredAt(_now());
      if (stored.role != AuthRepository.passengerRole || expired) {
        await _deleteStoredSession();
        _setUnauthenticated(
          notice: expired ? 'Tu sesión expiró. Inicia sesión nuevamente.' : null,
        );
        return;
      }
      _session = stored;
      _status = SessionStatus.authenticated;
      notifyListeners();
    } finally {
      _restoring = false;
    }
    await _runHooks(_afterSignIn);
  }

  /// Desde la pantalla de error de restauración: ir al login sin borrar nada.
  void continueToLogin() {
    if (_status != SessionStatus.restoreFailed) return;
    _setUnauthenticated();
  }

  Future<void> signIn({required String dni, required String password}) async {
    final session = await _repository.signIn(loginId: dni, password: password);
    await _store.write(sessionStorageKey, session.encode());
    _session = session;
    _notice = null;
    _status = SessionStatus.authenticated;
    notifyListeners();
    await _runHooks(_afterSignIn);
  }

  /// Crea la cuenta y entra directamente con las mismas credenciales.
  Future<void> register({
    required String dni,
    required String password,
    required PickedPhoto facePhoto,
  }) async {
    await _repository.register(
        dni: dni, password: password, facePhoto: facePhoto);
    try {
      await signIn(dni: dni, password: password);
    } on Object {
      throw const RegistrationCompletedException();
    }
  }

  Future<void> signOut() async {
    _signingOut = true;
    try {
      await _runHooks(_beforeSignOut);
      try {
        await _repository.signOut();
      } on Object {
        // El JWT es sin estado: igual se borran las credenciales locales.
      }
      await _store.delete(sessionStorageKey);
      _setUnauthenticated();
    } finally {
      _signingOut = false;
    }
  }

  /// Llamado por el cliente HTTP cuando una petición autenticada recibe 401.
  /// Si [usedToken] ya no es el de la sesión vigente (la petición era de otra
  /// cuenta), se ignora para no cerrar la sesión actual.
  Future<void> handleUnauthorized({String? usedToken}) async {
    if (_status != SessionStatus.authenticated || _signingOut) return;
    if (usedToken != null && usedToken != _session?.accessToken) return;
    await _deleteStoredSession();
    _setUnauthenticated(notice: 'Tu sesión expiró. Inicia sesión nuevamente.');
  }

  void clearNotice() => _notice = null;

  /// Si el borrado falla, la sesión local igual se descarta: la siguiente
  /// apertura vuelve a intentarlo.
  Future<void> _deleteStoredSession() async {
    try {
      await _store.delete(sessionStorageKey);
    } on Object {
      // Ignorado a propósito.
    }
  }

  void _setUnauthenticated({String? notice}) {
    _session = null;
    _notice = notice;
    _status = SessionStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> _runHooks(List<SessionHook> hooks) async {
    for (final hook in List.of(hooks)) {
      try {
        await hook();
      } on Object {
        // Un gancho que falla no debe bloquear la sesión.
      }
    }
  }
}
