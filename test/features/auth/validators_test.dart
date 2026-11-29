import 'package:flutter_test/flutter_test.dart';
import 'package:safebus_mobile/features/auth/domain/validators.dart';

void main() {
  test('DNI: exactamente 8 dígitos', () {
    expect(AuthValidators.dni('12345678'), isNull);
    expect(AuthValidators.dni(''), isNotNull);
    expect(AuthValidators.dni('1234567'), isNotNull);
    expect(AuthValidators.dni('123456789'), isNotNull);
    expect(AuthValidators.dni('1234567a'), isNotNull);
  });

  test('contraseña nueva: 8 o más caracteres y máximo 72 bytes', () {
    expect(AuthValidators.newPassword('12345678'), isNull);
    expect(AuthValidators.newPassword('1234567'), isNotNull);
    expect(AuthValidators.newPassword(''), isNotNull);
    expect(AuthValidators.newPassword('a' * 73), isNotNull);
    expect(AuthValidators.newPassword('ñ' * 37), isNotNull);
    expect(AuthValidators.newPassword('ñ' * 36), isNull);
  });
}
