import 'package:flutter_test/flutter_test.dart';
import 'package:medical_app/core/phone.dart';

void main() {
  group('normalizeEgyptianMobile (same rules as the server)', () {
    const valid = {
      '01012345678': '+201012345678',
      '011 2345 6789': '+201123456789',
      '0122-345-6789': '+201223456789',
      '+201512345678': '+201512345678',
      '00201012345678': '+201012345678',
      '201012345678': '+201012345678',
      '1012345678': '+201012345678',
      '٠١٠١٢٣٤٥٦٧٨': '+201012345678',
    };
    valid.forEach((input, expected) {
      test('accepts $input', () => expect(normalizeEgyptianMobile(input), expected));
    });

    for (final input in ['0101234567', '010123456789', '01312345678', '0212345678', '+966501234567', 'abc', '']) {
      test('rejects "$input"', () => expect(normalizeEgyptianMobile(input), isNull));
    }
  });

  test('formats for display', () {
    expect(formatLocalPhone('+201012345678'), '010 1234 5678');
  });
}
