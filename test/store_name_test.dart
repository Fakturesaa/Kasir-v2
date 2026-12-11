import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_pos/core/database/app_database.dart';
import 'package:flutter_pos/shared/providers.dart';
import 'package:flutter_pos/shared/widgets/store_name_text.dart';

void main() {
  testWidgets('store name label updates when settings are changed', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.ensureStoreSettings();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: const MaterialApp(home: Scaffold(body: StoreNameText())),
      ),
    );
    await tester.pump();
    expect(find.text('Toko Saya'), findsOneWidget);

    await (database.update(database.storeSettings)
          ..where((setting) => setting.id.equals(1)))
        .write(const StoreSettingsCompanion(storeName: Value('Toko Makmur')));
    await tester.pumpAndSettle();

    expect(find.text('Toko Makmur'), findsOneWidget);
    expect(find.text('JTE Mart'), findsNothing);
    expect(find.text('Toko Saya'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
