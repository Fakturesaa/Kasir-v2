import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_pos/core/utils/installation_check.dart';
import 'package:flutter_pos/features/startup/presentation/installation_error_app.dart';
import 'package:flutter_pos/main.dart';

void main() {
  testWidgets('shows a clear message when the bundle is incomplete', (
    tester,
  ) async {
    await tester.pumpWidget(
      const KasirApp(
        installationProblem: InstallationCheckResult(
          directory: r'D:\KasirPos',
          missingFiles: ['sqlite3.dll'],
        ),
      ),
    );

    expect(find.text('Instalasi Kasir POS tidak lengkap'), findsOneWidget);
    expect(find.text('• sqlite3.dll'), findsOneWidget);
    expect(find.text(r'D:\KasirPos'), findsOneWidget);
    expect(find.text('Buka folder aplikasi'), findsOneWidget);
    expect(find.text('Keluar'), findsOneWidget);
  });

  testWidgets('installation error app is usable on its own', (tester) async {
    await tester.pumpWidget(
      const InstallationErrorApp(
        result: InstallationCheckResult(
          directory: r'C:\Apps\Kasir POS',
          missingFiles: ['data/flutter_assets/NativeAssetsManifest.json'],
        ),
      ),
    );

    expect(find.text('Cara memperbaiki:'), findsOneWidget);
    expect(
      find.text('• data/flutter_assets/NativeAssetsManifest.json'),
      findsOneWidget,
    );
  });
}
