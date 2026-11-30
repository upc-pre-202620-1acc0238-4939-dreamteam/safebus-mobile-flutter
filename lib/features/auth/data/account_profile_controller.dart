import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../../core/network/api_exception.dart';
import 'passenger_profile_repository.dart';

enum AccountProfileStatus { idle, loading, ready, error }

/// DNI y foto de la cuenta con sesión activa. Viven solo en memoria: nada se
/// guarda en disco y todo se descarta al cerrar sesión o cambiar de cuenta.
class AccountProfileController extends ChangeNotifier {
  AccountProfileController({
    required PassengerProfileRepository repository,
    required String? Function() ownerId,
  })  : _repository = repository,
        _ownerId = ownerId;

  final PassengerProfileRepository _repository;
  final String? Function() _ownerId;

  AccountProfileStatus _status = AccountProfileStatus.idle;
  String? _dni;
  MemoryImage? _photo;
  String? _error;
  String? _stateOwner;
  int _epoch = 0;

  AccountProfileStatus get status => _status;
  String? get dni => _dni;
  ImageProvider? get photo => _photo;
  String? get error => _error;

  /// Carga los datos si todavía no se pidieron para la cuenta actual.
  Future<void> ensureLoaded() {
    if (_status != AccountProfileStatus.idle) return Future.value();
    return load();
  }

  Future<void> load() async {
    final owner = _ownerId();
    if (owner == null) return;
    _discardData();
    _stateOwner = owner;
    final epoch = ++_epoch;
    _status = AccountProfileStatus.loading;
    _error = null;
    notifyListeners();
    try {
      final results =
          await Future.wait<Object>([_repository.dni(), _repository.photo()]);
      if (!_isCurrent(owner, epoch)) return;
      _dni = results[0] as String;
      _photo = MemoryImage(results[1] as Uint8List);
      _status = AccountProfileStatus.ready;
    } on ApiException catch (e) {
      if (!_isCurrent(owner, epoch)) return;
      _fail(e.message);
    } on Object {
      if (!_isCurrent(owner, epoch)) return;
      _fail('No pudimos cargar los datos de tu cuenta.');
    }
    notifyListeners();
  }

  /// Oyente de la sesión: si cambió la cuenta (o se cerró la sesión) descarta
  /// los datos de la anterior y anula las respuestas que aún estén en camino.
  void onSessionChanged() {
    final owner = _stateOwner;
    if (owner == null || owner == _ownerId()) return;
    _discardData();
    _stateOwner = null;
    _status = AccountProfileStatus.idle;
    _error = null;
    _epoch++;
    notifyListeners();
  }

  bool _isCurrent(String owner, int epoch) =>
      _epoch == epoch && _ownerId() == owner;

  void _fail(String message) {
    _status = AccountProfileStatus.error;
    _error = message;
  }

  void _discardData() {
    final photo = _photo;
    if (photo != null) PaintingBinding.instance.imageCache.evict(photo);
    _photo = null;
    _dni = null;
  }
}
