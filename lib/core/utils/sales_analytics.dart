import '../database/app_database.dart';

/// Calculates realized gross profit after product and transaction discounts.
int calculateSalesGrossProfit(
  Iterable<Transaction> transactions,
  Iterable<TransactionItem> transactionItems,
) {
  final itemsByTransaction = <int, List<TransactionItem>>{};
  for (final item in transactionItems) {
    itemsByTransaction.putIfAbsent(item.transactionId, () => []).add(item);
  }

  var profit = 0;
  for (final transaction in transactions) {
    if (transaction.status == 'REFUND') continue;
    final items =
        itemsByTransaction[transaction.id] ?? const <TransactionItem>[];
    final remainingDiscount =
        (transaction.discount -
                items.fold<int>(0, (sum, item) => sum + item.discountAmount))
            .clamp(0, transaction.subtotal);
    final eligibleSales = items.fold<int>(
      0,
      (sum, item) => sum + item.lineTotal,
    );
    var allocated = 0;
    for (var index = 0; index < items.length; index++) {
      final item = items[index];
      final share = index == items.length - 1 || eligibleSales == 0
          ? remainingDiscount - allocated
          : (remainingDiscount * item.lineTotal / eligibleSales).floor();
      allocated += share;
      profit += item.lineTotal - share - item.costPrice * item.quantity;
    }
  }
  return profit;
}
