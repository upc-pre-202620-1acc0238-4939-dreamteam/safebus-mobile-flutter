import 'package:flutter_test/flutter_test.dart';
import 'package:safebus_mobile/features/panic_request/domain/panic_request.dart';

void main() {
  group('validatePanicMessage', () {
    test('rechaza vacío y solo espacios', () {
      expect(validatePanicMessage(null), isNotNull);
      expect(validatePanicMessage('   '), isNotNull);
    });

    test('acepta 1 y 500 caracteres tras recortar', () {
      expect(validatePanicMessage('a'), isNull);
      expect(validatePanicMessage('  ${'a' * 500}  '), isNull);
    });

    test('rechaza más de 500 caracteres', () {
      expect(validatePanicMessage('a' * 501), isNotNull);
    });

    test('cuenta puntos de código, no unidades UTF-16', () {
      expect(validatePanicMessage('😀' * 500), isNull);
      expect(validatePanicMessage('😀' * 501), isNotNull);
    });
  });

  group('PanicRequestResult', () {
    test('COUNTED con grupo y contribuyentes', () {
      final r = PanicRequestResult.fromApi({
        'requestId': 'r1',
        'status': 'COUNTED',
        'receivedAt': '2026-11-28T14:00:00Z',
        'groupStatus': 'COLLECTING',
        'contributorCount': 2,
      });
      expect(r.isLate, isFalse);
      expect(r.groupLabel, contains('Reuniendo'));
      expect(r.contributorLabel, '2 de 3 pasajeros');
    });

    test('LATE con campos de grupo nulos', () {
      final r = PanicRequestResult.fromApi({
        'requestId': 'r1',
        'status': 'LATE',
        'receivedAt': '2026-11-28T14:00:00Z',
        'groupStatus': null,
        'contributorCount': null,
      });
      expect(r.isLate, isTrue);
      expect(r.groupLabel, isNull);
      expect(r.contributorLabel, isNull);
      expect(r.statusLabel, contains('fuera de tiempo'));
    });

    test('un estado de grupo desconocido se muestra tal cual', () {
      final r = PanicRequestResult.fromApi({
        'requestId': 'r1',
        'status': 'ATTACHED',
        'receivedAt': '2026-11-28T14:00:00Z',
        'groupStatus': 'NEW_STATE',
        'contributorCount': 3,
      });
      expect(r.groupLabel, 'NEW_STATE');
    });
  });
}
