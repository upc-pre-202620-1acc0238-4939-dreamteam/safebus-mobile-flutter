import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/location/geo.dart';

class BusLocationRepository {
  BusLocationRepository(this._api);

  final ApiClient _api;

  /// `GET /api/v1/vehicles/{busId}/location`. Devuelve `null` si la unidad
  /// aún no tiene posición (404 `LOCATION_UNAVAILABLE`).
  Future<GeoSample?> fetch(int busId) async {
    final ApiResponse response;
    try {
      response = await _api.getJson('/api/v1/vehicles/$busId/location');
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
    try {
      final json = response.map;
      return GeoSample(
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        accuracyMeters: (json['accuracyMeters'] as num).toDouble(),
        capturedAt: DateTime.parse(json['capturedAt'] as String),
      );
    } on TypeError {
      throw ApiException.malformed();
    } on FormatException {
      throw ApiException.malformed();
    }
  }
}
