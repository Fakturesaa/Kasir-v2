import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_pos/core/database/app_database.dart';

void main() {
  test(
    'version 13 upgrade preserves data and migrates outstanding supplier credit',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'kasir-db-upgrade-',
      );
      final file = File(p.join(directory.path, 'legacy.sqlite'));
      final oldDatabase = AppDatabase.forTesting(NativeDatabase(file));
      var oldDatabaseClosed = false;
      addTearDown(() async {
        if (!oldDatabaseClosed) await oldDatabase.close();
        await directory.delete(recursive: true);
      });

      await oldDatabase.seedInitialData();
      await (oldDatabase.update(
        oldDatabase.storeSettings,
      )..where((row) => row.id.equals(1))).write(
        const StoreSettingsCompanion(storeName: Value('Nama Sebelumnya')),
      );
      await oldDatabase
          .into(oldDatabase.adminAccounts)
          .insert(
            AdminAccountsCompanion.insert(
              username: 'admin-lama',
              passwordHash: 'hash',
              passwordSalt: 'salt',
            ),
          );
      final product = await (oldDatabase.select(
        oldDatabase.products,
      )..where((row) => row.sku.equals('DEMO-SEM-001'))).getSingle();
      await oldDatabase.createSale(
        transactionNumber: 'POS-OLD-001',
        quantities: {product.id: 1},
        discount: 0,
        paidAmount: product.salePrice,
        paymentMethod: 'Tunai',
      );
      final supplierId = await oldDatabase
          .into(oldDatabase.suppliers)
          .insert(SuppliersCompanion.insert(name: 'Supplier Lama'));
      await oldDatabase
          .into(oldDatabase.purchases)
          .insert(
            PurchasesCompanion.insert(
              purchaseNumber: 'PO-OLD-001',
              supplierId: supplierId,
              total: 40000,
              paidAmount: const Value(50000),
            ),
          );

      await oldDatabase.customStatement(
        'DROP TABLE supplier_credit_applications',
      );
      await oldDatabase.customStatement('DROP TABLE supplier_credits');
      await oldDatabase.customStatement(
        'ALTER TABLE purchases DROP COLUMN credit_applied',
      );
      // The schema is created at the latest version, so strip the columns
      // added after version 12 before pretending this file is a v12 database.
      await oldDatabase.customStatement(
        'ALTER TABLE admin_accounts DROP COLUMN failed_attempts',
      );
      await oldDatabase.customStatement(
        'ALTER TABLE admin_accounts DROP COLUMN locked_until',
      );
      await oldDatabase.customStatement(
        'DROP INDEX transactions_created_at_idx',
      );
      await oldDatabase.customStatement(
        'DROP INDEX transaction_items_transaction_id_idx',
      );
      await oldDatabase.customStatement('DROP INDEX purchases_created_at_idx');
      await oldDatabase.customStatement('DROP INDEX expenses_created_at_idx');
      await oldDatabase.customStatement('PRAGMA user_version = 12');
      await oldDatabase.close();
      oldDatabaseClosed = true;
      final upgradedDatabase = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(upgradedDatabase.close);

      final products = await upgradedDatabase
          .select(upgradedDatabase.products)
          .get();
      final store = await upgradedDatabase
          .select(upgradedDatabase.storeSettings)
          .getSingle();
      final admin = await upgradedDatabase
          .select(upgradedDatabase.adminAccounts)
          .getSingle();
      final transaction = await upgradedDatabase
          .select(upgradedDatabase.transactions)
          .getSingle();
      final supplierCredit = await upgradedDatabase
          .select(upgradedDatabase.supplierCredits)
          .getSingle();
      final performanceIndexes = await upgradedDatabase
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name IN ('transactions_created_at_idx', "
            "'transaction_items_transaction_id_idx', "
            "'purchases_created_at_idx', 'expenses_created_at_idx')",
          )
          .get();

      expect(products, hasLength(15));
      expect(store.storeName, 'Nama Sebelumnya');
      expect(admin.username, 'admin-lama');
      expect(admin.failedAttempts, 0);
      expect(admin.lockedUntil, equals(null));
      expect(transaction.transactionNumber, 'POS-OLD-001');
      expect(supplierCredit.amount, 10000);
      expect(supplierCredit.remainingAmount, 10000);
      expect(
        performanceIndexes.map((row) => row.read<String>('name')),
        containsAll([
          'transactions_created_at_idx',
          'transaction_items_transaction_id_idx',
          'purchases_created_at_idx',
          'expenses_created_at_idx',
        ]),
      );
    },
  );
}
