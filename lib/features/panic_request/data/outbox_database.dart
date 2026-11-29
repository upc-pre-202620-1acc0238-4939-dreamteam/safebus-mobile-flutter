import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../../core/media/image_validator.dart';
import '../domain/panic_request.dart';
import 'panic_outbox.dart';

part 'outbox_database.g.dart';

class OutboxRequests extends Table {
  TextColumn get id => text()();
  IntColumn get journeyId => integer()();
  TextColumn get message => text()();

  /// ISO-8601 en UTC con milisegundos: se guarda como texto para que cada
  /// reintento envíe exactamente el mismo valor.
  TextColumn get activatedAt => text()();
  BlobColumn get photoBytes => blob()();
  TextColumn get photoContentType => text()();
  TextColumn get photoFilename => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get rejection => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [OutboxRequests])
class OutboxDatabase extends _$OutboxDatabase implements PanicOutbox {
  OutboxDatabase(super.executor);

  /// Base de datos local de la app (se abre al primer uso).
  factory OutboxDatabase.open() =>
      OutboxDatabase(driftDatabase(name: 'safebus_outbox'));

  @override
  int get schemaVersion => 1;

  @override
  Future<void> add(PanicDraft draft) =>
      into(outboxRequests).insertOnConflictUpdate(OutboxRequestsCompanion.insert(
        id: draft.id,
        journeyId: draft.journeyId,
        message: draft.message,
        activatedAt: draft.activatedAt.toUtc().toIso8601String(),
        photoBytes: draft.photo.bytes,
        photoContentType: draft.photo.contentType,
        photoFilename: draft.photo.filename,
      ));

  @override
  Future<List<OutboxEntry>> all() async {
    final rows = await (select(outboxRequests)
          ..orderBy([(t) => OrderingTerm.asc(t.activatedAt)]))
        .get();
    return rows.map(_toEntry).toList();
  }

  @override
  Future<void> remove(String id) =>
      (delete(outboxRequests)..where((t) => t.id.equals(id))).go();

  @override
  Future<void> recordAttempt(String id) => customUpdate(
        'UPDATE outbox_requests SET attempts = attempts + 1 WHERE id = ?',
        variables: [Variable.withString(id)],
        updates: {outboxRequests},
      );

  @override
  Future<void> markRejected(String id, String reason) =>
      (update(outboxRequests)..where((t) => t.id.equals(id)))
          .write(OutboxRequestsCompanion(rejection: Value(reason)));

  OutboxEntry _toEntry(OutboxRequest row) => OutboxEntry(
        draft: PanicDraft(
          id: row.id,
          journeyId: row.journeyId,
          message: row.message,
          photo: PickedPhoto(
            bytes: Uint8List.fromList(row.photoBytes),
            contentType: row.photoContentType,
            filename: row.photoFilename,
          ),
          activatedAt: DateTime.parse(row.activatedAt),
        ),
        attempts: row.attempts,
        rejection: row.rejection,
      );
}
