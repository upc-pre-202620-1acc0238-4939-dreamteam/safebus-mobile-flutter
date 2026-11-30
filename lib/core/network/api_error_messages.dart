const Map<String, String> _messagesByCode = {
  // Auth / registro
  'INVALID_CREDENTIALS': 'DNI o contraseña incorrectos.',
  'DNI_ALREADY_REGISTERED': 'Ya existe una cuenta con este DNI.',
  'LOGIN_ID_TAKEN': 'Ya existe una cuenta con este DNI.',
  'INVALID_DNI': 'El DNI debe tener exactamente 8 dígitos.',
  'PASSWORD_REQUIRED': 'Ingresa una contraseña.',
  'PASSWORD_TOO_SHORT': 'La contraseña debe tener al menos 8 caracteres.',
  'PASSWORD_TOO_LONG': 'La contraseña es demasiado larga.',
  'TERMS_NOT_ACCEPTED': 'Debes aceptar los términos y condiciones.',
  'TERMS_VERSION_INVALID':
      'La versión de los términos cambió. Actualiza la aplicación.',
  'FACE_PHOTO_REQUIRED': 'Falta la foto de rostro.',
  'FACE_PHOTO_INVALID':
      'La foto de rostro no es válida. Usa una imagen JPEG o PNG.',
  'FACE_PHOTO_TOO_LARGE': 'La foto de rostro supera los 5 MB.',
  'VALIDATION_FAILED': 'Revisa los datos ingresados.',
  // Viaje
  'BUS_QR_INVALID': 'El código QR no corresponde a una unidad válida.',
  'BUS_NOT_IN_SERVICE': 'Esta unidad no tiene un servicio activo ahora.',
  'ACTIVE_JOURNEY_EXISTS':
      'Ya tienes un viaje activo en otra unidad. Termínalo antes de iniciar '
          'uno nuevo.',
  'JOURNEY_ACCESS_DENIED': 'No encontramos este viaje en tu cuenta.',
  'INVALID_END_REASON': 'El motivo de fin de viaje no es válido.',
  'INVALID_END_TIME': 'La hora de fin de viaje no es válida.',
  'INVALID_END_SUMMARY': 'El resumen del fin de viaje no es válido.',
  // Ubicación del bus
  'LOCATION_UNAVAILABLE': 'Aún no hay una posición registrada para la unidad.',
  'BUS_ACCESS_DENIED': 'No tienes acceso a esta unidad.',
  // Solicitud de pánico
  'REQUEST_ID_REUSED': 'Esta solicitud ya fue registrada con otros datos.',
  'DUPLICATE_CONTRIBUTION': 'Ya enviaste una solicitud para este incidente.',
  'INVALID_REQUEST': 'La solicitud no es válida.',
  'INVALID_REQUEST_ID': 'El identificador de la solicitud no es válido.',
  'MESSAGE_REQUIRED': 'Escribe un mensaje describiendo el incidente.',
  'MESSAGE_TOO_LONG': 'El mensaje supera los 500 caracteres.',
  'EVIDENCE_PHOTO_REQUIRED': 'Falta la foto del incidente.',
  'EVIDENCE_PHOTO_INVALID':
      'La foto del incidente no es válida. Usa una imagen JPEG o PNG.',
  'EVIDENCE_PHOTO_TOO_LARGE': 'La foto del incidente supera los 5 MB.',
  'INVALID_ACTIVATION_TIME': 'La hora de la solicitud no es válida.',
  'ACTIVATION_AFTER_JOURNEY_END':
      'La solicitud es posterior al fin de tu viaje.',
  'BUS_NOT_FOUND': 'No encontramos la unidad de este viaje.',
  'UPLOAD_TOO_LARGE': 'El archivo enviado es demasiado grande.',
  'EVIDENCE_NOT_FOUND': 'No encontramos la evidencia solicitada.',
  'EVIDENCE_ACCESS_DENIED': 'No tienes acceso a esta evidencia.',
};

/// Traduce un error del backend (código de negocio y/o estado HTTP) a un
/// mensaje en español. El código tiene prioridad sobre el estado HTTP.
String messageForError({required int statusCode, String? code}) {
  final byCode = code == null ? null : _messagesByCode[code];
  if (byCode != null) return byCode;
  switch (statusCode) {
    case 401:
      return 'Tu sesión expiró. Inicia sesión nuevamente.';
    case 403:
      return 'No tienes permiso para realizar esta acción.';
    case 404:
      return 'No encontramos lo que buscabas.';
    case 409:
      return 'La operación entra en conflicto con el estado actual.';
    case 413:
      return 'El archivo enviado es demasiado grande.';
    case 422:
      return 'Revisa los datos ingresados.';
    case 429:
      return 'Demasiados intentos. Espera un momento e inténtalo de nuevo.';
  }
  if (statusCode >= 500) {
    return 'El servidor tuvo un problema. Inténtalo de nuevo en unos '
        'minutos.';
  }
  return 'No pudimos completar la operación (código $statusCode).';
}
