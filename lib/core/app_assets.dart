import 'package:flutter/services.dart';

/// Carga la foto de prueba incluida en la app (se envía como evidencia/rostro
/// en el prototipo, en lugar de abrir la cámara).
Future<List<int>> loadPlaceholderPhoto() async {
  final data = await rootBundle.load('assets/placeholder_photo.jpg');
  return data.buffer.asUint8List();
}
