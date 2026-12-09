import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:flutter_pos/app/theme/app_theme.dart';
import 'package:flutter_pos/core/database/app_database.dart';
import 'package:flutter_pos/features/dashboard/presentation/admin_dashboard.dart';
import 'package:flutter_pos/main.dart';
import 'package:flutter_pos/shared/providers.dart';

double _contrastRatio(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter = firstLuminance > secondLuminance
      ? firstLuminance
      : secondLuminance;
  final darker = firstLuminance > secondLuminance
      ? secondLuminance
      : firstLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  testWidgets('POS and admin login meet accessibility guidelines', (
    tester,
  ) async {
    await initializeDateFormatting('id_ID');
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.ensureStoreSettings();

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: const KasirApp(),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));

    await tester.tap(find.text('Login Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Setup Admin Pertama'), findsOneWidget);

    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('admin sidebar icons meet non-text contrast minimum', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.ensureStoreSettings();

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AdminDashboard(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    final storeIcon = tester.widget<Icon>(
      find.byIcon(Icons.storefront_outlined),
    );
    expect(
      _contrastRatio(storeIcon.color!, AppTheme.primaryDark),
      greaterThanOrEqualTo(3),
    );

    final selectedIcon = tester.widget<Icon>(
      find.byIcon(Icons.space_dashboard_rounded),
    );
    final selectedBackground = Color.alphaBlend(
      Colors.white.withValues(alpha: 0.13),
      AppTheme.primaryDark,
    );
    expect(
      _contrastRatio(selectedIcon.color!, selectedBackground),
      greaterThanOrEqualTo(3),
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
