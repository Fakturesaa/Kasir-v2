import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/theme/app_theme.dart';
import 'core/utils/installation_check.dart';
import 'features/pos/presentation/pos_screen.dart';
import 'features/startup/presentation/installation_error_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  Intl.defaultLocale = 'id_ID';
  final installationProblem = detectInstallationProblem();
  runApp(
    ProviderScope(child: KasirApp(installationProblem: installationProblem)),
  );
}

class KasirApp extends StatelessWidget {
  const KasirApp({super.key, this.installationProblem});

  /// Set only when a Windows release bundle is missing required files.
  final InstallationCheckResult? installationProblem;

  @override
  Widget build(BuildContext context) {
    final problem = installationProblem;
    if (problem != null) {
      return InstallationErrorApp(result: problem);
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Kasir POS',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.light,
      home: const PosScreen(),
    );
  }
}
