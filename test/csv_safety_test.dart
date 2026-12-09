import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_pos/core/utils/csv_safety.dart';

void main() {
  test('quotes ordinary text and escapes quotes', () {
    expect(csvCell('Beras'), '"Beras"');
    expect(csvCell('a"b'), '"a""b"');
    expect(csvCell(null), '""');
    expect(csvCell(''), '""');
  });

  test('leaves numbers untouched', () {
    expect(csvCell(10), '"10"');
    expect(csvCell(-5), '"-5"');
    expect(csvCell(12.5), '"12.5"');
  });

  test('neutralizes spreadsheet formulas in text', () {
    for (final value in [
      '=1+1',
      '+SUM(A1)',
      '-2+3',
      '@cmd',
      '\t=1+1',
      '\r=1+1',
      ' =1+1',
      '   @cmd',
    ]) {
      expect(
        csvCell(value),
        startsWith("\"'"),
        reason: 'formula prefix should be escaped: $value',
      );
    }
  });

  test('does not change harmless text with spaces or hyphens', () {
    expect(csvCell('Beras 5 kg'), '"Beras 5 kg"');
    expect(csvCell('Susu-UHT'), '"Susu-UHT"');
    expect(csvCell('2 = 2'), '"2 = 2"');
  });
}
