import 'package:dialoo/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mobile', () {
    expect(Validators.mobile('9876543210'), isNull);
    expect(Validators.mobile('+91 98765 43210'), isNull);
    expect(Validators.mobile('1234567890'), isNotNull);
    expect(Validators.mobile('98765'), isNotNull);
  });
  test('otp / start code / password / pincode', () {
    expect(Validators.otp('123456'), isNull);
    expect(Validators.otp('12345'), isNotNull);
    expect(Validators.startCode('1234'), isNull);
    expect(Validators.startCode('12a4'), isNotNull);
    expect(Validators.password('short'), isNotNull);
    expect(Validators.password('longenough1'), isNull);
    expect(Validators.pincodeOptional(''), isNull);
    expect(Validators.pincodeOptional('244001'), isNull);
    expect(Validators.pincodeOptional('044001'), isNotNull);
  });
}
