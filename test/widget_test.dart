import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:flutter_pos/main.dart';

void main() {
  testWidgets('POS opens as the first screen', (WidgetTester tester) async {
    await initializeDateFormatting('id_ID');
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const ProviderScope(child: KasirApp()));
    await tester.pump();

    expect(find.text('Login Admin'), findsOneWidget);
    expect(find.text('Keranjang'), findsOneWidget);
    expect(find.text('Bayar'), findsOneWidget);

    for (final size in [
      const Size(320, 600),
      const Size(375, 812),
      const Size(768, 600),
      const Size(1024, 768),
      const Size(1440, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final exception = tester.takeException();
      expect(exception, isNull, reason: 'Layout at $size: $exception');
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
