import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

class StoreNameText extends ConsumerWidget {
  const StoreNameText({super.key, this.style, this.maxLines, this.overflow});

  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeName = ref
        .watch(storeNameProvider)
        .when(
          data: (name) => name,
          error: (_, _) => 'Nama toko gagal dimuat',
          loading: () => 'JTE Mart',
        );
    return Text(
      storeName,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
