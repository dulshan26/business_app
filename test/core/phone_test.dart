import 'package:flutter_test/flutter_test.dart';
import 'package:own/core/phone.dart';

void main() {
  test('normalPhone accepts the ways people write a number', () {
    for (final entered in [
      '0771234567',
      '+94771234567',
      '94771234567',
      '077 123 4567',
      '077-1234567',
    ]) {
      expect(normalPhone(entered), '0771234567', reason: entered);
    }
    for (final entered in ['', '77123456', '07712345678', '+1771234567']) {
      expect(normalPhone(entered), isNull, reason: entered);
    }
  });
}
