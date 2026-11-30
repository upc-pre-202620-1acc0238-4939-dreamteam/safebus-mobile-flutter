import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

/// Datos de la cuenta del pasajero autenticado. El servidor identifica la
/// cuenta solo por la sesión: no se envía ningún DNI ni identificador.
class PassengerProfileRepository {
  PassengerProfileRepository(this._api);

  final ApiClient _api;

  /// `GET /api/v1/passengers/me` — DNI de la cuenta.
  Future<String> dni() async {
    final response = await _api.getJson('/api/v1/passengers/me');
    final dni = response.map['dni'];
    if (dni is! String || dni.isEmpty) throw ApiException.malformed();
    return dni;
  }

  /// `GET /api/v1/passengers/me/photo` — foto de rostro registrada.
  Future<Uint8List> photo() async {
    final result = await _api.getBytes('/api/v1/passengers/me/photo');
    if (result.bytes.isEmpty) throw ApiException.malformed();
    return result.bytes;
  }
}
