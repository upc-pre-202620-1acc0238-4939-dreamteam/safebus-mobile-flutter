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

abstract class PanicOutbox {
  Future<void> add(PanicDraft draft);

  /// Más antiguas primero.
  Future<List<OutboxEntry>> all();

  Future<void> remove(String id);
  Future<void> recordAttempt(String id);
  Future<void> markRejected(String id, String reason);
}

class MemoryPanicOutbox implements PanicOutbox {
  final Map<String, OutboxEntry> entries = {};

  @override
  Future<void> add(PanicDraft draft) async =>
      entries[draft.id] = OutboxEntry(draft: draft);

  @override
  Future<List<OutboxEntry>> all() async => entries.values.toList()
    ..sort((a, b) => a.draft.activatedAt.compareTo(b.draft.activatedAt));

  @override
  Future<void> remove(String id) async => entries.remove(id);

  @override
  Future<void> recordAttempt(String id) async {
    final entry = entries[id];
    if (entry != null) entries[id] = entry.copyWith(attempts: entry.attempts + 1);
  }

  @override
  Future<void> markRejected(String id, String reason) async {
    final entry = entries[id];
    if (entry != null) entries[id] = entry.copyWith(rejection: reason);
  }
}
