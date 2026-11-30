import '../domain/panic_request.dart';

/// Solicitud guardada localmente a la espera de enviarse. Si [rejection] no es
/// nulo, el backend la rechazó y ya no se reintenta.
class OutboxEntry {
  const OutboxEntry({
    required this.draft,
    this.attempts = 0,
    this.rejection,
  });

  final PanicDraft draft;
  final int attempts;
  final String? rejection;

  String get id => draft.id;
  bool get isRejected => rejection != null;

  OutboxEntry copyWith({int? attempts, String? rejection}) => OutboxEntry(
        draft: draft,
        attempts: attempts ?? this.attempts,
        rejection: rejection ?? this.rejection,
      );
}

/// Cola local de solicitudes. Cada una pertenece a una cuenta ([ownerId], el
/// id estable del usuario) y solo se lista, modifica o borra para ese dueño.
abstract class PanicOutbox {
  Future<void> add(String ownerId, PanicDraft draft);

  /// Más antiguas primero.
  Future<List<OutboxEntry>> all(String ownerId);

  Future<void> remove(String ownerId, String id);
  Future<void> recordAttempt(String ownerId, String id);
  Future<void> markRejected(String ownerId, String id, String reason);
}

class MemoryPanicOutbox implements PanicOutbox {
  /// Entradas por id, con su dueño (`null` simula filas anteriores a la
  /// versión con dueño).
  final Map<String, OutboxEntry> entries = {};
  final Map<String, String?> owners = {};

  /// Inserta una fila sin dueño, como las de la versión anterior.
  void addLegacy(PanicDraft draft) {
    entries[draft.id] = OutboxEntry(draft: draft);
    owners[draft.id] = null;
  }

  bool _owns(String ownerId, String id) =>
      entries.containsKey(id) && owners[id] == ownerId;

  @override
  Future<void> add(String ownerId, PanicDraft draft) async {
    if (entries.containsKey(draft.id) && owners[draft.id] != ownerId) return;
    entries[draft.id] = OutboxEntry(draft: draft);
    owners[draft.id] = ownerId;
  }

  @override
  Future<List<OutboxEntry>> all(String ownerId) async =>
      entries.values.where((e) => owners[e.id] == ownerId).toList()
        ..sort((a, b) => a.draft.activatedAt.compareTo(b.draft.activatedAt));

  @override
  Future<void> remove(String ownerId, String id) async {
    if (!_owns(ownerId, id)) return;
    entries.remove(id);
    owners.remove(id);
  }

  @override
  Future<void> recordAttempt(String ownerId, String id) async {
    if (!_owns(ownerId, id)) return;
    final entry = entries[id]!;
    entries[id] = entry.copyWith(attempts: entry.attempts + 1);
  }

  @override
  Future<void> markRejected(String ownerId, String id, String reason) async {
    if (!_owns(ownerId, id)) return;
    entries[id] = entries[id]!.copyWith(rejection: reason);
  }
}
