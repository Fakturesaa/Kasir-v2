import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pos/core/utils/pos_calculator.dart';

void main() {
  test('tax calculation is based on subtotal', () {
    expect(PosCalculator.calculateTax(100000, 11), 11000);
  });

  test('total includes subtotal and tax', () {
    expect(PosCalculator.calculateTotal(100000, 11000), 111000);
  });

  test('change never becomes negative', () {
    expect(PosCalculator.calculateChange(100000, 111000), 0);
    expect(PosCalculator.calculateChange(120000, 111000), 9000);
  });
}
