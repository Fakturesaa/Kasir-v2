import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:flutter_pos/core/database/app_database.dart';

void main() {
  late Directory root;
  late Directory legacy;
  late Directory target;

  setUp(() {
    root = Directory.systemTemp.createTempSync('kasir_migration_');
    legacy = Directory(p.join(root.path, 'com.example', 'flutter_pos'))
      ..createSync(recursive: true);
    target = Directory(p.join(root.path, 'Kasir V2', 'Kasir POS'));
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  test('copies the legacy database and its journal files', () async {
    File(p.join(legacy.path, 'kasir_local.sqlite')).writeAsStringSync('db');
    File(
      p.join(legacy.path, 'kasir_local.sqlite-wal'),
    ).writeAsStringSync('wal');
    File(
      p.join(legacy.path, 'kasir_local.sqlite-shm'),
    ).writeAsStringSync('shm');

    await migrateLegacyDatabase(
      targetDirectory: target,
      legacyDirectory: legacy,
    );

    expect(
      File(p.join(target.path, 'kasir_local.sqlite')).readAsStringSync(),
      'db',
    );
    expect(
      File(p.join(target.path, 'kasir_local.sqlite-wal')).readAsStringSync(),
      'wal',
    );
    expect(
      File(p.join(target.path, 'kasir_local.sqlite-shm')).readAsStringSync(),
      'shm',
    );
    // The legacy folder stays untouched as a fallback.
    expect(
      File(p.join(legacy.path, 'kasir_local.sqlite')).existsSync(),
      isTrue,
    );
  });

  test('keeps an existing target database untouched', () async {
    target.createSync(recursive: true);
    File(p.join(target.path, 'kasir_local.sqlite')).writeAsStringSync('baru');
    File(p.join(legacy.path, 'kasir_local.sqlite')).writeAsStringSync('lama');

    await migrateLegacyDatabase(
      targetDirectory: target,
      legacyDirectory: legacy,
    );

    expect(
      File(p.join(target.path, 'kasir_local.sqlite')).readAsStringSync(),
      'baru',
    );
  });

  test('does nothing when there is no legacy database', () async {
    File(p.join(legacy.path, 'other.txt')).writeAsStringSync('x');

    await migrateLegacyDatabase(
      targetDirectory: target,
      legacyDirectory: legacy,
    );

    expect(Directory(target.path).existsSync(), isFalse);
  });

  test(
    'does nothing when legacy and target point to the same folder',
    () async {
      File(p.join(legacy.path, 'kasir_local.sqlite')).writeAsStringSync('db');

      await migrateLegacyDatabase(
        targetDirectory: legacy,
        legacyDirectory: legacy,
      );

      expect(
        File(p.join(legacy.path, 'kasir_local.sqlite')).readAsStringSync(),
        'db',
      );
    },
  );
}
