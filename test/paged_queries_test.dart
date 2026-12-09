import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_pos/core/database/app_database.dart';

Future<void> _insertExpense(
  AppDatabase db, {
  required String category,
  required String description,
  required int amount,
  required DateTime createdAt,
  String note = '',
}) {
  return db
      .into(db.expenses)
      .insert(
        ExpensesCompanion.insert(
          category: category,
          description: description,
          amount: amount,
          note: Value(note),
          createdAt: Value(createdAt),
        ),
      );
}

Future<int> _insertTransaction(
  AppDatabase db, {
  required String number,
  required DateTime createdAt,
  String paymentMethod = 'Tunai',
  String status = 'SELESAI',
  String note = '',
  int total = 10000,
}) {
  return db
      .into(db.transactions)
      .insert(
        TransactionsCompanion.insert(
          transactionNumber: number,
          subtotal: total,
          total: total,
          paidAmount: total,
          changeAmount: 0,
          paymentMethod: Value(paymentMethod),
          status: Value(status),
          note: Value(note),
          createdAt: Value(createdAt),
        ),
      );
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('expense paged queries', () {
    setUp(() async {
      await _insertExpense(
        db,
        category: 'Operasional',
        description: 'Beli sabun',
        amount: 10000,
        createdAt: DateTime(2026, 1, 1, 9),
        note: 'gudang',
      );
      await _insertExpense(
        db,
        category: 'Gaji',
        description: 'Gaji kasir',
        amount: 500000,
        createdAt: DateTime(2026, 1, 1, 18),
      );
      await _insertExpense(
        db,
        category: 'Operasional',
        description: 'Bayar listrik',
        amount: 200000,
        createdAt: DateTime(2026, 1, 2, 10),
      );
      await _insertExpense(
        db,
        category: 'Gaji',
        description: 'Bonus kasir',
        amount: 50000,
        createdAt: DateTime(2026, 2, 1, 10),
      );
    });

    test('filters by category and description text', () async {
      final operasional = await db.listExpensesPage(category: 'Operasional');
      expect(operasional, hasLength(2));
      expect(operasional.every((row) => row.category == 'Operasional'), isTrue);

      final query = await db.listExpensesPage(query: 'kasir');
      expect(
        query.map((row) => row.description),
        containsAll(['Gaji kasir', 'Bonus kasir']),
      );
      expect(await db.countExpenses(query: 'kasir'), 2);
    });

    test('filters by inclusive date range', () async {
      final rows = await db.listExpensesPage(
        start: DateTime(2026, 1, 1),
        endExclusive: DateTime(2026, 1, 2),
      );
      expect(rows, hasLength(2));
      expect(
        await db.countExpenses(
          start: DateTime(2026, 1, 1),
          endExclusive: DateTime(2026, 1, 2),
        ),
        2,
      );

      final range = await db.listExpensesPage(
        start: DateTime(2026, 1, 1),
        endExclusive: DateTime(2026, 1, 3),
      );
      expect(range, hasLength(3));
    });

    test('paginates newest first without dropping history', () async {
      final firstPage = await db.listExpensesPage(limit: 2, offset: 0);
      final secondPage = await db.listExpensesPage(limit: 2, offset: 2);
      expect(firstPage.map((row) => row.description), [
        'Bonus kasir',
        'Bayar listrik',
      ]);
      expect(secondPage.map((row) => row.description), [
        'Gaji kasir',
        'Beli sabun',
      ]);
      expect(await db.countExpenses(), 4);
    });

    test('sums expenses for a period', () async {
      expect(await db.sumExpenses(), 760000);
      expect(
        await db.sumExpenses(
          start: DateTime(2026, 1, 1),
          endExclusive: DateTime(2026, 1, 2),
        ),
        510000,
      );
      expect(
        await db.sumExpenses(
          start: DateTime(2026, 3, 1),
          endExclusive: DateTime(2026, 4, 1),
        ),
        0,
      );
    });

    test('lists distinct categories in order', () async {
      expect(await db.listExpenseCategories(), ['Gaji', 'Operasional']);
    });
  });

  group('transaction paged queries', () {
    setUp(() async {
      await _insertTransaction(
        db,
        number: 'INV-1',
        createdAt: DateTime(2026, 1, 1, 8),
      );
      await _insertTransaction(
        db,
        number: 'INV-2',
        createdAt: DateTime(2026, 1, 1, 9),
        paymentMethod: 'QRIS',
      );
      await _insertTransaction(
        db,
        number: 'INV-3',
        createdAt: DateTime(2026, 1, 2, 9),
        status: 'REFUND',
        note: 'rusak',
      );
    });

    test('filters by status, payment method, and text', () async {
      expect(
        (await db.listTransactionsPage(
          status: 'REFUND',
        )).map((row) => row.transactionNumber),
        ['INV-3'],
      );
      expect(
        (await db.listTransactionsPage(
          paymentMethod: 'QRIS',
        )).map((row) => row.transactionNumber),
        ['INV-2'],
      );
      expect(await db.countTransactions(query: 'rusak'), 1);
      expect(await db.countTransactions(), 3);
    });

    test('filters by date range and paginates', () async {
      final day = await db.listTransactionsPage(
        start: DateTime(2026, 1, 1),
        endExclusive: DateTime(2026, 1, 2),
        limit: 1,
        offset: 0,
      );
      expect(day.single.transactionNumber, 'INV-2');
      final second = await db.listTransactionsPage(
        start: DateTime(2026, 1, 1),
        endExclusive: DateTime(2026, 1, 2),
        limit: 1,
        offset: 1,
      );
      expect(second.single.transactionNumber, 'INV-1');
      expect(
        await db.countTransactions(
          start: DateTime(2026, 1, 1),
          endExclusive: DateTime(2026, 1, 2),
        ),
        2,
      );
    });
  });

  group('purchase paged queries', () {
    late int supplierId;
    late int otherSupplierId;
    late int productId;
    late int firstPurchaseId;

    setUp(() async {
      supplierId = await db
          .into(db.suppliers)
          .insert(SuppliersCompanion.insert(name: 'Supplier A'));
      otherSupplierId = await db
          .into(db.suppliers)
          .insert(SuppliersCompanion.insert(name: 'Supplier B'));
      final categoryId = await db
          .into(db.categories)
          .insert(CategoriesCompanion.insert(name: 'Umum'));
      productId = await db
          .into(db.products)
          .insert(
            ProductsCompanion.insert(
              sku: 'SKU-1',
              name: 'Produk A',
              categoryId: categoryId,
              costPrice: 1000,
              salePrice: 1500,
            ),
          );
      firstPurchaseId = await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              purchaseNumber: 'PO-1',
              supplierId: supplierId,
              total: 5000,
              status: const Value('DITERIMA'),
              createdAt: Value(DateTime(2026, 1, 1, 10)),
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              purchaseNumber: 'PO-2',
              supplierId: otherSupplierId,
              total: 7000,
              status: const Value('MENUNGGU'),
              createdAt: Value(DateTime(2026, 1, 2, 10)),
            ),
          );
      await db
          .into(db.purchaseItems)
          .insert(
            PurchaseItemsCompanion.insert(
              purchaseId: firstPurchaseId,
              productId: productId,
              productName: 'Produk A',
              quantity: 5,
              unitCost: 1000,
              lineTotal: 5000,
            ),
          );
    });

    test('filters by supplier and status', () async {
      expect(
        (await db.listPurchasesPage(
          supplierId: supplierId,
        )).map((row) => row.purchaseNumber),
        ['PO-1'],
      );
      expect(
        (await db.listPurchasesPage(
          status: 'MENUNGGU',
        )).map((row) => row.purchaseNumber),
        ['PO-2'],
      );
      expect(await db.countPurchases(), 2);
      expect(await db.countPurchases(supplierId: otherSupplierId), 1);
    });

    test('filters by date range', () async {
      final rows = await db.listPurchasesPage(
        start: DateTime(2026, 1, 1),
        endExclusive: DateTime(2026, 1, 2),
      );
      expect(rows.map((row) => row.purchaseNumber), ['PO-1']);
    });

    test('loads items only for the requested purchases', () async {
      final items = await db.listPurchaseItemsByPurchaseIds([firstPurchaseId]);
      expect(items, hasLength(1));
      expect(items.single.productName, 'Produk A');
      expect(await db.listPurchaseItemsByPurchaseIds(const []), isEmpty);
      expect(
        await db.listPurchaseItemsByPurchaseIds([firstPurchaseId + 100]),
        isEmpty,
      );
    });
  });

  group('report queries', () {
    test('limits transactions and items to the period', () async {
      final categoryId = await db
          .into(db.categories)
          .insert(CategoriesCompanion.insert(name: 'Umum'));
      final productId = await db
          .into(db.products)
          .insert(
            ProductsCompanion.insert(
              sku: 'SKU-1',
              name: 'Produk A',
              categoryId: categoryId,
              costPrice: 1000,
              salePrice: 1500,
            ),
          );
      final insideId = await _insertTransaction(
        db,
        number: 'INV-IN',
        createdAt: DateTime(2026, 1, 1, 8),
      );
      await _insertTransaction(
        db,
        number: 'INV-OUT',
        createdAt: DateTime(2026, 2, 1, 8),
      );
      await db
          .into(db.transactionItems)
          .insert(
            TransactionItemsCompanion.insert(
              transactionId: insideId,
              productId: productId,
              productName: 'Produk A',
              quantity: 1,
              unitPrice: 1500,
              lineTotal: 1500,
            ),
          );

      final transactions = await db.listTransactionsForReport(
        start: DateTime(2026, 1, 1),
        endExclusive: DateTime(2026, 1, 2),
      );
      expect(transactions.map((row) => row.transactionNumber), ['INV-IN']);

      final items = await db.listTransactionItemsByTransactionIds(
        transactions.map((row) => row.id),
      );
      expect(items.map((row) => row.productName), ['Produk A']);
    });
  });
}
