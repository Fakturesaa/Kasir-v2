import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_pos/core/database/app_database.dart';
import 'package:flutter_pos/features/authentication/presentation/admin_login_dialog.dart';
import 'package:flutter_pos/shared/providers.dart';

/// Inserts an account that uses the legacy sha256 hash so tests do not pay the
/// PBKDF2 cost for every wrong password.
Future<int> _insertLegacyAccount(
  AppDatabase db, {
  String username = 'admin',
  String password = 'password123',
  int failedAttempts = 0,
  DateTime? lockedUntil,
}) {
  const salt = '0123456789abcdef';
  return db
      .into(db.adminAccounts)
      .insert(
        AdminAccountsCompanion.insert(
          username: username,
          passwordHash: sha256.convert('$salt$password'.codeUnits).toString(),
          passwordSalt: salt,
          failedAttempts: Value(failedAttempts),
          lockedUntil: Value(lockedUntil),
        ),
      );
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() condition) async {
  for (var attempt = 0; attempt < 300; attempt++) {
    if (condition()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  fail('Kondisi tidak terpenuhi dalam 15 detik');
}

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(find.text('Open admin'));
  await tester.pumpAndSettle();
}

Future<void> _submitLogin(
  WidgetTester tester, {
  required String username,
  required String password,
}) async {
  await tester.enterText(find.byType(TextFormField).at(0), username);
  await tester.enterText(find.byType(TextFormField).at(1), password);
  await tester.tap(find.text('Masuk'));
  await tester.pump();
}

void main() {
  group('persisted admin lockout', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('locks the account on the fifth failed attempt', () async {
      await _insertLegacyAccount(db);

      for (var attempt = 1; attempt <= 4; attempt++) {
        final state = await db.registerFailedAdminLogin('admin');
        expect(state.failedAttempts, attempt);
        expect(state.lockedUntil, isNull);
      }
      expect(await db.adminLockedUntil('admin'), isNull);

      final state = await db.registerFailedAdminLogin('admin');
      expect(state.failedAttempts, 0);
      expect(state.lockedUntil, isNotNull);
      expect(
        state.lockedUntil!.difference(DateTime.now()).inSeconds,
        closeTo(const Duration(minutes: 5).inSeconds, 10),
      );
      expect(await db.adminLockedUntil('admin'), isNotNull);

      final stored = await db.select(db.adminAccounts).getSingle();
      expect(stored.failedAttempts, 0);
      expect(stored.lockedUntil, isNotNull);
    });

    test('clears an expired lockout on the next read', () async {
      await _insertLegacyAccount(
        db,
        failedAttempts: 0,
        lockedUntil: DateTime.now().subtract(const Duration(minutes: 1)),
      );

      expect(await db.adminLockedUntil('admin'), isNull);

      final stored = await db.select(db.adminAccounts).getSingle();
      expect(stored.failedAttempts, 0);
      expect(stored.lockedUntil, isNull);
    });

    test('successful login resets the failure counter', () async {
      await _insertLegacyAccount(db, failedAttempts: 3);

      await db.clearAdminLoginFailures('admin');

      final stored = await db.select(db.adminAccounts).getSingle();
      expect(stored.failedAttempts, 0);
      expect(stored.lockedUntil, isNull);
    });

    test('unknown usernames are not tracked', () async {
      await _insertLegacyAccount(db);

      expect(await db.adminLockedUntil('ghost'), isNull);
      final state = await db.registerFailedAdminLogin('ghost');
      expect(state.failedAttempts, 0);
      expect(state.lockedUntil, isNull);
    });
  });

  testWidgets('lockout survives closing and reopening the login dialog', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    // One more failed attempt reaches the five-attempt threshold.
    await _insertLegacyAccount(database, failedAttempts: 4);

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

    await _openDialog(tester);
    await _submitLogin(tester, username: 'admin', password: 'salah');
    await _pumpUntil(
      tester,
      () => find
          .textContaining('sudah mencapai batas percobaan')
          .evaluate()
          .isNotEmpty,
    );
    expect(dialogResult, isNull);
    expect(find.text('Login Admin'), findsOneWidget);

    // Closing the dialog used to drop the lockout state with the widget.
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(dialogResult, isFalse);

    dialogResult = null;
    await _openDialog(tester);
    await _submitLogin(tester, username: 'admin', password: 'password123');
    await _pumpUntil(
      tester,
      () => find
          .textContaining('sudah mencapai batas percobaan')
          .evaluate()
          .isNotEmpty,
    );
    expect(
      dialogResult,
      isNull,
      reason: 'password yang benar tidak boleh lolos selama lockout aktif',
    );
    expect(find.text('Login Admin'), findsOneWidget);
  });

  testWidgets('invalid login feedback does not reveal account existence', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await _insertLegacyAccount(database);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showDialog<bool>(
                    context: context,
                    builder: (_) => const AdminLoginDialog(),
                  ),
                  child: const Text('Open admin'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await _openDialog(tester);
    await _submitLogin(tester, username: 'admin', password: 'wrong');
    await _pumpUntil(
      tester,
      () => find
          .textContaining('Username atau password tidak sesuai')
          .evaluate()
          .isNotEmpty,
    );

    expect(
      find.text(
        'Username atau password tidak sesuai. Jika sudah mencapai batas '
        'percobaan, tunggu 5 menit sebelum mencoba lagi.',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
