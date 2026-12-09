class PosCalculator {
  static int calculateTax(int subtotal, int taxPercent) {
    if (subtotal < 0 || taxPercent < 0) return 0;
    return (subtotal * taxPercent / 100).round();
  }

  static int calculateTotal(int subtotal, int tax) {
    if (subtotal < 0 || tax < 0) return 0;
    return subtotal + tax;
  }

  static int calculateChange(int paid, int total) {
    if (paid < 0 || total < 0) return 0;
    final change = paid - total;
    return change < 0 ? 0 : change;
  }
}
