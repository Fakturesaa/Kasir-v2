import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Files that must exist next to `flutter_pos.exe` for a Windows release build
/// to start and open the SQLite database.
const requiredInstallationFiles = <String>[
  'flutter_pos.exe',
  'flutter_windows.dll',
  'sqlite3.dll',
  'native_assets.json',
  'data/app.so',
  'data/icudtl.dat',
  'data/flutter_assets/NativeAssetsManifest.json',
];

/// Asset id that the native-assets manifest must expose so `package:sqlite3`
/// can load its bundled SQLite library.
const sqliteNativeAssetId = 'package:sqlite3/src/ffi/libsqlite3.g.dart';

class InstallationCheckResult {
  const InstallationCheckResult({
    required this.directory,
    required this.missingFiles,
  });

  final String directory;
  final List<String> missingFiles;
}

/// Returns the files or manifest entries that are missing from [appDirectory].
///
/// Kept free of platform checks so it can be unit tested with a temporary
/// directory on any host.
List<String> missingInstallationFiles(Directory appDirectory) {
  final missing = <String>[
    for (final relative in requiredInstallationFiles)
      if (!File(p.join(appDirectory.path, relative)).existsSync()) relative,
  ];

  final manifest = File(
    p.join(
      appDirectory.path,
      'data',
      'flutter_assets',
      'NativeAssetsManifest.json',
    ),
  );
  if (manifest.existsSync()) {
    try {
      final decoded = jsonDecode(manifest.readAsStringSync());
      final nativeAssets = decoded is Map<String, dynamic>
          ? decoded['native-assets']
          : null;
      final windowsAssets = nativeAssets is Map<String, dynamic>
          ? nativeAssets['windows_x64']
          : null;
      if (windowsAssets is! Map<String, dynamic> ||
          !windowsAssets.containsKey(sqliteNativeAssetId)) {
        missing.add(
          'data/flutter_assets/NativeAssetsManifest.json '
          '(entri sqlite3 tidak ditemukan)',
        );
      }
    } catch (_) {
      missing.add(
        'data/flutter_assets/NativeAssetsManifest.json (tidak dapat dibaca)',
      );
    }
  }
  return missing;
}

/// Checks a release Windows installation.
///
/// Returns `null` when the bundle looks complete, when the app is not running
/// as a Windows release build (for example `flutter test` or `flutter run`), or
/// when [release] is explicitly `false`.
InstallationCheckResult? detectInstallationProblem({
  Directory? directory,
  bool? release,
}) {
  if (!(release ?? kReleaseMode)) return null;
  if (!Platform.isWindows) return null;
  final appDirectory = directory ?? File(Platform.resolvedExecutable).parent;
  final missing = missingInstallationFiles(appDirectory);
  if (missing.isEmpty) return null;
  return InstallationCheckResult(
    directory: appDirectory.path,
    missingFiles: missing,
  );
}
