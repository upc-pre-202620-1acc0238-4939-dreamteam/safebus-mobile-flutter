import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/panic_request.dart';

class PanicRequestRepository {
  PanicRequestRepository(this._api);

  final ApiClient _api;

  /// `POST /api/v1/passenger-requests` (multipart). Idempotente por `id`:
  /// 201 si es nueva, 200 si es un reintento de una ya registrada.
  Future<PanicRequestResult> send(PanicDraft draft) async {
    final response = await _api.postMultipart(
      '/api/v1/passenger-requests',
      fields: {
        'id': draft.id,
        'journeyId': draft.journeyId.toString(),
        'message': draft.message,
        'activatedAt': draft.activatedAt.toUtc().toIso8601String(),
      },
      files: [
        ApiFile(
          field: 'photo',
          bytes: draft.photo.bytes,
          filename: draft.photo.filename,
          contentType: draft.photo.contentType,
        ),
      ],
    );
    try {
      return PanicRequestResult.fromApi(response.map);
    } on TypeError {
      throw ApiException.malformed();
    } on FormatException {
      throw ApiException.malformed();
    }
  }
}
