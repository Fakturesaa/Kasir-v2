import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/installation_check.dart';

/// Shown before the database is opened when the Windows release bundle is
/// incomplete (for example when only `flutter_pos.exe` was copied).
class InstallationErrorApp extends StatelessWidget {
  const InstallationErrorApp({super.key, required this.result});

  final InstallationCheckResult result;

  Future<void> _openFolder() async {
    try {
      await Process.run('explorer', [result.directory]);
    } catch (_) {
      // The path is shown on screen, so the user can still open it manually.
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Kasir POS',
      theme: AppTheme.light(),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: colors.errorContainer,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                Icons.report_problem_outlined,
                                color: colors.onErrorContainer,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Instalasi Kasir POS tidak lengkap',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineSmall,
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Aplikasi tidak dapat membuka database karena '
                                    'file pendukung tidak ditemukan.',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Cara memperbaiki:',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        const _Step(
                          'Ekstrak seluruh isi ZIP ke satu folder, lalu jalankan '
                          'flutter_pos.exe dari folder tersebut. Jangan '
                          'memindahkan hanya file .exe.',
                        ),
                        const _Step(
                          'Jika memakai installer, jalankan ulang installer '
                          'Kasir POS.',
                        ),
                        const _Step(
                          'Pastikan antivirus tidak menghapus sqlite3.dll. '
                          'Tambahkan folder aplikasi ke pengecualian bila perlu.',
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Folder aplikasi:',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          result.directory,
                          style: const TextStyle(
                            fontFamily: 'Consolas',
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'File yang tidak ditemukan:',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        for (final file in result.missingFiles)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text('• $file'),
                          ),
                        const SizedBox(height: 24),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: _openFolder,
                              icon: const Icon(Icons.folder_open_outlined),
                              label: const Text('Buka folder aplikasi'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => exit(0),
                              icon: const Icon(Icons.close),
                              label: const Text('Keluar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• '),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
