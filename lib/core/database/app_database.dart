import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

part 'app_database.g.dart';

typedef SaleReceipt = ({
  int subtotal,
  int discount,
  int tax,
  int total,
  int paid,
  int change,
  String paymentMethod,
  String note,
  List<
    ({
      Product product,
      int quantity,
      int unitPrice,
      int discount,
      int lineTotal,
    })
  >
  items,
});

typedef PurchaseLineInput = ({int productId, int quantity, int unitCost});

int supplierPurchaseDue(Purchase purchase) {
  final due = purchase.total - purchase.paidAmount - purchase.creditApplied;
  return due > 0 ? due : 0;
}

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
}

class Products extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sku => text().unique()();
  TextColumn get barcode => text().nullable().unique()();
  TextColumn get name => text()();
  IntColumn get categoryId => integer().references(Categories, #id)();
  IntColumn get costPrice => integer()();
  IntColumn get salePrice => integer()();
  IntColumn get wholesalePrice => integer().nullable()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get stock => integer().withDefault(const Constant(0))();
  IntColumn get minimumStock => integer().withDefault(const Constant(5))();
  TextColumn get unit => text().withDefault(const Constant('pcs'))();
  TextColumn get description => text().withDefault(const Constant(''))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get expirationDate => dateTime().nullable()();
  TextColumn get variantGroup => text().nullable()();
  TextColumn get variantLabel => text().nullable()();
  TextColumn get imagePath => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class AdminAccounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get username => text().unique()();
  TextColumn get passwordHash => text()();
  TextColumn get passwordSalt => text()();
  IntColumn get failedAttempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get lockedUntil => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@TableIndex(name: 'transactions_created_at_idx', columns: {#createdAt})
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get transactionNumber => text().unique()();
  IntColumn get subtotal => integer()();
  IntColumn get discount => integer().withDefault(const Constant(0))();
  IntColumn get tax => integer().withDefault(const Constant(0))();
  IntColumn get total => integer()();
  IntColumn get paidAmount => integer()();
  IntColumn get changeAmount => integer()();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get paymentMethod => text().withDefault(const Constant('Tunai'))();
  TextColumn get status => text().withDefault(const Constant('SELESAI'))();
  DateTimeColumn get refundedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@TableIndex(
  name: 'transaction_items_transaction_id_idx',
  columns: {#transactionId},
)
class TransactionItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get transactionId =>
      integer().references(Transactions, #id, onDelete: KeyAction.restrict)();
  IntColumn get productId =>
      integer().references(Products, #id, onDelete: KeyAction.restrict)();
  TextColumn get productName => text()();
  TextColumn get categoryName => text().withDefault(const Constant(''))();
  IntColumn get quantity => integer()();
  IntColumn get unitPrice => integer()();
  IntColumn get originalUnitPrice => integer().withDefault(const Constant(0))();
  IntColumn get costPrice => integer().withDefault(const Constant(0))();
  IntColumn get discountAmount => integer().withDefault(const Constant(0))();
  IntColumn get lineTotal => integer()();
}

class HeldTransactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get itemsJson => text()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class InventoryMovements extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId =>
      integer().references(Products, #id, onDelete: KeyAction.restrict)();
  TextColumn get type => text()();
  IntColumn get quantity => integer()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class StoreSettings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get storeName => text().withDefault(const Constant('Toko Saya'))();
  TextColumn get address => text().withDefault(const Constant(''))();
  TextColumn get phone => text().withDefault(const Constant(''))();
  IntColumn get taxPercent => integer().withDefault(const Constant(0))();
  TextColumn get currency => text().withDefault(const Constant('IDR'))();
}

class Suppliers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get contactName => text().withDefault(const Constant(''))();
  TextColumn get phone => text().withDefault(const Constant(''))();
  TextColumn get address => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@TableIndex(name: 'purchases_created_at_idx', columns: {#createdAt})
class Purchases extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get purchaseNumber => text().unique()();
  IntColumn get supplierId => integer().references(Suppliers, #id)();
  IntColumn get total => integer()();
  IntColumn get paidAmount => integer().withDefault(const Constant(0))();
  IntColumn get creditApplied => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('DITERIMA'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class PurchaseItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get purchaseId =>
      integer().references(Purchases, #id, onDelete: KeyAction.cascade)();
  IntColumn get productId =>
      integer().references(Products, #id, onDelete: KeyAction.restrict)();
  TextColumn get productName => text()();
  IntColumn get quantity => integer()();
  IntColumn get unitCost => integer()();
  IntColumn get lineTotal => integer()();
  IntColumn get returnedQuantity => integer().withDefault(const Constant(0))();
}

class SupplierPayments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get purchaseId =>
      integer().references(Purchases, #id, onDelete: KeyAction.cascade)();
  IntColumn get amount => integer()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class SupplierCredits extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get supplierId => integer().references(Suppliers, #id)();
  IntColumn get purchaseId => integer().references(Purchases, #id)();
  IntColumn get amount => integer()();
  IntColumn get remainingAmount => integer()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class SupplierCreditApplications extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get creditId =>
      integer().references(SupplierCredits, #id, onDelete: KeyAction.cascade)();
  IntColumn get purchaseId =>
      integer().references(Purchases, #id, onDelete: KeyAction.cascade)();
  IntColumn get amount => integer()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@TableIndex(name: 'expenses_created_at_idx', columns: {#createdAt})
class Expenses extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get category => text()();
  TextColumn get description => text()();
  IntColumn get amount => integer()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DriftDatabase(
  tables: [
    Categories,
    Products,
    AdminAccounts,
    Transactions,
    TransactionItems,
    HeldTransactions,
    InventoryMovements,
    StoreSettings,
    Suppliers,
    Purchases,
    PurchaseItems,
    SupplierPayments,
    SupplierCredits,
    SupplierCreditApplications,
    Expenses,
  ],
)
class AppDatabase extends _$AppDatabase {
  static const schemaVersionNumber = 15;

  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.e);

  Future<void> createBackupSnapshot(File destination) async {
    if (await destination.exists()) {
      throw FileSystemException(
        'File backup tujuan sudah ada',
        destination.path,
      );
    }
    await destination.parent.create(recursive: true);
    await customStatement('VACUUM INTO ?', [destination.path]);
  }

  static Future<void> validateBackup(File backup) async {
    if (!await backup.exists()) {
      throw FileSystemException('File backup tidak ditemukan', backup.path);
    }
    final validationDatabase = sqlite.sqlite3.open(
      backup.path,
      mode: sqlite.OpenMode.readOnly,
    );
    try {
      final result = validationDatabase.select('PRAGMA integrity_check');
      if (result.length != 1 || result.single['integrity_check'] != 'ok') {
        throw StateError('Integritas database backup tidak valid');
      }
      final version = validationDatabase
          .select('PRAGMA user_version')
          .single['user_version'];
      if (version is! int || version <= 0 || version > schemaVersionNumber) {
        throw StateError('Versi database backup tidak didukung');
      }
      final tables = validationDatabase
          .select("SELECT name FROM sqlite_master WHERE type = 'table'")
          .map((row) => row['name'])
          .toSet();
      if (!tables.containsAll(['products', 'transactions', 'store_settings'])) {
        throw StateError('File bukan backup database POS yang valid');
      }
      final triggers = validationDatabase.select(
        "SELECT name FROM sqlite_master WHERE type = 'trigger'",
      );
      if (triggers.isNotEmpty) {
        throw StateError('Backup berisi trigger database yang tidak dikenal');
      }
    } finally {
      validationDatabase.close();
    }
  }

  Future<SaleReceipt> createSale({
    required String transactionNumber,
    required Map<int, int> quantities,
    required int discount,
    required int paidAmount,
    required String paymentMethod,
    String note = '',
    Map<int, int> priceOverrides = const {},
    Map<int, int> itemDiscountPercent = const {},
  }) async {
    if (quantities.isEmpty) {
      throw ArgumentError('Keranjang transaksi masih kosong');
    }
    return transaction(() async {
      var subtotal = 0;
      final items =
          <
            ({
              Product product,
              int quantity,
              int unitPrice,
              int discount,
              int lineTotal,
            })
          >[];
      var itemDiscountTotal = 0;

      for (final entry in quantities.entries) {
        final product = await (select(
          products,
        )..where((tbl) => tbl.id.equals(entry.key))).getSingleOrNull();
        if (product == null || !product.isActive) {
          throw StateError('Produk tidak tersedia');
        }
        if (entry.value <= 0 || product.stock < entry.value) {
          throw StateError('Stok produk "${product.name}" tidak mencukupi');
        }
        final unitPrice = priceOverrides[product.id] ?? product.salePrice;
        if (unitPrice <= 0) {
          throw ArgumentError('Harga khusus harus lebih besar dari nol');
        }
        final lineGross = unitPrice * entry.value;
        final percent = (itemDiscountPercent[product.id] ?? 0).clamp(0, 100);
        final lineDiscount = (lineGross * percent / 100).round();
        final lineTotal = lineGross - lineDiscount;
        subtotal += lineGross;
        itemDiscountTotal += lineDiscount;
        items.add((
          product: product,
          quantity: entry.value,
          unitPrice: unitPrice,
          discount: lineDiscount,
          lineTotal: lineTotal,
        ));
      }

      final setting = await (select(
        storeSettings,
      )..where((tbl) => tbl.id.equals(1))).getSingleOrNull();
      final taxPercent = (setting?.taxPercent ?? 0).clamp(0, 100).toInt();
      final safeDiscount = discount
          .clamp(0, subtotal - itemDiscountTotal)
          .toInt();
      final totalDiscount = itemDiscountTotal + safeDiscount;
      final taxable = subtotal - totalDiscount;
      final tax = (taxable * taxPercent / 100).round();
      final total = taxable + tax;
      if (paidAmount < total) {
        throw ArgumentError('Nominal pembayaran kurang dari total');
      }

      final id = await into(transactions).insert(
        TransactionsCompanion.insert(
          transactionNumber: transactionNumber,
          subtotal: subtotal,
          discount: Value(totalDiscount),
          tax: Value(tax),
          total: total,
          paidAmount: paidAmount,
          changeAmount: paidAmount - total,
          paymentMethod: Value(paymentMethod),
          note: Value(note.trim()),
        ),
      );

      for (final item in items) {
        final category =
            await (select(categories)
                  ..where((row) => row.id.equals(item.product.categoryId)))
                .getSingleOrNull();
        await into(transactionItems).insert(
          TransactionItemsCompanion.insert(
            transactionId: id,
            productId: item.product.id,
            productName: item.product.name,
            categoryName: Value(category?.name ?? ''),
            quantity: item.quantity,
            unitPrice: item.unitPrice,
            originalUnitPrice: Value(item.product.salePrice),
            costPrice: Value(item.product.costPrice),
            discountAmount: Value(item.discount),
            lineTotal: item.lineTotal,
          ),
        );
        await (update(
          products,
        )..where((tbl) => tbl.id.equals(item.product.id))).write(
          ProductsCompanion(stock: Value(item.product.stock - item.quantity)),
        );
        await into(inventoryMovements).insert(
          InventoryMovementsCompanion.insert(
            productId: item.product.id,
            type: 'KELUAR',
            quantity: item.quantity,
            note: Value('Penjualan $transactionNumber'),
          ),
        );
      }
      return (
        subtotal: subtotal,
        discount: totalDiscount,
        tax: tax,
        total: total,
        paid: paidAmount,
        change: paidAmount - total,
        paymentMethod: paymentMethod,
        note: note.trim(),
        items: items,
      );
    });
  }

  Future<int> holdSale({
    required String name,
    required Map<int, int> quantities,
    String note = '',
  }) async {
    if (quantities.isEmpty) throw ArgumentError('Keranjang transaksi kosong');
    for (final entry in quantities.entries) {
      final product = await (select(
        products,
      )..where((tbl) => tbl.id.equals(entry.key))).getSingleOrNull();
      if (product == null || !product.isActive) {
        throw StateError('Produk tidak tersedia');
      }
      if (entry.value <= 0 || product.stock < entry.value) {
        throw StateError('Stok produk "${product.name}" tidak mencukupi');
      }
    }
    return into(heldTransactions).insert(
      HeldTransactionsCompanion.insert(
        name: name.trim().isEmpty ? 'Transaksi tertunda' : name.trim(),
        itemsJson: jsonEncode(
          quantities.map((key, value) => MapEntry(key.toString(), value)),
        ),
        note: Value(note.trim()),
      ),
    );
  }

  Future<List<HeldTransaction>> getHeldSales() => (select(
    heldTransactions,
  )..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])).get();

  Future<void> deleteHeldSale(int heldSaleId) => (delete(
    heldTransactions,
  )..where((tbl) => tbl.id.equals(heldSaleId))).go();

  DateTime _startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  Expression<bool> _dateRangeExpr(
    GeneratedColumn<DateTime> column, {
    DateTime? start,
    DateTime? endExclusive,
  }) {
    Expression<bool>? expr;
    if (start != null) {
      expr = column.isBiggerOrEqualValue(start);
    }
    if (endExclusive != null) {
      final endExpr = column.isSmallerThanValue(endExclusive);
      expr = expr == null ? endExpr : (expr & endExpr);
    }
    return expr ?? const Constant<bool>(true);
  }

  Future<List<Transaction>> listTransactionsPage({
    DateTime? start,
    DateTime? endExclusive,
    String? status,
    String? paymentMethod,
    String? query,
    int limit = 50,
    int offset = 0,
  }) {
    final q = select(transactions)
      ..where((tbl) {
        Expression<bool> expr = _dateRangeExpr(
          tbl.createdAt,
          start: start == null ? null : _startOfDay(start),
          endExclusive: endExclusive,
        );
        if (status != null && status.isNotEmpty) {
          expr = expr & tbl.status.equals(status);
        }
        if (paymentMethod != null && paymentMethod.isNotEmpty) {
          expr = expr & tbl.paymentMethod.equals(paymentMethod);
        }
        if (query != null && query.trim().isNotEmpty) {
          final like = '%${query.trim()}%';
          expr =
              expr & (tbl.transactionNumber.like(like) | tbl.note.like(like));
        }
        return expr;
      })
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])
      ..limit(limit, offset: offset);
    return q.get();
  }

  Future<int> countTransactions({
    DateTime? start,
    DateTime? endExclusive,
    String? status,
    String? paymentMethod,
    String? query,
  }) async {
    final countExpr = transactions.id.count();
    final q = selectOnly(transactions)
      ..addColumns([countExpr])
      ..where(
        _dateRangeExpr(
              transactions.createdAt,
              start: start == null ? null : _startOfDay(start),
              endExclusive: endExclusive,
            ) &
            ((status == null || status.isEmpty)
                ? const Constant<bool>(true)
                : transactions.status.equals(status)) &
            ((paymentMethod == null || paymentMethod.isEmpty)
                ? const Constant<bool>(true)
                : transactions.paymentMethod.equals(paymentMethod)) &
            ((query == null || query.trim().isEmpty)
                ? const Constant<bool>(true)
                : (transactions.transactionNumber.like('%${query.trim()}%') |
                      transactions.note.like('%${query.trim()}%'))),
      );
    final row = await q.getSingle();
    return row.read(countExpr) ?? 0;
  }

  Future<List<Expense>> listExpensesPage({
    DateTime? start,
    DateTime? endExclusive,
    String? category,
    String? query,
    int limit = 50,
    int offset = 0,
  }) {
    final q = select(expenses)
      ..where((tbl) {
        Expression<bool> expr = _dateRangeExpr(
          tbl.createdAt,
          start: start == null ? null : _startOfDay(start),
          endExclusive: endExclusive,
        );
        if (category != null && category.isNotEmpty) {
          expr = expr & tbl.category.equals(category);
        }
        if (query != null && query.trim().isNotEmpty) {
          final like = '%${query.trim()}%';
          expr = expr & (tbl.description.like(like) | tbl.note.like(like));
        }
        return expr;
      })
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])
      ..limit(limit, offset: offset);
    return q.get();
  }

  Future<int> countExpenses({
    DateTime? start,
    DateTime? endExclusive,
    String? category,
    String? query,
  }) async {
    final countExpr = expenses.id.count();
    final q = selectOnly(expenses)
      ..addColumns([countExpr])
      ..where(
        _dateRangeExpr(
              expenses.createdAt,
              start: start == null ? null : _startOfDay(start),
              endExclusive: endExclusive,
            ) &
            ((category == null || category.isEmpty)
                ? const Constant<bool>(true)
                : expenses.category.equals(category)) &
            ((query == null || query.trim().isEmpty)
                ? const Constant<bool>(true)
                : (expenses.description.like('%${query.trim()}%') |
                      expenses.note.like('%${query.trim()}%'))),
      );
    final row = await q.getSingle();
    return row.read(countExpr) ?? 0;
  }

  Future<int> sumExpenses({DateTime? start, DateTime? endExclusive}) async {
    final sumExpr = expenses.amount.sum();
    final q = selectOnly(expenses)
      ..addColumns([sumExpr])
      ..where(
        _dateRangeExpr(
          expenses.createdAt,
          start: start == null ? null : _startOfDay(start),
          endExclusive: endExclusive,
        ),
      );
    final row = await q.getSingle();
    return row.read(sumExpr) ?? 0;
  }

  Future<List<String>> listExpenseCategories() async {
    final q = selectOnly(expenses, distinct: true)
      ..addColumns([expenses.category])
      ..orderBy([OrderingTerm.asc(expenses.category)]);
    final rows = await q.get();
    return rows
        .map((row) => row.read(expenses.category))
        .whereType<String>()
        .toList();
  }

  Future<List<Purchase>> listPurchasesPage({
    DateTime? start,
    DateTime? endExclusive,
    String? status,
    int? supplierId,
    int limit = 50,
    int offset = 0,
  }) {
    final q = select(purchases)
      ..where((tbl) {
        Expression<bool> expr = _dateRangeExpr(
          tbl.createdAt,
          start: start == null ? null : _startOfDay(start),
          endExclusive: endExclusive,
        );
        if (status != null && status.isNotEmpty) {
          expr = expr & tbl.status.equals(status);
        }
        if (supplierId != null) {
          expr = expr & tbl.supplierId.equals(supplierId);
        }
        return expr;
      })
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])
      ..limit(limit, offset: offset);
    return q.get();
  }

  Future<int> countPurchases({
    DateTime? start,
    DateTime? endExclusive,
    String? status,
    int? supplierId,
  }) async {
    final countExpr = purchases.id.count();
    final q = selectOnly(purchases)
      ..addColumns([countExpr])
      ..where(
        _dateRangeExpr(
              purchases.createdAt,
              start: start == null ? null : _startOfDay(start),
              endExclusive: endExclusive,
            ) &
            ((status == null || status.isEmpty)
                ? const Constant<bool>(true)
                : purchases.status.equals(status)) &
            (supplierId == null
                ? const Constant<bool>(true)
                : purchases.supplierId.equals(supplierId)),
      );
    final row = await q.getSingle();
    return row.read(countExpr) ?? 0;
  }

  Future<List<PurchaseItem>> listPurchaseItemsByPurchaseIds(
    Iterable<int> purchaseIds,
  ) async {
    final ids = purchaseIds.toSet().toList();
    if (ids.isEmpty) return [];
    final q = select(purchaseItems)..where((tbl) => tbl.purchaseId.isIn(ids));
    return q.get();
  }

  Future<List<Transaction>> listTransactionsForReport({
    DateTime? start,
    DateTime? endExclusive,
  }) {
    final q = select(transactions)
      ..where(
        (tbl) => _dateRangeExpr(
          tbl.createdAt,
          start: start == null ? null : _startOfDay(start),
          endExclusive: endExclusive,
        ),
      )
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]);
    return q.get();
  }

  Future<List<Expense>> listExpensesForReport({
    DateTime? start,
    DateTime? endExclusive,
  }) {
    final q = select(expenses)
      ..where(
        (tbl) => _dateRangeExpr(
          tbl.createdAt,
          start: start == null ? null : _startOfDay(start),
          endExclusive: endExclusive,
        ),
      )
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]);
    return q.get();
  }

  Future<List<Purchase>> listPurchasesForReport({
    DateTime? start,
    DateTime? endExclusive,
  }) {
    final q = select(purchases)
      ..where(
        (tbl) => _dateRangeExpr(
          tbl.createdAt,
          start: start == null ? null : _startOfDay(start),
          endExclusive: endExclusive,
        ),
      )
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]);
    return q.get();
  }

  Future<List<TransactionItem>> listTransactionItemsByTransactionIds(
    Iterable<int> transactionIds,
  ) async {
    final ids = transactionIds.toSet().toList();
    if (ids.isEmpty) return [];
    final q = select(transactionItems)
      ..where((tbl) => tbl.transactionId.isIn(ids));
    return q.get();
  }

  Future<void> refundSale(int transactionId) async {
    await transaction(() async {
      final sale = await (select(
        transactions,
      )..where((tbl) => tbl.id.equals(transactionId))).getSingleOrNull();
      if (sale == null) throw StateError('Transaksi tidak ditemukan');
      if (sale.status != 'SELESAI') {
        throw StateError('Transaksi sudah direfund');
      }

      final items = await (select(
        transactionItems,
      )..where((tbl) => tbl.transactionId.equals(transactionId))).get();

      for (final item in items) {
        final product = await (select(
          products,
        )..where((tbl) => tbl.id.equals(item.productId))).getSingleOrNull();
        if (product == null) continue;
        await (update(
          products,
        )..where((tbl) => tbl.id.equals(product.id))).write(
          ProductsCompanion(stock: Value(product.stock + item.quantity)),
        );
        await into(inventoryMovements).insert(
          InventoryMovementsCompanion.insert(
            productId: product.id,
            type: 'MASUK',
            quantity: item.quantity,
            note: Value('Refund ${sale.transactionNumber}'),
          ),
        );
      }

      await (update(
        transactions,
      )..where((tbl) => tbl.id.equals(transactionId))).write(
        TransactionsCompanion(
          status: const Value('REFUND'),
          refundedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  Future<void> recordPurchase({
    required String purchaseNumber,
    required int supplierId,
    required int productId,
    required int quantity,
    required int unitCost,
    required int paidAmount,
  }) async {
    await recordPurchaseBatch(
      purchaseNumber: purchaseNumber,
      supplierId: supplierId,
      items: [(productId: productId, quantity: quantity, unitCost: unitCost)],
      paidAmount: paidAmount,
    );
  }

  Future<void> recordPurchaseBatch({
    required String purchaseNumber,
    required int supplierId,
    required List<PurchaseLineInput> items,
    required int paidAmount,
  }) async {
    if (items.isEmpty ||
        items.any((item) => item.quantity <= 0 || item.unitCost <= 0) ||
        paidAmount < 0) {
      throw ArgumentError(
        'Item pembelian, jumlah, harga beli, atau pembayaran tidak valid',
      );
    }
    await transaction(() async {
      final supplier = await (select(
        suppliers,
      )..where((row) => row.id.equals(supplierId))).getSingleOrNull();
      if (supplier == null) throw StateError('Supplier tidak ditemukan');
      var total = 0;
      for (final item in items) {
        final product = await (select(
          products,
        )..where((row) => row.id.equals(item.productId))).getSingleOrNull();
        if (product == null || !product.isActive) {
          throw StateError('Produk tidak tersedia');
        }
        total += item.quantity * item.unitCost;
      }
      if (paidAmount > total) {
        throw ArgumentError('Pembayaran tidak boleh melebihi total pembelian');
      }
      final purchaseId = await into(purchases).insert(
        PurchasesCompanion.insert(
          purchaseNumber: purchaseNumber,
          supplierId: supplierId,
          total: total,
          paidAmount: Value(paidAmount),
        ),
      );
      await _applyAvailableSupplierCredits(
        supplierId: supplierId,
        purchaseId: purchaseId,
        maximumAmount: total - paidAmount,
      );
      for (final item in items) {
        final product = await (select(
          products,
        )..where((row) => row.id.equals(item.productId))).getSingle();
        final lineTotal = item.quantity * item.unitCost;
        await into(purchaseItems).insert(
          PurchaseItemsCompanion.insert(
            purchaseId: purchaseId,
            productId: item.productId,
            productName: product.name,
            quantity: item.quantity,
            unitCost: item.unitCost,
            lineTotal: lineTotal,
          ),
        );
        await (update(
          products,
        )..where((row) => row.id.equals(item.productId))).write(
          ProductsCompanion(
            stock: Value(product.stock + item.quantity),
            costPrice: Value(item.unitCost),
          ),
        );
        await into(inventoryMovements).insert(
          InventoryMovementsCompanion.insert(
            productId: item.productId,
            type: 'MASUK',
            quantity: item.quantity,
            note: Value('Pembelian $purchaseNumber dari ${supplier.name}'),
          ),
        );
      }
    });
  }

  Future<void> createPurchaseOrder({
    required String purchaseNumber,
    required int supplierId,
    required List<PurchaseLineInput> items,
    String status = 'MENUNGGU',
  }) async {
    if (items.isEmpty ||
        items.any((item) => item.quantity <= 0 || item.unitCost <= 0)) {
      throw ArgumentError(
        'PO memerlukan item, jumlah, dan harga beli yang valid',
      );
    }
    if (status != 'DRAFT' && status != 'MENUNGGU') {
      throw ArgumentError('PO hanya dapat dibuat sebagai draft atau menunggu');
    }
    await transaction(() async {
      final supplier = await (select(
        suppliers,
      )..where((row) => row.id.equals(supplierId))).getSingleOrNull();
      if (supplier == null) throw StateError('Supplier tidak ditemukan');
      var total = 0;
      final productsById = <int, Product>{};
      for (final item in items) {
        final product = await (select(
          products,
        )..where((row) => row.id.equals(item.productId))).getSingleOrNull();
        if (product == null || !product.isActive) {
          throw StateError('Produk tidak tersedia');
        }
        productsById[item.productId] = product;
        total += item.quantity * item.unitCost;
      }
      final id = await into(purchases).insert(
        PurchasesCompanion.insert(
          purchaseNumber: purchaseNumber,
          supplierId: supplierId,
          total: total,
          status: Value(status),
        ),
      );
      for (final item in items) {
        final product = productsById[item.productId]!;
        await into(purchaseItems).insert(
          PurchaseItemsCompanion.insert(
            purchaseId: id,
            productId: item.productId,
            productName: product.name,
            quantity: item.quantity,
            unitCost: item.unitCost,
            lineTotal: item.quantity * item.unitCost,
          ),
        );
      }
    });
  }

  Future<void> submitPurchaseOrder(int purchaseId) async {
    final purchase = await (select(
      purchases,
    )..where((row) => row.id.equals(purchaseId))).getSingleOrNull();
    if (purchase == null) throw StateError('PO tidak ditemukan');
    if (purchase.status != 'DRAFT') {
      throw StateError('Hanya PO draft yang dapat dikirim');
    }
    await (update(purchases)..where((row) => row.id.equals(purchaseId))).write(
      const PurchasesCompanion(status: Value('MENUNGGU')),
    );
  }

  Future<void> approvePurchaseOrder(int purchaseId) async {
    final purchase = await (select(
      purchases,
    )..where((row) => row.id.equals(purchaseId))).getSingleOrNull();
    if (purchase == null) throw StateError('PO tidak ditemukan');
    if (purchase.status != 'MENUNGGU') {
      throw StateError('Hanya PO yang menunggu dapat disetujui');
    }
    await (update(purchases)..where((row) => row.id.equals(purchaseId))).write(
      const PurchasesCompanion(status: Value('DISETUJUI')),
    );
  }

  Future<void> receivePurchaseOrder(int purchaseId) async {
    await transaction(() async {
      final purchase = await (select(
        purchases,
      )..where((row) => row.id.equals(purchaseId))).getSingleOrNull();
      if (purchase == null) throw StateError('PO tidak ditemukan');
      if (purchase.status != 'DISETUJUI') {
        throw StateError('PO harus disetujui sebelum barang diterima');
      }
      final items = await (select(
        purchaseItems,
      )..where((row) => row.purchaseId.equals(purchaseId))).get();
      if (items.isEmpty) throw StateError('PO tidak memiliki item');
      for (final item in items) {
        final product = await (select(
          products,
        )..where((row) => row.id.equals(item.productId))).getSingle();
        await (update(
          products,
        )..where((row) => row.id.equals(product.id))).write(
          ProductsCompanion(
            stock: Value(product.stock + item.quantity),
            costPrice: Value(item.unitCost),
          ),
        );
        await into(inventoryMovements).insert(
          InventoryMovementsCompanion.insert(
            productId: product.id,
            type: 'MASUK',
            quantity: item.quantity,
            note: Value('Penerimaan PO ${purchase.purchaseNumber}'),
          ),
        );
      }
      await (update(purchases)..where((row) => row.id.equals(purchaseId)))
          .write(const PurchasesCompanion(status: Value('DITERIMA')));
      await _applyAvailableSupplierCredits(
        supplierId: purchase.supplierId,
        purchaseId: purchase.id,
        maximumAmount:
            purchase.total - purchase.paidAmount - purchase.creditApplied,
      );
    });
  }

  Future<void> cancelPurchaseOrder(int purchaseId) async {
    final purchase = await (select(
      purchases,
    )..where((row) => row.id.equals(purchaseId))).getSingleOrNull();
    if (purchase == null) throw StateError('PO tidak ditemukan');
    if (purchase.status == 'DITERIMA' || purchase.status == 'DIBATALKAN') {
      throw StateError(
        'PO yang diterima atau dibatalkan tidak dapat dibatalkan lagi',
      );
    }
    await (update(purchases)..where((row) => row.id.equals(purchaseId))).write(
      const PurchasesCompanion(status: Value('DIBATALKAN')),
    );
  }

  Future<void> paySupplierDebt({
    required int purchaseId,
    required int amount,
    String note = '',
  }) async {
    if (amount <= 0) throw ArgumentError('Pembayaran harus lebih dari nol');
    await transaction(() async {
      final purchase = await (select(
        purchases,
      )..where((row) => row.id.equals(purchaseId))).getSingleOrNull();
      if (purchase == null) throw StateError('Pembelian tidak ditemukan');
      final due = purchase.total - purchase.paidAmount - purchase.creditApplied;
      if (amount > due) throw ArgumentError('Pembayaran melebihi sisa utang');
      await into(supplierPayments).insert(
        SupplierPaymentsCompanion.insert(
          purchaseId: purchaseId,
          amount: amount,
          note: Value(note.trim()),
        ),
      );
      await (update(
        purchases,
      )..where((row) => row.id.equals(purchaseId))).write(
        PurchasesCompanion(paidAmount: Value(purchase.paidAmount + amount)),
      );
    });
  }

  Future<void> _applyAvailableSupplierCredits({
    required int supplierId,
    required int purchaseId,
    required int maximumAmount,
  }) async {
    if (maximumAmount <= 0) return;
    final credits =
        await (select(supplierCredits)
              ..where(
                (row) =>
                    row.supplierId.equals(supplierId) &
                    row.remainingAmount.isBiggerThanValue(0),
              )
              ..orderBy([
                (row) => OrderingTerm.asc(row.createdAt),
                (row) => OrderingTerm.asc(row.id),
              ]))
            .get();
    var amountLeft = maximumAmount;
    var appliedAmount = 0;
    for (final credit in credits) {
      if (amountLeft == 0) break;
      final amount = credit.remainingAmount < amountLeft
          ? credit.remainingAmount
          : amountLeft;
      await into(supplierCreditApplications).insert(
        SupplierCreditApplicationsCompanion.insert(
          creditId: credit.id,
          purchaseId: purchaseId,
          amount: amount,
        ),
      );
      await (update(
        supplierCredits,
      )..where((row) => row.id.equals(credit.id))).write(
        SupplierCreditsCompanion(
          remainingAmount: Value(credit.remainingAmount - amount),
        ),
      );
      amountLeft -= amount;
      appliedAmount += amount;
    }
    if (appliedAmount == 0) return;
    final purchase = await (select(
      purchases,
    )..where((row) => row.id.equals(purchaseId))).getSingle();
    await (update(purchases)..where((row) => row.id.equals(purchaseId))).write(
      PurchasesCompanion(
        creditApplied: Value(purchase.creditApplied + appliedAmount),
      ),
    );
  }

  Future<void> returnPurchaseItems({
    required int purchaseItemId,
    required int quantity,
    String note = '',
  }) async {
    if (quantity <= 0) throw ArgumentError('Jumlah retur harus lebih dari nol');
    await transaction(() async {
      final item = await (select(
        purchaseItems,
      )..where((row) => row.id.equals(purchaseItemId))).getSingleOrNull();
      if (item == null) throw StateError('Item pembelian tidak ditemukan');
      if (quantity > item.quantity - item.returnedQuantity) {
        throw ArgumentError('Jumlah retur melebihi barang yang diterima');
      }
      final purchase = await (select(
        purchases,
      )..where((row) => row.id.equals(item.purchaseId))).getSingle();
      final updatedTotal = purchase.total - quantity * item.unitCost;
      if (updatedTotal < 0) {
        throw StateError('Nilai retur melebihi total pembelian');
      }
      final product = await (select(
        products,
      )..where((row) => row.id.equals(item.productId))).getSingle();
      if (quantity > product.stock) {
        throw StateError('Stok saat ini tidak cukup untuk retur');
      }
      await (update(products)..where((row) => row.id.equals(product.id))).write(
        ProductsCompanion(stock: Value(product.stock - quantity)),
      );
      await (update(
        purchaseItems,
      )..where((row) => row.id.equals(item.id))).write(
        PurchaseItemsCompanion(
          returnedQuantity: Value(item.returnedQuantity + quantity),
        ),
      );
      await (update(purchases)..where((row) => row.id.equals(item.purchaseId)))
          .write(PurchasesCompanion(total: Value(updatedTotal)));
      final oldCredit =
          purchase.paidAmount + purchase.creditApplied - purchase.total;
      final newCredit =
          purchase.paidAmount + purchase.creditApplied - updatedTotal;
      final creditAmount = newCredit > oldCredit
          ? newCredit - (oldCredit > 0 ? oldCredit : 0)
          : 0;
      if (creditAmount > 0) {
        await into(supplierCredits).insert(
          SupplierCreditsCompanion.insert(
            supplierId: purchase.supplierId,
            purchaseId: purchase.id,
            amount: creditAmount,
            remainingAmount: creditAmount,
            note: Value(
              note.trim().isEmpty
                  ? 'Kredit dari retur ${purchase.purchaseNumber}'
                  : 'Retur ${purchase.purchaseNumber}: ${note.trim()}',
            ),
          ),
        );
      }
      await into(inventoryMovements).insert(
        InventoryMovementsCompanion.insert(
          productId: product.id,
          type: 'KELUAR',
          quantity: quantity,
          note: Value(note.trim().isEmpty ? 'Retur supplier' : note.trim()),
        ),
      );
    });
  }

  Future<int> recordExpense({
    required String category,
    required String description,
    required int amount,
    String note = '',
  }) async {
    if (category.trim().isEmpty || description.trim().isEmpty || amount <= 0) {
      throw ArgumentError('Kategori, keterangan, dan nominal wajib diisi');
    }
    return into(expenses).insert(
      ExpensesCompanion.insert(
        category: category.trim(),
        description: description.trim(),
        amount: amount,
        note: Value(note.trim()),
      ),
    );
  }

  Future<void> updateExpense({
    required int expenseId,
    required String category,
    required String description,
    required int amount,
    String note = '',
  }) async {
    if (category.trim().isEmpty || description.trim().isEmpty || amount <= 0) {
      throw ArgumentError('Kategori, keterangan, dan nominal wajib diisi');
    }
    final changed =
        await (update(
          expenses,
        )..where((row) => row.id.equals(expenseId))).write(
          ExpensesCompanion(
            category: Value(category.trim()),
            description: Value(description.trim()),
            amount: Value(amount),
            note: Value(note.trim()),
          ),
        );
    if (changed == 0) throw StateError('Pengeluaran tidak ditemukan');
  }

  Future<void> updateSupplier({
    required int supplierId,
    required String name,
    required String contactName,
    required String phone,
    required String address,
  }) async {
    if (name.trim().isEmpty) throw ArgumentError('Nama supplier wajib diisi');
    final changed =
        await (update(
          suppliers,
        )..where((row) => row.id.equals(supplierId))).write(
          SuppliersCompanion(
            name: Value(name.trim()),
            contactName: Value(contactName.trim()),
            phone: Value(phone.trim()),
            address: Value(address.trim()),
          ),
        );
    if (changed == 0) throw StateError('Supplier tidak ditemukan');
  }

  Future<void> deleteExpense(int expenseId) async {
    final deleted = await (delete(
      expenses,
    )..where((row) => row.id.equals(expenseId))).go();
    if (deleted == 0) throw StateError('Pengeluaran tidak ditemukan');
  }

  /// Returns the active lockout end for [username], if any.
  ///
  /// An expired lockout is cleared here so the next login starts with a fresh
  /// attempt counter. Lockout state lives in the database so closing the login
  /// dialog (or restarting the app) does not reset it.
  Future<DateTime?> adminLockedUntil(String username) async {
    final account = await (select(
      adminAccounts,
    )..where((row) => row.username.equals(username))).getSingleOrNull();
    final lockedUntil = account?.lockedUntil;
    if (account == null || lockedUntil == null) return null;
    if (DateTime.now().isBefore(lockedUntil)) return lockedUntil;
    await (update(
      adminAccounts,
    )..where((row) => row.id.equals(account.id))).write(
      const AdminAccountsCompanion(
        failedAttempts: Value(0),
        lockedUntil: Value(null),
      ),
    );
    return null;
  }

  /// Records a failed admin login for [username].
  ///
  /// Returns the stored state after the update: [failedAttempts] resets to 0
  /// when [lockedUntil] is set. Unknown usernames are not throttled because
  /// there is no account to protect.
  Future<({int failedAttempts, DateTime? lockedUntil})>
  registerFailedAdminLogin(String username) {
    return transaction(() async {
      final account = await (select(
        adminAccounts,
      )..where((row) => row.username.equals(username))).getSingleOrNull();
      if (account == null) {
        return (failedAttempts: 0, lockedUntil: null);
      }
      final now = DateTime.now();
      var attempts = account.failedAttempts;
      var lockedUntil = account.lockedUntil;
      if (lockedUntil != null && !now.isBefore(lockedUntil)) {
        attempts = 0;
        lockedUntil = null;
      }
      if (lockedUntil != null) {
        return (failedAttempts: attempts, lockedUntil: lockedUntil);
      }
      attempts++;
      if (attempts >= 5) {
        attempts = 0;
        lockedUntil = now.add(const Duration(minutes: 5));
      }
      await (update(
        adminAccounts,
      )..where((row) => row.id.equals(account.id))).write(
        AdminAccountsCompanion(
          failedAttempts: Value(attempts),
          lockedUntil: Value(lockedUntil),
        ),
      );
      return (failedAttempts: attempts, lockedUntil: lockedUntil);
    });
  }

  /// Resets the failed login counter after a successful admin login.
  Future<void> clearAdminLoginFailures(String username) async {
    await (update(
      adminAccounts,
    )..where((row) => row.username.equals(username))).write(
      const AdminAccountsCompanion(
        failedAttempts: Value(0),
        lockedUntil: Value(null),
      ),
    );
  }

  @override
  int get schemaVersion => schemaVersionNumber;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) async {
        await m.createAll();
      },
      onUpgrade: (m, from, to) async {
        if (from < 2) {
          await m.createTable(inventoryMovements);
          await m.createTable(storeSettings);
        }
        if (from < 3) {
          await m.addColumn(transactions, transactions.status);
          await m.addColumn(transactions, transactions.refundedAt);
        }
        if (from < 4) {
          // SQLite cannot add a UNIQUE column with ALTER TABLE. Add it as
          // nullable first, then enforce uniqueness with a unique index.
          await customStatement(
            'ALTER TABLE products ADD COLUMN barcode TEXT NULL',
          );
          await customStatement(
            'CREATE UNIQUE INDEX products_barcode_unique ON products (barcode)',
          );
          await m.addColumn(products, products.wholesalePrice);
          await m.addColumn(products, products.isFavorite);
          await m.addColumn(transactions, transactions.note);
          await m.addColumn(transactionItems, transactionItems.costPrice);
          await m.createTable(heldTransactions);
        }
        if (from < 5) {
          await m.addColumn(
            transactionItems,
            transactionItems.originalUnitPrice,
          );
        }
        if (from < 6) {
          await m.createTable(suppliers);
          await m.createTable(purchases);
          await m.createTable(purchaseItems);
          await m.createTable(supplierPayments);
        }
        if (from < 7) {
          await m.addColumn(transactionItems, transactionItems.discountAmount);
        }
        if (from < 8) {
          await m.createTable(expenses);
        }
        if (from < 9) {
          await m.addColumn(products, products.expirationDate);
        }
        if (from < 10) {
          await m.addColumn(products, products.variantGroup);
          await m.addColumn(products, products.variantLabel);
          await m.addColumn(products, products.imagePath);
        }
        if (from < 11) {
          await m.addColumn(transactionItems, transactionItems.categoryName);
          await customStatement('''
            UPDATE transaction_items
            SET category_name = COALESCE((
              SELECT categories.name
              FROM products
              JOIN categories ON categories.id = products.category_id
              WHERE products.id = transaction_items.product_id
            ), '')
            WHERE category_name = ''
          ''');
        }
        if (from < 13) {
          await m.addColumn(purchases, purchases.creditApplied);
          await m.createTable(supplierCredits);
          await m.createTable(supplierCreditApplications);
          await customStatement('''
            INSERT INTO supplier_credits (
              supplier_id,
              purchase_id,
              amount,
              remaining_amount,
              note
            )
            SELECT supplier_id, id, paid_amount - total, paid_amount - total,
              'Kredit supplier dari retur sebelum pembaruan'
            FROM purchases
            WHERE status = 'DITERIMA' AND paid_amount > total
          ''');
        }
        if (from < 14) {
          await m.addColumn(adminAccounts, adminAccounts.failedAttempts);
          await m.addColumn(adminAccounts, adminAccounts.lockedUntil);
        }
        if (from < 15) {
          await customStatement(
            'CREATE INDEX IF NOT EXISTS transactions_created_at_idx '
            'ON transactions (created_at)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS transaction_items_transaction_id_idx '
            'ON transaction_items (transaction_id)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS purchases_created_at_idx '
            'ON purchases (created_at)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS expenses_created_at_idx '
            'ON expenses (created_at)',
          );
        }
      },
    );
  }

  Future<void> seedInitialData() => transaction(_seedInitialData);

  Future<void> resetToInitialData() async {
    await transaction(() async {
      await _clearAllData();
      await _seedInitialData();
    });
  }

  Future<void> _clearAllData() async {
    await delete(supplierCreditApplications).go();
    await delete(supplierCredits).go();
    await delete(purchaseItems).go();
    await delete(supplierPayments).go();
    await delete(purchases).go();
    await delete(transactionItems).go();
    await delete(inventoryMovements).go();
    await delete(transactions).go();
    await delete(heldTransactions).go();
    await delete(products).go();
    await delete(categories).go();
    await delete(suppliers).go();
    await delete(storeSettings).go();
    await delete(adminAccounts).go();
    await delete(expenses).go();
  }

  Future<void> _seedInitialData() async {
    if (await storeSettings.count().getSingle() == 0) {
      await into(
        storeSettings,
      ).insert(StoreSettingsCompanion.insert(id: const Value(1)));
    }

    if (await products.count().getSingle() == 0 &&
        await categories.count().getSingle() == 0) {
      const categoryNames = [
        'Sembako',
        'Minuman',
        'Makanan Instan',
        'Susu & Dairy',
        'Snack',
        'Perawatan Rumah',
        'Perawatan Diri',
      ];
      final categoryIds = <String, int>{};
      for (final name in categoryNames) {
        final existing = await (select(
          categories,
        )..where((tbl) => tbl.name.equals(name))).getSingleOrNull();
        categoryIds[name] =
            existing?.id ??
            await into(
              categories,
            ).insert(CategoriesCompanion.insert(name: name));
      }

      const sampleProducts = [
        (
          sku: 'DEMO-SEM-001',
          name: 'Beras Setra Ramos 5 kg',
          category: 'Sembako',
          cost: 67500,
          price: 72500,
          stock: 18,
        ),
        (
          sku: 'DEMO-SEM-002',
          name: 'Minyak Goreng 1 L',
          category: 'Sembako',
          cost: 16500,
          price: 18900,
          stock: 24,
        ),
        (
          sku: 'DEMO-SEM-003',
          name: 'Gula Pasir 1 kg',
          category: 'Sembako',
          cost: 15800,
          price: 18000,
          stock: 20,
        ),
        (
          sku: 'DEMO-MIN-001',
          name: 'Air Mineral 600 ml',
          category: 'Minuman',
          cost: 2500,
          price: 3500,
          stock: 48,
        ),
        (
          sku: 'DEMO-MIN-002',
          name: 'Teh Botol 350 ml',
          category: 'Minuman',
          cost: 3500,
          price: 5000,
          stock: 36,
        ),
        (
          sku: 'DEMO-INS-001',
          name: 'Mi Instan Goreng',
          category: 'Makanan Instan',
          cost: 2700,
          price: 3500,
          stock: 60,
        ),
        (
          sku: 'DEMO-INS-002',
          name: 'Mi Instan Kuah Ayam',
          category: 'Makanan Instan',
          cost: 2600,
          price: 3500,
          stock: 54,
        ),
        (
          sku: 'DEMO-DAI-001',
          name: 'Susu UHT Full Cream 1 L',
          category: 'Susu & Dairy',
          cost: 17500,
          price: 21500,
          stock: 12,
        ),
        (
          sku: 'DEMO-DAI-002',
          name: 'Keju Cheddar 170 g',
          category: 'Susu & Dairy',
          cost: 18500,
          price: 23000,
          stock: 9,
        ),
        (
          sku: 'DEMO-SNK-001',
          name: 'Biskuit Cokelat 120 g',
          category: 'Snack',
          cost: 7500,
          price: 10000,
          stock: 18,
        ),
        (
          sku: 'DEMO-SNK-002',
          name: 'Keripik Kentang 68 g',
          category: 'Snack',
          cost: 8500,
          price: 11500,
          stock: 15,
        ),
        (
          sku: 'DEMO-RMH-001',
          name: 'Deterjen Bubuk 800 g',
          category: 'Perawatan Rumah',
          cost: 17500,
          price: 22000,
          stock: 10,
        ),
        (
          sku: 'DEMO-RMH-002',
          name: 'Sabun Cuci Piring 700 ml',
          category: 'Perawatan Rumah',
          cost: 12500,
          price: 16000,
          stock: 11,
        ),
        (
          sku: 'DEMO-DIR-001',
          name: 'Sabun Mandi 90 g',
          category: 'Perawatan Diri',
          cost: 3500,
          price: 5000,
          stock: 30,
        ),
        (
          sku: 'DEMO-DIR-002',
          name: 'Sampo Sachet 12 ml',
          category: 'Perawatan Diri',
          cost: 1000,
          price: 1500,
          stock: 40,
        ),
      ];

      await batch((batch) {
        batch.insertAll(
          products,
          sampleProducts.map((item) {
            return ProductsCompanion.insert(
              sku: item.sku,
              name: item.name,
              categoryId: categoryIds[item.category]!,
              costPrice: item.cost,
              salePrice: item.price,
              stock: Value(item.stock),
              minimumStock: const Value(5),
              description: const Value('Data contoh untuk uji coba'),
            );
          }).toList(),
        );
      });
    }
  }

  /// Ensures operational settings exist without inserting sample products.
  Future<void> ensureStoreSettings() async {
    await transaction(() async {
      if (await storeSettings.count().getSingle() == 0) {
        await into(
          storeSettings,
        ).insert(StoreSettingsCompanion.insert(id: const Value(1)));
      }
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final directory = await getApplicationSupportDirectory();
    await migrateLegacyDatabase(targetDirectory: directory);
    final file = File(p.join(directory.path, 'kasir_local.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

/// Copies the database created by the template identity
/// (`%APPDATA%\com.example\flutter_pos`) into the current application support
/// directory when the new location does not have a database yet.
///
/// The copy keeps the legacy folder untouched so it can still be used as a
/// fallback, and the SQLite write-ahead log files are copied together with the
/// main database file.
Future<void> migrateLegacyDatabase({
  required Directory targetDirectory,
  Directory? legacyDirectory,
}) async {
  final target = File(p.join(targetDirectory.path, 'kasir_local.sqlite'));
  if (await target.exists()) return;

  final legacy = legacyDirectory ?? _legacyDatabaseDirectory();
  if (legacy == null || p.equals(legacy.path, targetDirectory.path)) return;
  final legacyFile = File(p.join(legacy.path, 'kasir_local.sqlite'));
  if (!await legacyFile.exists()) return;

  await targetDirectory.create(recursive: true);
  for (final suffix in const ['', '-wal', '-shm']) {
    final source = File('${legacyFile.path}$suffix');
    if (await source.exists()) {
      await source.copy('${target.path}$suffix');
    }
  }
}

Directory? _legacyDatabaseDirectory() {
  final appData = Platform.environment['APPDATA'];
  if (appData == null || appData.isEmpty) return null;
  return Directory(p.join(appData, 'com.example', 'flutter_pos'));
}
