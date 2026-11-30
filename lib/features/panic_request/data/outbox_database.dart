import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../../core/media/image_validator.dart';
import '../domain/panic_request.dart';
import 'panic_outbox.dart';

part 'outbox_database.g.dart';

class OutboxRequests extends Table {
  TextColumn get id => text()();

  /// Id estable de la cuenta (claim `sub` del JWT). Nulo en filas de la
  /// versión 1: no se listan ni se envían.
  TextColumn get ownerId => text().nullable()();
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
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(outboxRequests, outboxRequests.ownerId);
          }
        },
      );

  @override
  Future<void> add(String ownerId, PanicDraft draft) =>
      into(outboxRequests).insert(
        OutboxRequestsCompanion.insert(
          id: draft.id,
          ownerId: Value(ownerId),
          journeyId: draft.journeyId,
          message: draft.message,
          activatedAt: draft.activatedAt.toUtc().toIso8601String(),
          photoBytes: draft.photo.bytes,
          photoContentType: draft.photo.contentType,
          photoFilename: draft.photo.filename,
        ),
        onConflict: DoUpdate(
          (old) => OutboxRequestsCompanion.custom(
            journeyId: Variable.withInt(draft.journeyId),
            message: Variable.withString(draft.message),
            activatedAt: Variable.withString(
                draft.activatedAt.toUtc().toIso8601String()),
            photoBytes: Variable.withBlob(draft.photo.bytes),
            photoContentType: Variable.withString(draft.photo.contentType),
            photoFilename: Variable.withString(draft.photo.filename),
          ),
          where: (old) => old.ownerId.equals(ownerId),
        ),
      );

  @override
  Future<List<OutboxEntry>> all(String ownerId) async {
    final rows = await (select(outboxRequests)
          ..where((t) => t.ownerId.equals(ownerId))
          ..orderBy([(t) => OrderingTerm.asc(t.activatedAt)]))
        .get();
    return rows.map(_toEntry).toList();
  }

  @override
  Future<void> remove(String ownerId, String id) => (delete(outboxRequests)
        ..where((t) => t.id.equals(id) & t.ownerId.equals(ownerId)))
      .go();

  @override
  Future<void> recordAttempt(String ownerId, String id) => customUpdate(
        'UPDATE outbox_requests SET attempts = attempts + 1 '
        'WHERE id = ? AND owner_id = ?',
        variables: [Variable.withString(id), Variable.withString(ownerId)],
        updates: {outboxRequests},
      );

  @override
  Future<void> markRejected(String ownerId, String id, String reason) =>
      (update(outboxRequests)
            ..where((t) => t.id.equals(id) & t.ownerId.equals(ownerId)))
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
