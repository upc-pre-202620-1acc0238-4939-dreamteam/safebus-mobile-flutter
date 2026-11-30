import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import 'bus_safety_history.dart';

/// Acceso al historial de seguridad del bus del viaje activo.
class BusAlertsRepository {
  BusAlertsRepository(this._api);

  final ApiClient _api;

  /// `GET /api/v1/vehicles/{busId}/safety-history` (opcionalmente con shiftId).
  Future<BusSafetyHistory> history(int busId, {int? shiftId}) async {
    final response = await _api.getJson(
      '/api/v1/vehicles/$busId/safety-history',
      query: shiftId == null ? null : {'shiftId': '$shiftId'},
    );
    try {
      return BusSafetyHistory.fromApi(response.map);
    } on TypeError {
      throw ApiException.malformed();
    } on FormatException {
      throw ApiException.malformed();
    }
  }
}
