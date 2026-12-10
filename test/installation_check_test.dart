import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:flutter_pos/core/utils/installation_check.dart';

Directory _createBundle({bool includeSqlite = true}) {
  final directory = Directory.systemTemp.createTempSync('kasir-bundle-');
  for (final relative in requiredInstallationFiles) {
    final file = File(p.join(directory.path, relative));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('');
  }
  final manifest = File(
    p.join(
      directory.path,
      'data',
      'flutter_assets',
      'NativeAssetsManifest.json',
    ),
  );
  manifest.writeAsStringSync(
    jsonEncode({
      'format-version': [1, 0, 0],
      'native-assets': {
        'windows_x64': {
          if (includeSqlite) sqliteNativeAssetId: ['absolute', 'sqlite3.dll'],
        },
      },
    }),
  );
  return directory;
}

void main() {
  test('reports every required file when the folder is empty', () {
    final directory = Directory.systemTemp.createTempSync('kasir-empty-');
    addTearDown(() => directory.deleteSync(recursive: true));

    expect(
      missingInstallationFiles(directory),
      containsAll(requiredInstallationFiles),
    );
  });

  test('accepts a complete bundle', () {
    final directory = _createBundle();
    addTearDown(() => directory.deleteSync(recursive: true));

    expect(missingInstallationFiles(directory), isEmpty);
  });

  test('detects a missing sqlite3.dll', () {
    final directory = _createBundle();
    addTearDown(() => directory.deleteSync(recursive: true));
    File(p.join(directory.path, 'sqlite3.dll')).deleteSync();

    expect(missingInstallationFiles(directory), contains('sqlite3.dll'));
  });

  test('detects a manifest without the sqlite3 asset entry', () {
    final directory = _createBundle(includeSqlite: false);
    addTearDown(() => directory.deleteSync(recursive: true));

    expect(
      missingInstallationFiles(directory),
      contains(
        'data/flutter_assets/NativeAssetsManifest.json '
        '(entri sqlite3 tidak ditemukan)',
      ),
    );
  });

  test('detects an unreadable manifest', () {
    final directory = _createBundle();
    addTearDown(() => directory.deleteSync(recursive: true));
    File(
      p.join(
        directory.path,
        'data',
        'flutter_assets',
        'NativeAssetsManifest.json',
      ),
    ).writeAsStringSync('not json');

    expect(
      missingInstallationFiles(directory),
      contains(
        'data/flutter_assets/NativeAssetsManifest.json (tidak dapat dibaca)',
      ),
    );
  });

  test('detectInstallationProblem is disabled outside release builds', () {
    final directory = Directory.systemTemp.createTempSync('kasir-empty-');
    addTearDown(() => directory.deleteSync(recursive: true));

    expect(
      detectInstallationProblem(directory: directory, release: false),
      isNull,
    );
  });

  test('detectInstallationProblem reports a broken Windows release', () {
    if (!Platform.isWindows) return;
    final directory = Directory.systemTemp.createTempSync('kasir-empty-');
    addTearDown(() => directory.deleteSync(recursive: true));

    final result = detectInstallationProblem(
      directory: directory,
      release: true,
    );
    expect(result, isNotNull);
    expect(result!.directory, directory.path);
    expect(result.missingFiles, isNotEmpty);
  });
}
