import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safebus_mobile/core/media/image_validator.dart';
import 'package:safebus_mobile/features/panic_request/data/outbox_database.dart';
import 'package:safebus_mobile/features/panic_request/domain/panic_request.dart';

import '../../support/fakes.dart';

PanicDraft draft(String id, DateTime at) => PanicDraft(
      id: id,
      journeyId: 41,
      message: 'Hay una pelea',
      photo: validatePhoto(jpegBytes),
      activatedAt: at,
    );

void main() {
  late OutboxDatabase db;

  setUp(() => db = OutboxDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('conserva id, mensaje, foto y activatedAt exactos', () async {
    final at = DateTime.utc(2026, 11, 28, 14, 0, 0, 123);
    await db.add(draft('r1', at));

    final entry = (await db.all()).single;
    expect(entry.id, 'r1');
    expect(entry.draft.journeyId, 41);
    expect(entry.draft.message, 'Hay una pelea');
    expect(entry.draft.photo.bytes, jpegBytes);
    expect(entry.draft.photo.contentType, 'image/jpeg');
    expect(entry.draft.activatedAt.toUtc().toIso8601String(),
        '2026-11-28T14:00:00.123Z');
    expect(entry.attempts, 0);
    expect(entry.isRejected, isFalse);
  });

  test('ordena de la más antigua a la más reciente', () async {
    await db.add(draft('nueva', DateTime.utc(2026, 11, 28, 15)));
    await db.add(draft('vieja', DateTime.utc(2026, 11, 28, 14)));
    expect((await db.all()).map((e) => e.id), ['vieja', 'nueva']);
  });

  test('cuenta intentos, marca rechazo y elimina', () async {
    await db.add(draft('r1', DateTime.utc(2026, 11, 28, 14)));
    await db.recordAttempt('r1');
    await db.recordAttempt('r1');
    await db.markRejected('r1', 'No se pudo');

    final entry = (await db.all()).single;
    expect(entry.attempts, 2);
    expect(entry.rejection, 'No se pudo');

    await db.remove('r1');
    expect(await db.all(), isEmpty);
  });

  test('guardar dos veces el mismo id no duplica', () async {
    final at = DateTime.utc(2026, 11, 28, 14);
    await db.add(draft('r1', at));
    await db.add(draft('r1', at));
    expect(await db.all(), hasLength(1));
  });
}
