import 'dart:typed_data';

const int maxPhotoBytes = 5 * 1024 * 1024;

class PickedPhoto {
  const PickedPhoto({
    required this.bytes,
    required this.contentType,
    required this.filename,
  });

  final Uint8List bytes;
  final String contentType;
  final String filename;
}

class PhotoValidationException implements Exception {
  const PhotoValidationException(this.message);

  final String message;

  @override
  String toString() => 'PhotoValidationException';
}

/// Valida lo mismo que el backend: JPEG o PNG (por bytes iniciales) y
/// máximo 5 MB.
PickedPhoto validatePhoto(Uint8List bytes, {String? filename}) {
  if (bytes.isEmpty) {
    throw const PhotoValidationException('La imagen está vacía.');
  }
  if (bytes.length > maxPhotoBytes) {
    throw const PhotoValidationException('La foto supera los 5 MB.');
  }
  final String type;
  final String extension;
  if (_startsWith(bytes, const [0xFF, 0xD8, 0xFF])) {
    type = 'image/jpeg';
    extension = 'jpg';
  } else if (_startsWith(
      bytes, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    type = 'image/png';
    extension = 'png';
  } else {
    throw const PhotoValidationException(
        'La foto debe ser una imagen JPEG o PNG.');
  }
  return PickedPhoto(
    bytes: bytes,
    contentType: type,
    filename: filename ?? 'photo.$extension',
  );
}

bool _startsWith(Uint8List bytes, List<int> magic) {
  if (bytes.length < magic.length) return false;
  for (var i = 0; i < magic.length; i++) {
    if (bytes[i] != magic[i]) return false;
  }
  return true;
}
