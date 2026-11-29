import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:safebus_mobile/core/media/image_validator.dart';

import '../../support/fakes.dart';

void main() {
  final pngBytes = Uint8List.fromList(
      [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00]);

  test('acepta JPEG y PNG por sus bytes iniciales', () {
    expect(validatePhoto(jpegBytes).contentType, 'image/jpeg');
    expect(validatePhoto(jpegBytes).filename, 'photo.jpg');
    expect(validatePhoto(pngBytes, filename: 'a.png').contentType, 'image/png');
  });

  test('rechaza vacío, otros formatos y más de 5 MB', () {
    expect(() => validatePhoto(Uint8List(0)),
        throwsA(isA<PhotoValidationException>()));
    expect(() => validatePhoto(Uint8List.fromList([0x47, 0x49, 0x46, 0x38])),
        throwsA(isA<PhotoValidationException>()));
    final big = Uint8List(maxPhotoBytes + 1)..setAll(0, jpegBytes);
    expect(
      () => validatePhoto(big),
      throwsA(isA<PhotoValidationException>()
          .having((e) => e.message, 'message', contains('5 MB'))),
    );
  });

  test('acepta exactamente 5 MB', () {
    final exact = Uint8List(maxPhotoBytes)..setAll(0, jpegBytes);
    expect(validatePhoto(exact).bytes.length, maxPhotoBytes);
  });
}
