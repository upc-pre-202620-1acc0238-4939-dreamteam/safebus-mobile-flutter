import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/active_journey.dart';

class JourneyRepository {
  JourneyRepository(this._api);

  final ApiClient _api;

  /// `POST /api/v1/journeys`: 201 si es nuevo, 200 si ya había un viaje activo
  /// en la misma unidad (mismo cuerpo).
  Future<ActiveJourney> start(String busQrCode) async {
    final response =
        await _api.postJson('/api/v1/journeys', body: {'busQrCode': busQrCode});
    try {
      return ActiveJourney.fromApi(response.map);
    } on FormatException {
      throw ApiException.malformed();
    } on TypeError {
      throw ApiException.malformed();
    }
  }

  /// `POST /api/v1/journeys/{id}/end`. [endedAt] solo se envía cuando se
  /// reintenta un fin que quedó pendiente o en el fin automático, para
  /// conservar la hora original. [summary] solo es válido con
  /// `AUTOMATIC_SEPARATION`.
  Future<void> end(
    int journeyId,
    JourneyEndReason reason, {
    DateTime? endedAt,
    SeparationSummary? summary,
  }) async {
    await _api.postJson('/api/v1/journeys/$journeyId/end', body: {
      'reason': reason.wire,
      if (endedAt != null) 'endedAt': endedAt.toUtc().toIso8601String(),
      if (summary != null)
        'summary': {
          'separationDistanceMeters': summary.distanceMeters,
          'separationDurationSeconds': summary.durationSeconds,
        },
    });
  }
}
