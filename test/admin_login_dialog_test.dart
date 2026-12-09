import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pos/core/database/app_database.dart';
import 'package:flutter_pos/features/authentication/presentation/admin_login_dialog.dart';
import 'package:flutter_pos/shared/providers.dart';

Future<void> _waitForResult(
  WidgetTester tester,
  bool Function() isComplete,
) async {
  for (var attempt = 0; attempt < 300; attempt++) {
    if (isComplete()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
  final error = find.textContaining('Login gagal diproses');
  if (error.evaluate().isNotEmpty) {
    fail('Login menampilkan error: ${tester.widget<Text>(error.first).data}');
  }
  fail('Login admin tidak selesai dalam 30 detik');
}

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  testWidgets('admin setup and login finish without blocking the UI', (
    tester,
  ) async {
    bool? dialogResult;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    dialogResult = await showDialog<bool>(
                      context: context,
                      builder: (_) => const AdminLoginDialog(),
                    );
                  },
                  child: const Text('Open admin'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open admin'));
    await tester.pumpAndSettle();
    expect(find.text('Setup Admin Pertama'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'admin');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.text('Buat Admin'));
    await _waitForResult(tester, () => dialogResult != null);
    expect(dialogResult, isTrue);
    expect(await database.select(database.adminAccounts).get(), hasLength(1));

    await tester.tap(find.text('Open admin'));
    await tester.pumpAndSettle();
    expect(find.text('Login Admin'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'admin');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    dialogResult = null;
    await tester.tap(find.text('Masuk'));
    await _waitForResult(tester, () => dialogResult != null);
    expect(dialogResult, isTrue);
  });
}
