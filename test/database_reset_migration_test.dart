import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_pos/core/database/app_database.dart';

class _Version11Database extends AppDatabase {
  _Version11Database(super.e) : super.forTesting();

  @override
  int get schemaVersion => 11;
}

void main() {
  test(
    'version 12 upgrade preserves existing store and transaction data',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'kasir-db-reset-',
      );
      final file = File(p.join(directory.path, 'legacy.sqlite'));
      final oldDatabase = _Version11Database(NativeDatabase(file));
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

      expect(products, hasLength(15));
      expect(store.storeName, 'Nama Sebelumnya');
      expect(admin.username, 'admin-lama');
      expect(transaction.transactionNumber, 'POS-OLD-001');
    },
  );
}
