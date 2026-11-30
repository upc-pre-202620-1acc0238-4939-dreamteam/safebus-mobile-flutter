import 'package:image_picker/image_picker.dart';

import 'image_validator.dart';

enum PhotoSource { camera, gallery }

abstract class PhotoPicker {
  /// Devuelve la foto validada o `null` si el usuario canceló.
  /// Lanza [PhotoValidationException] si no cumple JPEG/PNG y 5 MB.
  Future<PickedPhoto?> pick(PhotoSource source, {bool frontCamera = false});
}

class ImagePickerPhotoPicker implements PhotoPicker {
  ImagePickerPhotoPicker([ImagePicker? picker])
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedPhoto?> pick(PhotoSource source,
      {bool frontCamera = false}) async {
    final file = await _picker.pickImage(
      source: source == PhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      preferredCameraDevice:
          frontCamera ? CameraDevice.front : CameraDevice.rear,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 85,
    );
    if (file == null) return null;
    return validatePhoto(await file.readAsBytes(), filename: file.name);
  }
}
