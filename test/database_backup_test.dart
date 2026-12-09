import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_pos/core/database/app_database.dart';

void main() {
  test('creates and validates a consistent SQLite snapshot', () async {
    final directory = await Directory.systemTemp.createTemp('kasir-backup-');
    final source = File(p.join(directory.path, 'source.sqlite'));
    final backup = File(p.join(directory.path, 'backup.sqlite'));
    final database = AppDatabase.forTesting(NativeDatabase(source));
    var databaseClosed = false;
    addTearDown(() async {
      if (!databaseClosed) await database.close();
      await directory.delete(recursive: true);
    });

    await database.seedInitialData();
    await database.createBackupSnapshot(backup);
    await AppDatabase.validateBackup(backup);
    await database.close();
    databaseClosed = true;

    final restored = AppDatabase.forTesting(NativeDatabase(backup));
    addTearDown(restored.close);
    expect(await restored.select(restored.products).get(), hasLength(15));
  });

  test('rejects a corrupt SQLite backup', () async {
    final directory = await Directory.systemTemp.createTemp('kasir-backup-');
    final backup = File(p.join(directory.path, 'invalid.sqlite'));
    addTearDown(() => directory.delete(recursive: true));
    await backup.writeAsBytes([0, 1, 2, 3, 4, 5]);

    await expectLater(AppDatabase.validateBackup(backup), throwsA(anything));
  });

  test('rejects a backup that hides database triggers', () async {
    final directory = await Directory.systemTemp.createTemp('kasir-backup-');
    final backup = File(p.join(directory.path, 'trigger.sqlite'));
    final database = AppDatabase.forTesting(NativeDatabase(backup));
    var closed = false;
    addTearDown(() async {
      if (!closed) await database.close();
      await directory.delete(recursive: true);
    });

    await database.seedInitialData();
    await database.customStatement(
      'CREATE TRIGGER hidden_change AFTER INSERT ON products '
      'BEGIN UPDATE products SET stock = stock; END',
    );
    await database.close();
    closed = true;

    await expectLater(
      AppDatabase.validateBackup(backup),
      throwsA(isA<StateError>()),
    );
  });
}
