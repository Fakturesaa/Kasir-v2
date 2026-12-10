import 'package:drift/native.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pos/core/database/app_database.dart';
import 'package:flutter_pos/core/utils/sales_analytics.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('empty database receives the default catalog once', () async {
    await database.seedInitialData();

    final products = await database.select(database.products).get();
    final categories = await database.select(database.categories).get();

    expect(products, hasLength(15));
    expect(categories, hasLength(7));
    expect(products.any((product) => product.sku == 'DEMO-SEM-001'), isTrue);
    expect(products.every((product) => product.stock > 0), isTrue);
    final productsPerCategory =
        categories
            .map(
              (category) => products
                  .where((product) => product.categoryId == category.id)
                  .length,
            )
            .toList()
          ..sort();
    expect(productsPerCategory, [2, 2, 2, 2, 2, 2, 3]);
    for (final category in categories) {
      expect(
        products.any((product) => product.categoryId == category.id),
        isTrue,
        reason: '${category.name} should have at least one product',
      );
    }
    expect(
      (await database.select(database.storeSettings).getSingle()).storeName,
      'Toko Saya',
    );

    await database.seedInitialData();
    expect(await database.select(database.products).get(), hasLength(15));
  });

  test(
    'normal startup creates settings without inserting sample products',
    () async {
      await database.ensureStoreSettings();

      expect(await database.select(database.storeSettings).get(), hasLength(1));
      expect(await database.select(database.products).get(), isEmpty);
      expect(await database.select(database.categories).get(), isEmpty);
    },
  );

  test(
    'reset clears local business data and restores default catalog',
    () async {
      await database.seedInitialData();
      final product = await (database.select(
        database.products,
      )..where((row) => row.sku.equals('DEMO-SEM-001'))).getSingle();

      await database
          .into(database.adminAccounts)
          .insert(
            AdminAccountsCompanion.insert(
              username: 'admin-lama',
              passwordHash: 'hash',
              passwordSalt: 'salt',
            ),
          );
      await (database.update(database.storeSettings)
            ..where((row) => row.id.equals(1)))
          .write(const StoreSettingsCompanion(storeName: Value('Toko Lama')));
      await database.createSale(
        transactionNumber: 'POS-OLD-001',
        quantities: {product.id: 1},
        discount: 0,
        paidAmount: 100000,
        paymentMethod: 'Tunai',
      );
      await database.recordExpense(
        category: 'Operasional',
        description: 'Data lama',
        amount: 10000,
      );

      await database.resetToInitialData();

      expect(await database.select(database.adminAccounts).get(), isEmpty);
      expect(await database.select(database.transactions).get(), isEmpty);
      expect(await database.select(database.transactionItems).get(), isEmpty);
      expect(await database.select(database.expenses).get(), isEmpty);
      expect(
        (await database.select(database.storeSettings).getSingle()).storeName,
        'Toko Saya',
      );
      expect(await database.select(database.products).get(), hasLength(15));
      final restoredProduct = await (database.select(
        database.products,
      )..where((row) => row.sku.equals('DEMO-SEM-001'))).getSingle();
      expect(restoredProduct.stock, 18);
    },
  );

  test('product expiration date persists', () async {
    await database.seedInitialData();
    final product = await (database.select(
      database.products,
    )..where((tbl) => tbl.sku.equals('DEMO-SEM-001'))).getSingle();
    final expiry = DateTime(2027, 5, 14);
    await (database.update(
      database.products,
    )..where((tbl) => tbl.id.equals(product.id))).write(
      ProductsCompanion(
        expirationDate: Value(expiry),
        variantGroup: const Value('Ukuran'),
        variantLabel: const Value('500 ml'),
        imagePath: const Value('C:/products/demo.png'),
      ),
    );
    final saved = await (database.select(
      database.products,
    )..where((tbl) => tbl.id.equals(product.id))).getSingle();
    expect(saved.expirationDate, expiry);
    expect(saved.variantGroup, 'Ukuran');
    expect(saved.variantLabel, '500 ml');
    expect(saved.imagePath, 'C:/products/demo.png');
  });

  test('held transactions persist and can be removed after resuming', () async {
    await database.seedInitialData();
    final product = await (database.select(
      database.products,
    )..where((tbl) => tbl.sku.equals('DEMO-SEM-001'))).getSingle();

    final holdId = await database.holdSale(
      name: 'Pesanan pelanggan A',
      note: 'Ambil setelah makan siang',
      quantities: {product.id: 2},
    );
    final held = await database.getHeldSales();

    expect(held, hasLength(1));
    expect(held.single.id, holdId);
    expect(held.single.name, 'Pesanan pelanggan A');
    expect(held.single.note, 'Ambil setelah makan siang');
    expect(held.single.itemsJson, contains('"${product.id}":2'));

    await database.deleteHeldSale(holdId);
    expect(await database.getHeldSales(), isEmpty);
  });

  test('sale is atomic and stock can be restored by refund', () async {
    await database.seedInitialData();
    final product = await (database.select(
      database.products,
    )..where((tbl) => tbl.sku.equals('DEMO-SEM-001'))).getSingle();

    final receipt = await database.createSale(
      transactionNumber: 'POS-TEST-001',
      quantities: {product.id: 2},
      discount: 2500,
      paidAmount: 150000,
      paymentMethod: 'Tunai',
      note: 'Pelanggan meminta struk digital',
    );

    expect(receipt.subtotal, product.salePrice * 2);
    expect(receipt.discount, 2500);
    expect(receipt.note, 'Pelanggan meminta struk digital');
    expect(receipt.items.single.product.id, product.id);

    final sold = await (database.select(
      database.products,
    )..where((tbl) => tbl.id.equals(product.id))).getSingle();
    expect(sold.stock, product.stock - 2);

    final sale =
        await (database.select(database.transactions)
              ..where((tbl) => tbl.transactionNumber.equals('POS-TEST-001')))
            .getSingle();
    expect(sale.discount, 2500);
    expect(sale.note, 'Pelanggan meminta struk digital');
    final soldItem = await (database.select(
      database.transactionItems,
    )..where((tbl) => tbl.transactionId.equals(sale.id))).getSingle();
    expect(soldItem.costPrice, product.costPrice);
    final originalCategory = await (database.select(
      database.categories,
    )..where((tbl) => tbl.id.equals(product.categoryId))).getSingle();
    expect(soldItem.categoryName, originalCategory.name);
    await (database.update(database.categories)
          ..where((tbl) => tbl.id.equals(product.categoryId)))
        .write(CategoriesCompanion(name: const Value('Kategori Baru')));
    final unchangedSaleItem = await (database.select(
      database.transactionItems,
    )..where((tbl) => tbl.id.equals(soldItem.id))).getSingle();
    expect(unchangedSaleItem.categoryName, originalCategory.name);

    expect(
      calculateSalesGrossProfit([sale], [soldItem]),
      soldItem.lineTotal - soldItem.costPrice * soldItem.quantity - 2500,
    );

    await database.refundSale(sale.id);
    final refunded = await (database.select(
      database.products,
    )..where((tbl) => tbl.id.equals(product.id))).getSingle();
    final refundedSale = await (database.select(
      database.transactions,
    )..where((tbl) => tbl.id.equals(sale.id))).getSingle();
    expect(refunded.stock, product.stock);
    expect(refundedSale.status, 'REFUND');
  });

  test('sale rejects quantity above current stock', () async {
    await database.seedInitialData();
    final product = await (database.select(
      database.products,
    )..where((tbl) => tbl.sku.equals('DEMO-SEM-001'))).getSingle();

    await expectLater(
      database.createSale(
        transactionNumber: 'POS-TEST-STOCK',
        quantities: {product.id: product.stock + 1},
        discount: 0,
        paidAmount: 1000000,
        paymentMethod: 'Tunai',
      ),
      throwsStateError,
    );
  });

  test('custom sale price stores both charged and catalog prices', () async {
    await database.seedInitialData();
    final product = await (database.select(
      database.products,
    )..where((tbl) => tbl.sku.equals('DEMO-SEM-001'))).getSingle();
    final customPrice = product.salePrice + 1250;

    final receipt = await database.createSale(
      transactionNumber: 'POS-TEST-CUSTOM-PRICE',
      quantities: {product.id: 1},
      discount: 0,
      paidAmount: 1000000,
      paymentMethod: 'Tunai',
      priceOverrides: {product.id: customPrice},
      itemDiscountPercent: {product.id: 10},
    );

    final sale =
        await (database.select(database.transactions)..where(
              (tbl) => tbl.transactionNumber.equals('POS-TEST-CUSTOM-PRICE'),
            ))
            .getSingle();
    final item = await (database.select(
      database.transactionItems,
    )..where((tbl) => tbl.transactionId.equals(sale.id))).getSingle();
    final discount = (customPrice / 10).round();
    expect(receipt.total, customPrice - discount);
    expect(receipt.discount, discount);
    expect(item.unitPrice, customPrice);
    expect(item.originalUnitPrice, product.salePrice);
    expect(item.discountAmount, discount);
    expect(item.lineTotal, customPrice - discount);
  });

  test(
    'supplier purchase updates stock, tracks debt, and accepts returns',
    () async {
      await database.seedInitialData();
      final supplierId = await database
          .into(database.suppliers)
          .insert(SuppliersCompanion.insert(name: 'Supplier Uji'));
      final product = await (database.select(
        database.products,
      )..where((tbl) => tbl.sku.equals('DEMO-SEM-001'))).getSingle();
      final secondProduct = await (database.select(
        database.products,
      )..where((tbl) => tbl.sku.equals('DEMO-MIN-001'))).getSingle();

      await database.recordPurchaseBatch(
        purchaseNumber: 'PO-TEST-001',
        supplierId: supplierId,
        items: [
          (productId: product.id, quantity: 4, unitCost: 10000),
          (productId: secondProduct.id, quantity: 2, unitCost: 5000),
        ],
        paidAmount: 10000,
      );
      final purchase = await (database.select(
        database.purchases,
      )..where((tbl) => tbl.purchaseNumber.equals('PO-TEST-001'))).getSingle();
      final stocked = await (database.select(
        database.products,
      )..where((tbl) => tbl.id.equals(product.id))).getSingle();
      expect(stocked.stock, product.stock + 4);
      expect(stocked.costPrice, 10000);
      expect(purchase.total, 50000);
      expect(purchase.total - purchase.paidAmount, 40000);

      await database.paySupplierDebt(purchaseId: purchase.id, amount: 40000);
      final purchaseItem =
          await (database.select(database.purchaseItems)..where(
                (tbl) =>
                    tbl.purchaseId.equals(purchase.id) &
                    tbl.productId.equals(product.id),
              ))
              .getSingle();
      await database.returnPurchaseItems(
        purchaseItemId: purchaseItem.id,
        quantity: 1,
        note: 'Barang rusak',
      );
      final afterReturn = await (database.select(
        database.products,
      )..where((tbl) => tbl.id.equals(product.id))).getSingle();
      final updatedPurchase = await (database.select(
        database.purchases,
      )..where((tbl) => tbl.id.equals(purchase.id))).getSingle();
      expect(afterReturn.stock, product.stock + 3);
      expect(updatedPurchase.total, 40000);
      expect(updatedPurchase.paidAmount, 50000);
      expect(supplierPurchaseDue(updatedPurchase), 0);
      final credit = await database
          .select(database.supplierCredits)
          .getSingle();
      expect(credit.supplierId, supplierId);
      expect(credit.purchaseId, purchase.id);
      expect(credit.amount, 10000);
      expect(credit.remainingAmount, 10000);

      await database.recordPurchaseBatch(
        purchaseNumber: 'PO-TEST-002',
        supplierId: supplierId,
        items: [(productId: secondProduct.id, quantity: 1, unitCost: 25000)],
        paidAmount: 5000,
      );
      final nextPurchase = await (database.select(
        database.purchases,
      )..where((row) => row.purchaseNumber.equals('PO-TEST-002'))).getSingle();
      expect(nextPurchase.creditApplied, 10000);
      expect(
        nextPurchase.total -
            nextPurchase.paidAmount -
            nextPurchase.creditApplied,
        10000,
      );
      expect(supplierPurchaseDue(nextPurchase), 10000);
      expect(
        (await database.select(database.supplierCredits).getSingle())
            .remainingAmount,
        0,
      );
      final creditApplication = await database
          .select(database.supplierCreditApplications)
          .getSingle();
      expect(creditApplication.purchaseId, nextPurchase.id);
      expect(creditApplication.amount, 10000);
      final secondStock = await (database.select(
        database.products,
      )..where((tbl) => tbl.id.equals(secondProduct.id))).getSingle();
      expect(secondStock.stock, secondProduct.stock + 3);
    },
  );

  test(
    'operational expenses are stored with real amounts and category',
    () async {
      await database.recordExpense(
        category: 'Operasional',
        description: 'Tagihan listrik',
        amount: 275000,
        note: 'Bulan berjalan',
      );
      final saved = await database.select(database.expenses).getSingle();
      await database.updateExpense(
        expenseId: saved.id,
        category: 'Listrik & air',
        description: 'Tagihan listrik toko',
        amount: 300000,
        note: 'Diperbarui',
      );
      final expenses = await database.select(database.expenses).get();
      expect(expenses, hasLength(1));
      expect(expenses.single.amount, 300000);
      expect(expenses.single.description, 'Tagihan listrik toko');
      expect(expenses.single.category, 'Listrik & air');
      expect(expenses.single.note, 'Diperbarui');
      await database.deleteExpense(saved.id);
      expect(await database.select(database.expenses).get(), isEmpty);
    },
  );

  test(
    'supplier contact details can be updated without losing its record',
    () async {
      final id = await database
          .into(database.suppliers)
          .insert(SuppliersCompanion.insert(name: 'Supplier Awal'));
      await database.updateSupplier(
        supplierId: id,
        name: 'Supplier Baru',
        contactName: 'Rina',
        phone: '08123456789',
        address: 'Jl. Pasar No. 1',
      );
      final supplier = await (database.select(
        database.suppliers,
      )..where((row) => row.id.equals(id))).getSingle();
      expect(supplier.name, 'Supplier Baru');
      expect(supplier.contactName, 'Rina');
      expect(supplier.phone, '08123456789');
      expect(supplier.address, 'Jl. Pasar No. 1');
    },
  );

  test('purchase order waits for approval before increasing stock', () async {
    await database.seedInitialData();
    final supplierId = await database
        .into(database.suppliers)
        .insert(SuppliersCompanion.insert(name: 'PO Supplier'));
    final product = await (database.select(
      database.products,
    )..where((tbl) => tbl.sku.equals('DEMO-SEM-001'))).getSingle();
    await database.createPurchaseOrder(
      purchaseNumber: 'PO-STATE-001',
      supplierId: supplierId,
      items: [(productId: product.id, quantity: 3, unitCost: 8000)],
      status: 'DRAFT',
    );
    var savedProduct = await (database.select(
      database.products,
    )..where((tbl) => tbl.id.equals(product.id))).getSingle();
    expect(savedProduct.stock, product.stock);
    final po = await (database.select(
      database.purchases,
    )..where((tbl) => tbl.purchaseNumber.equals('PO-STATE-001'))).getSingle();
    expect(po.status, 'DRAFT');

    await expectLater(database.receivePurchaseOrder(po.id), throwsStateError);
    await database.submitPurchaseOrder(po.id);
    var status = await (database.select(
      database.purchases,
    )..where((tbl) => tbl.id.equals(po.id))).getSingle();
    expect(status.status, 'MENUNGGU');
    await database.approvePurchaseOrder(po.id);
    status = await (database.select(
      database.purchases,
    )..where((tbl) => tbl.id.equals(po.id))).getSingle();
    expect(status.status, 'DISETUJUI');
    await database.receivePurchaseOrder(po.id);
    savedProduct = await (database.select(
      database.products,
    )..where((tbl) => tbl.id.equals(product.id))).getSingle();
    final received = await (database.select(
      database.purchases,
    )..where((tbl) => tbl.id.equals(po.id))).getSingle();
    expect(savedProduct.stock, product.stock + 3);
    expect(received.status, 'DITERIMA');
    await expectLater(database.receivePurchaseOrder(po.id), throwsStateError);
  });
}
