import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import 'my_request.dart';

/// Acceso a las solicitudes de pánico de la cuenta autenticada.
class MyRequestsRepository {
  MyRequestsRepository(this._api);

  final ApiClient _api;

  /// `GET /api/v1/passenger-requests/mine` — más recientes primero.
  Future<List<MyRequest>> list() async {
    final response = await _api.getJson('/api/v1/passenger-requests/mine');
    try {
      final items = (response.map['items'] as List?) ?? const [];
      return items
          .map((e) => MyRequest.fromApi(e as Map<String, dynamic>))
          .toList();
    } on TypeError {
      throw ApiException.malformed();
    } on FormatException {
      throw ApiException.malformed();
    }
  }

  /// `GET /api/v1/passenger-requests/mine/{id}`.
  Future<MyRequest> getOne(String id) async {
    final response =
        await _api.getJson('/api/v1/passenger-requests/mine/$id');
    try {
      return MyRequest.fromApi(response.map);
    } on TypeError {
      throw ApiException.malformed();
    } on FormatException {
      throw ApiException.malformed();
    }
  }

  /// `GET /api/v1/passenger-requests/mine/{id}/photo` — evidencia (imagen).
  Future<ApiBytes> photo(String id) =>
      _api.getBytes('/api/v1/passenger-requests/mine/$id/photo');
}
