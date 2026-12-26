import 'package:calorie/core/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('raqam va sana', () {
    expect(formatKcal(2199.6), '2\u00A0200');
    expect(formatKcal(0), '0');
    expect(formatGrams(80.46), '80,5 g');
    expect(formatGrams(13), '13 g');
    expect(formatDate(DateTime.parse('2026-12-17')), '17 dekabr, Pay');
    expect(formatClock(const Duration(seconds: 65)), '1:05');
  });

  test("birdan kichik manfiy son minusini yo'qotmaydi", () {
    expect(formatSigned(-0.5), '-0,5');
    expect(formatSigned(0.5), '+0,5');
    expect(formatSigned(-0.01), '0');
  });
}
