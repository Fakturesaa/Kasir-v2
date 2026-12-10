import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final storeNameProvider = StreamProvider<String>((ref) {
  final database = ref.watch(databaseProvider);
  return database
      .select(database.storeSettings)
      .watch()
      .map((settings) => settings.firstOrNull?.storeName ?? 'Toko Saya');
});
