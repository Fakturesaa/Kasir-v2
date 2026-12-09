import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide Column;
import 'package:excel_plus/excel_plus.dart' as xlsx;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/product_import_limits.dart';
import '../../../core/utils/sales_analytics.dart';
import '../../../shared/providers.dart';

class _AdminPageHeader extends StatelessWidget {
  const _AdminPageHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.count,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: colors.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 3),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          if (count != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                border: Border.all(color: colors.outlineVariant),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                count!,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AdminEmptyState extends StatelessWidget {
  const _AdminEmptyState({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 30, color: colors.primary),
            const SizedBox(height: 10),
            Text(message, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _PagedResult<T> {
  const _PagedResult({
    required this.items,
    required this.total,
    required this.offset,
  });

  final List<T> items;
  final int total;
  final int offset;
}

class ProductManagementScreen extends ConsumerWidget {
  const ProductManagementScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: showBackButton,
        title: const Text('Manajemen Produk'),
        actions: [
          IconButton(
            tooltip: 'Impor Excel/CSV',
            onPressed: () => _importProducts(context, db),
            icon: const Icon(Icons.upload_file_outlined),
          ),
          IconButton(
            tooltip: 'Ekspor produk Excel',
            onPressed: () => _exportProductsExcel(context, db),
            icon: const Icon(Icons.table_view_outlined),
          ),
          IconButton(
            tooltip: 'Ekspor produk CSV',
            onPressed: () => _exportProductsCsv(context, db),
            icon: const Icon(Icons.download_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showProductDialog(context, db),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Produk'),
      ),
      body: StreamBuilder<List<Product>>(
        stream: db.select(db.products).watch(),
        builder: (context, snapshot) {
          final products = snapshot.data ?? [];
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 96),
            itemCount: products.length + 2 + (products.isEmpty ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, index) {
              if (index == 0) {
                return _AdminPageHeader(
                  title: 'Daftar produk',
                  subtitle: 'Kelola katalog, harga, dan ketersediaan barang.',
                  icon: Icons.inventory_2_outlined,
                  count: '${products.length} produk',
                );
              }
              if (products.isEmpty) {
                return const _AdminEmptyState(
                  icon: Icons.inventory_2_outlined,
                  message: 'Belum ada produk. Tambahkan produk pertama Anda.',
                );
              }
              if (index == products.length + 1) {
                return StreamBuilder<List<InventoryMovement>>(
                  stream:
                      (db.select(db.inventoryMovements)
                            ..orderBy([
                              (movement) =>
                                  OrderingTerm.desc(movement.createdAt),
                            ])
                            ..limit(12))
                          .watch(),
                  builder: (_, movementSnapshot) {
                    final movements = movementSnapshot.data ?? [];
                    return Card(
                      margin: const EdgeInsets.only(top: 18),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Riwayat stok terbaru',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            if (movements.isEmpty)
                              const Text('Belum ada pergerakan stok.'),
                            ...movements.map((movement) {
                              final product = products
                                  .where(
                                    (item) => item.id == movement.productId,
                                  )
                                  .firstOrNull;
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.history),
                                title: Text(
                                  '${product?.name ?? 'Produk dihapus'} â€¢ ${movement.type} (${movement.quantity})',
                                ),
                                subtitle: Text(
                                  '${movement.note} Â· ${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(movement.createdAt)}',
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  },
                );
              }
              final product = products[index - 1];
              return Card(
                child: ListTile(
                  leading: SizedBox(
                    width: 42,
                    height: 42,
                    child: ClipOval(
                      child: product.imagePath == null
                          ? ColoredBox(
                              color: colors.primaryContainer,
                              child: Icon(
                                Icons.inventory_2_outlined,
                                color: colors.primary,
                              ),
                            )
                          : Image.file(
                              File(product.imagePath!),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => ColoredBox(
                                color: colors.primaryContainer,
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                    ),
                  ),
                  title: Text(
                    '${product.name}${product.variantLabel == null ? '' : ' Â· ${product.variantLabel}'}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${product.sku}${product.barcode == null ? '' : ' â€¢ ${product.barcode}'}${product.variantGroup == null ? '' : ' â€¢ ${product.variantGroup}: ${product.variantLabel ?? ''}'} â€¢ ${NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(product.salePrice)} â€¢ Stok ${product.stock}${product.expirationDate == null ? '' : ' â€¢ Exp ${DateFormat('d MMM yy', 'id_ID').format(product.expirationDate!)}'}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: product.isFavorite
                            ? 'Hapus dari favorit'
                            : 'Tandai favorit',
                        onPressed: () =>
                            (db.update(
                              db.products,
                            )..where((tbl) => tbl.id.equals(product.id))).write(
                              ProductsCompanion(
                                isFavorite: Value(!product.isFavorite),
                              ),
                            ),
                        icon: Icon(
                          product.isFavorite
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: product.isFavorite ? AppTheme.accent : null,
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') {
                            _showProductDialog(context, db, product);
                          } else {
                            _confirmDeleteProduct(context, db, product);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Hapus')),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteProduct(
    BuildContext context,
    AppDatabase db,
    Product product,
  ) async {
    final hasHistory = await (db.select(
      db.transactionItems,
    )..where((tbl) => tbl.productId.equals(product.id))).get();
    if (!context.mounted) return;
    if (hasHistory.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Produk tidak dapat dihapus'),
          content: const Text(
            'Produk ini memiliki riwayat transaksi dan akan dinonaktifkan agar riwayat tetap aman.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
            ElevatedButton(
              onPressed: () async {
                await (db.update(db.products)
                      ..where((tbl) => tbl.id.equals(product.id)))
                    .write(const ProductsCompanion(isActive: Value(false)));
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Nonaktifkan'),
            ),
          ],
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus produk?'),
        content: Text('Produk ${product.name} akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await (db.delete(
        db.products,
      )..where((tbl) => tbl.id.equals(product.id))).go();
    }
  }

  Future<void> _exportProductsExcel(
    BuildContext context,
    AppDatabase db,
  ) async {
    final products = await (db.select(
      db.products,
    )..orderBy([(row) => OrderingTerm.asc(row.sku)])).get();
    final categories = await db.select(db.categories).get();
    final names = {for (final row in categories) row.id: row.name};
    final workbook = xlsx.Excel.createExcel();
    workbook.rename('Sheet1', 'Produk');
    final sheet = workbook['Produk'];
    sheet.appendRow([
      xlsx.TextCellValue('SKU'),
      xlsx.TextCellValue('Barcode'),
      xlsx.TextCellValue('Nama'),
      xlsx.TextCellValue('Kategori'),
      xlsx.TextCellValue('Harga Modal'),
      xlsx.TextCellValue('Harga Jual'),
      xlsx.TextCellValue('Harga Grosir'),
      xlsx.TextCellValue('Stok'),
      xlsx.TextCellValue('Stok Minimum'),
      xlsx.TextCellValue('Satuan'),
      xlsx.TextCellValue('Deskripsi'),
      xlsx.TextCellValue('Status'),
      xlsx.TextCellValue('Kedaluwarsa'),
      xlsx.TextCellValue('Grup Varian'),
      xlsx.TextCellValue('Nilai Varian'),
      xlsx.TextCellValue('Foto Path'),
    ]);
    for (final product in products) {
      sheet.appendRow([
        xlsx.TextCellValue(product.sku),
        xlsx.TextCellValue(product.barcode ?? ''),
        xlsx.TextCellValue(product.name),
        xlsx.TextCellValue(names[product.categoryId] ?? ''),
        xlsx.IntCellValue(product.costPrice),
        xlsx.IntCellValue(product.salePrice),
        xlsx.IntCellValue(product.wholesalePrice ?? 0),
        xlsx.IntCellValue(product.stock),
        xlsx.IntCellValue(product.minimumStock),
        xlsx.TextCellValue(product.unit),
        xlsx.TextCellValue(product.description),
        xlsx.TextCellValue(product.isActive ? 'AKTIF' : 'NONAKTIF'),
        xlsx.TextCellValue(
          product.expirationDate?.toIso8601String().substring(0, 10) ?? '',
        ),
        xlsx.TextCellValue(product.variantGroup ?? ''),
        xlsx.TextCellValue(product.variantLabel ?? ''),
        xlsx.TextCellValue(product.imagePath ?? ''),
      ]);
    }
    final bytes = workbook.save();
    if (bytes != null && context.mounted) {
      await _saveProductFile(context, bytes, 'produk.xlsx');
    }
  }

  Future<void> _exportProductsCsv(BuildContext context, AppDatabase db) async {
    final products = await (db.select(
      db.products,
    )..orderBy([(row) => OrderingTerm.asc(row.sku)])).get();
    final categories = await db.select(db.categories).get();
    final names = {for (final row in categories) row.id: row.name};
    String quote(Object? value) =>
        '"${(value ?? '').toString().replaceAll('"', '""')}"';
    final lines = <String>[
      'SKU,Barcode,Nama,Kategori,Harga Modal,Harga Jual,Harga Grosir,Stok,Stok Minimum,Satuan,Deskripsi,Status,Kedaluwarsa,Grup Varian,Nilai Varian,Foto Path',
      ...products.map(
        (product) => [
          product.sku,
          product.barcode ?? '',
          product.name,
          names[product.categoryId] ?? '',
          '${product.costPrice}',
          '${product.salePrice}',
          '${product.wholesalePrice ?? 0}',
          '${product.stock}',
          '${product.minimumStock}',
          product.unit,
          product.description,
          product.isActive ? 'AKTIF' : 'NONAKTIF',
          product.expirationDate?.toIso8601String().substring(0, 10) ?? '',
          product.variantGroup ?? '',
          product.variantLabel ?? '',
          product.imagePath ?? '',
        ].map(quote).join(','),
      ),
    ];
    if (!context.mounted) return;
    await _saveProductFile(
      context,
      utf8.encode(lines.join('\r\n')),
      'produk.csv',
    );
  }

  Future<void> _saveProductFile(
    BuildContext context,
    List<int> bytes,
    String name,
  ) async {
    try {
      String path;
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        final location = await getSaveLocation(suggestedName: name);
        if (location == null) return;
        path = location.path;
      } else {
        final directory = await getApplicationDocumentsDirectory();
        path = p.join(directory.path, name);
      }
      await File(path).writeAsBytes(bytes, flush: true);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Berkas tersimpan di $path')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ekspor gagal: $error')));
      }
    }
  }

  Future<String?> _chooseProductImage(BuildContext context, String sku) async {
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Foto produk',
            extensions: ['png', 'jpg', 'jpeg', 'webp'],
          ),
        ],
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      final directory = await getApplicationDocumentsDirectory();
      final imageDirectory = Directory(
        p.join(directory.path, 'product_images'),
      );
      await imageDirectory.create(recursive: true);
      final extension = p.extension(file.name).toLowerCase();
      final safeSku = sku.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final path = p.join(
        imageDirectory.path,
        '${safeSku}_${DateTime.now().microsecondsSinceEpoch}$extension',
      );
      await File(path).writeAsBytes(bytes, flush: true);
      return path;
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Foto produk gagal dibaca: $error')),
        );
      }
      return null;
    }
  }

  Future<void> _importProducts(BuildContext context, AppDatabase db) async {
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Excel / CSV', extensions: ['xlsx', 'csv']),
        ],
      );
      if (file == null) return;
      final fileSizeBytes = await file.length();
      validateProductImportLimits(fileSizeBytes: fileSizeBytes, dataRows: 0);
      final bytes = await file.readAsBytes();
      if (!context.mounted) return;
      final rows = file.name.toLowerCase().endsWith('.csv')
          ? _parseCsv(utf8.decode(bytes))
          : xlsx.Excel.decodeBytes(bytes).tables.values.first.rows
                .map((row) => row.map(_excelCellText).toList())
                .toList();
      validateProductImportLimits(
        fileSizeBytes: fileSizeBytes,
        dataRows: rows.length - 1,
      );
      if (rows.length < 2) {
        throw const FormatException(
          'File harus memiliki header dan sedikitnya satu baris produk.',
        );
      }
      final header = rows.first
          .map((value) => value.replaceFirst('\uFEFF', '').trim().toLowerCase())
          .toList();
      int column(String name) => header.indexOf(name.toLowerCase());
      for (final required in [
        'sku',
        'nama',
        'kategori',
        'harga modal',
        'harga jual',
        'stok',
      ]) {
        if (column(required) < 0) {
          throw FormatException('Kolom wajib "$required" tidak ditemukan.');
        }
      }
      String value(List<String> row, String key, [String fallback = '']) {
        final index = column(key);
        return index < 0 || index >= row.length ? fallback : row[index].trim();
      }

      int integer(List<String> row, String key, {int fallback = 0}) {
        final raw = value(row, key);
        return raw.isEmpty
            ? fallback
            : int.tryParse(raw.replaceAll(RegExp(r'[, .]'), '')) ?? -1;
      }

      var imported = 0;
      var skipped = 0;
      var invalid = 0;
      final skuValues = rows
          .skip(1)
          .map((row) => value(row, 'sku'))
          .where((sku) => sku.isNotEmpty)
          .toSet()
          .toList();
      final barcodeValues = rows
          .skip(1)
          .map((row) => value(row, 'barcode'))
          .where((barcode) => barcode.isNotEmpty)
          .toSet()
          .toList();
      await db.transaction(() async {
        final knownSkus = <String>{};
        for (var start = 0; start < skuValues.length; start += 500) {
          final chunk = skuValues.skip(start).take(500).toList();
          final existing = await (db.select(
            db.products,
          )..where((item) => item.sku.isIn(chunk))).get();
          knownSkus.addAll(existing.map((product) => product.sku));
        }
        final knownBarcodes = <String>{};
        for (var start = 0; start < barcodeValues.length; start += 500) {
          final chunk = barcodeValues.skip(start).take(500).toList();
          final existing = await (db.select(
            db.products,
          )..where((item) => item.barcode.isIn(chunk))).get();
          knownBarcodes.addAll(
            existing.map((product) => product.barcode).whereType<String>(),
          );
        }
        final categoryIds = {
          for (final category in await db.select(db.categories).get())
            category.name: category.id,
        };
        for (final row in rows.skip(1)) {
          if (row.every((cell) => cell.trim().isEmpty)) continue;
          final sku = value(row, 'sku');
          final name = value(row, 'nama');
          final categoryName = value(row, 'kategori');
          final cost = integer(row, 'harga modal');
          final sale = integer(row, 'harga jual');
          final stock = integer(row, 'stok');
          final barcode = value(row, 'barcode');
          final wholesaleRaw = value(row, 'harga grosir');
          final wholesale = integer(row, 'harga grosir');
          final minimum = integer(row, 'stok minimum');
          final expirationRaw = value(row, 'kedaluwarsa');
          final expirationDate = expirationRaw.isEmpty
              ? null
              : DateTime.tryParse(expirationRaw);
          final imageRaw = value(row, 'foto path');
          final imagePath = imageRaw.isNotEmpty && File(imageRaw).existsSync()
              ? imageRaw
              : null;
          final variantGroup = value(row, 'grup varian');
          final variantLabel = value(row, 'nilai varian');
          if (sku.isEmpty ||
              name.isEmpty ||
              categoryName.isEmpty ||
              cost < 0 ||
              sale <= 0 ||
              stock < 0 ||
              minimum < 0 ||
              (wholesaleRaw.isNotEmpty && wholesale <= 0) ||
              (expirationRaw.isNotEmpty && expirationDate == null)) {
            invalid++;
            continue;
          }
          if (knownSkus.contains(sku) ||
              (barcode.isNotEmpty && knownBarcodes.contains(barcode))) {
            skipped++;
            continue;
          }
          final categoryId =
              categoryIds[categoryName] ??
              await db
                  .into(db.categories)
                  .insert(CategoriesCompanion.insert(name: categoryName));
          categoryIds[categoryName] = categoryId;
          final active = ![
            'NONAKTIF',
            'INACTIVE',
            'FALSE',
            '0',
          ].contains(value(row, 'status', 'AKTIF').toUpperCase());
          final productId = await db
              .into(db.products)
              .insert(
                ProductsCompanion.insert(
                  sku: sku,
                  barcode: Value(barcode.isEmpty ? null : barcode),
                  name: name,
                  categoryId: categoryId,
                  costPrice: cost,
                  salePrice: sale,
                  wholesalePrice: Value(
                    wholesaleRaw.isEmpty ? null : wholesale,
                  ),
                  stock: Value(stock),
                  minimumStock: Value(minimum),
                  unit: Value(value(row, 'satuan', 'pcs')),
                  description: Value(value(row, 'deskripsi')),
                  isActive: Value(active),
                  expirationDate: Value(expirationDate),
                  variantGroup: Value(
                    variantGroup.isEmpty ? null : variantGroup,
                  ),
                  variantLabel: Value(
                    variantLabel.isEmpty ? null : variantLabel,
                  ),
                  imagePath: Value(imagePath),
                ),
              );
          if (stock > 0) {
            await db
                .into(db.inventoryMovements)
                .insert(
                  InventoryMovementsCompanion.insert(
                    productId: productId,
                    type: 'SALDO_AWAL',
                    quantity: stock,
                    note: const Value('Stok awal dari impor produk'),
                  ),
                );
          }
          knownSkus.add(sku);
          if (barcode.isNotEmpty) knownBarcodes.add(barcode);
          imported++;
        }
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Impor selesai: $imported ditambahkan, $skipped duplikat, $invalid baris tidak valid.',
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Impor gagal: $error')));
      }
    }
  }

  String _excelCellText(xlsx.Data? cell) => switch (cell?.value) {
    xlsx.TextCellValue(:final value) => value.text ?? '',
    xlsx.IntCellValue(:final value) => '$value',
    xlsx.DoubleCellValue(:final value) => '${value.toInt()}',
    xlsx.BoolCellValue(:final value) => value ? 'TRUE' : 'FALSE',
    xlsx.DateCellValue(:final year, :final month, :final day) => DateTime(
      year,
      month,
      day,
    ).toIso8601String().substring(0, 10),
    null => '',
    final value => value.toString(),
  };

  List<List<String>> _parseCsv(String input) {
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var quoted = false;
    for (var i = 0; i < input.length; i++) {
      final char = input[i];
      if (char == '"') {
        if (quoted && i + 1 < input.length && input[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = !quoted;
        }
      } else if (char == ',' && !quoted) {
        row.add(field.toString());
        field.clear();
      } else if ((char == '\n' || char == '\r') && !quoted) {
        if (char == '\r' && i + 1 < input.length && input[i + 1] == '\n') i++;
        row.add(field.toString());
        field.clear();
        if (row.any((cell) => cell.isNotEmpty)) rows.add(row);
        row = <String>[];
      } else {
        field.write(char);
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      rows.add(row);
    }
    return rows;
  }

  Future<void> _showProductDialog(
    BuildContext context,
    AppDatabase db, [
    Product? existing,
  ]) async {
    final formKey = GlobalKey<FormState>();
    final sku = TextEditingController(text: existing?.sku);
    final barcode = TextEditingController(text: existing?.barcode ?? '');
    final name = TextEditingController(text: existing?.name);
    final variantGroup = TextEditingController(
      text: existing?.variantGroup ?? '',
    );
    final variantLabel = TextEditingController(
      text: existing?.variantLabel ?? '',
    );
    final cost = TextEditingController(text: '${existing?.costPrice ?? 0}');
    final sale = TextEditingController(text: '${existing?.salePrice ?? 0}');
    final wholesale = TextEditingController(
      text: existing?.wholesalePrice?.toString() ?? '',
    );
    final stock = TextEditingController(text: '${existing?.stock ?? 0}');
    final stockNote = TextEditingController();
    final minimum = TextEditingController(
      text: '${existing?.minimumStock ?? 5}',
    );
    final categories = await db.select(db.categories).get();
    if (categories.isEmpty) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Kategori diperlukan'),
          content: const Text(
            'Buat kategori terlebih dahulu sebelum menambah produk.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
      return;
    }
    int categoryId = existing?.categoryId ?? categories.first.id;
    DateTime? expirationDate = existing?.expirationDate;
    String? imagePath = existing?.imagePath;

    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setState) => AlertDialog(
          title: Text(existing == null ? 'Tambah Produk' : 'Edit Produk'),
          content: SizedBox(
            width: 480,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: sku,
                      decoration: const InputDecoration(
                        labelText: 'Kode produk',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: barcode,
                      decoration: const InputDecoration(
                        labelText: 'Barcode (opsional)',
                        prefixIcon: Icon(Icons.qr_code_2_outlined),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Nama produk',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: variantGroup,
                      decoration: const InputDecoration(
                        labelText: 'Grup varian (opsional)',
                        hintText: 'Contoh: Rasa, Ukuran, Warna',
                      ),
                    ),
                    TextField(
                      controller: variantLabel,
                      decoration: const InputDecoration(
                        labelText: 'Nilai varian (opsional)',
                        hintText: 'Contoh: Cokelat, 500 ml, Merah',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final selected = await _chooseProductImage(
                              dialogContext,
                              sku.text,
                            );
                            if (selected != null) {
                              setState(() => imagePath = selected);
                            }
                          },
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: const Text('Pilih foto produk'),
                        ),
                        if (imagePath != null)
                          TextButton(
                            onPressed: () => setState(() => imagePath = null),
                            child: const Text('Hapus foto'),
                          ),
                      ],
                    ),
                    if (imagePath != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(imagePath!),
                            width: 120,
                            height: 90,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox(
                              width: 120,
                              height: 90,
                              child: Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      initialValue: categoryId,
                      decoration: const InputDecoration(labelText: 'Kategori'),
                      items: categories
                          .map(
                            (category) => DropdownMenuItem(
                              value: category.id,
                              child: Text(category.name),
                            ),
                          )
                          .toList(),
                      onChanged: (value) =>
                          setState(() => categoryId = value ?? categoryId),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: cost,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Harga modal',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: sale,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Harga jual',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: wholesale,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Harga grosir (opsional)',
                        prefixText: 'Rp ',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: stock,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Stok',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: minimum,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Stok minimum',
                            ),
                          ),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () async {
                          final selected = await showDatePicker(
                            context: dialogContext,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                            initialDate: expirationDate ?? DateTime.now(),
                          );
                          if (selected != null) {
                            setState(() => expirationDate = selected);
                          }
                        },
                        icon: const Icon(Icons.event_outlined),
                        label: Text(
                          expirationDate == null
                              ? 'Atur tanggal kedaluwarsa (opsional)'
                              : 'Kedaluwarsa ${DateFormat('d MMM yyyy', 'id_ID').format(expirationDate!)}',
                        ),
                      ),
                    ),
                    if (expirationDate != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () =>
                              setState(() => expirationDate = null),
                          child: const Text('Hapus tanggal kedaluwarsa'),
                        ),
                      ),
                    if (existing != null) ...[
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: stockNote,
                        decoration: const InputDecoration(
                          labelText: 'Alasan perubahan stok (jika berubah)',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final costPrice = int.tryParse(cost.text) ?? -1;
                final salePrice = int.tryParse(sale.text) ?? -1;
                final wholesalePrice = wholesale.text.trim().isEmpty
                    ? null
                    : int.tryParse(wholesale.text);
                final stockValue = int.tryParse(stock.text) ?? -1;
                final minimumValue = int.tryParse(minimum.text) ?? -1;
                if (costPrice < 0 ||
                    salePrice <= 0 ||
                    (wholesale.text.trim().isNotEmpty &&
                        (wholesalePrice == null || wholesalePrice <= 0)) ||
                    stockValue < 0 ||
                    minimumValue < 0) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Harga dan stok harus berupa angka yang valid',
                      ),
                    ),
                  );
                  return;
                }
                if (existing != null &&
                    existing.stock != stockValue &&
                    stockNote.text.trim().isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Isi alasan jika stok produk diubah.'),
                    ),
                  );
                  return;
                }
                try {
                  await db.transaction(() async {
                    if (existing == null) {
                      final productId = await db
                          .into(db.products)
                          .insert(
                            ProductsCompanion.insert(
                              sku: sku.text.trim(),
                              barcode: Value(
                                barcode.text.trim().isEmpty
                                    ? null
                                    : barcode.text.trim(),
                              ),
                              name: name.text.trim(),
                              categoryId: categoryId,
                              costPrice: costPrice,
                              salePrice: salePrice,
                              wholesalePrice: Value(wholesalePrice),
                              stock: Value(stockValue),
                              minimumStock: Value(minimumValue),
                              expirationDate: Value(expirationDate),
                              variantGroup: Value(
                                variantGroup.text.trim().isEmpty
                                    ? null
                                    : variantGroup.text.trim(),
                              ),
                              variantLabel: Value(
                                variantLabel.text.trim().isEmpty
                                    ? null
                                    : variantLabel.text.trim(),
                              ),
                              imagePath: Value(imagePath),
                            ),
                          );
                      if (stockValue > 0) {
                        await db
                            .into(db.inventoryMovements)
                            .insert(
                              InventoryMovementsCompanion.insert(
                                productId: productId,
                                type: 'SALDO_AWAL',
                                quantity: stockValue,
                                note: const Value('Stok awal produk'),
                              ),
                            );
                      }
                    } else {
                      await (db.update(
                        db.products,
                      )..where((tbl) => tbl.id.equals(existing.id))).write(
                        ProductsCompanion(
                          sku: Value(sku.text.trim()),
                          barcode: Value(
                            barcode.text.trim().isEmpty
                                ? null
                                : barcode.text.trim(),
                          ),
                          name: Value(name.text.trim()),
                          categoryId: Value(categoryId),
                          costPrice: Value(costPrice),
                          salePrice: Value(salePrice),
                          wholesalePrice: Value(wholesalePrice),
                          stock: Value(stockValue),
                          minimumStock: Value(minimumValue),
                          expirationDate: Value(expirationDate),
                          variantGroup: Value(
                            variantGroup.text.trim().isEmpty
                                ? null
                                : variantGroup.text.trim(),
                          ),
                          variantLabel: Value(
                            variantLabel.text.trim().isEmpty
                                ? null
                                : variantLabel.text.trim(),
                          ),
                          imagePath: Value(imagePath),
                        ),
                      );
                      final difference = stockValue - existing.stock;
                      if (difference != 0) {
                        await db
                            .into(db.inventoryMovements)
                            .insert(
                              InventoryMovementsCompanion.insert(
                                productId: existing.id,
                                type: difference > 0 ? 'MASUK' : 'KELUAR',
                                quantity: difference.abs(),
                                note: Value(stockNote.text.trim()),
                              ),
                            );
                      }
                    }
                  });
                } catch (_) {
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(
                        content: Text('SKU atau barcode sudah digunakan'),
                      ),
                    );
                  }
                  return;
                }
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    sku.dispose();
    barcode.dispose();
    name.dispose();
    variantGroup.dispose();
    variantLabel.dispose();
    cost.dispose();
    sale.dispose();
    wholesale.dispose();
    stock.dispose();
    stockNote.dispose();
    minimum.dispose();
  }
}

class CategoryManagementScreen extends ConsumerWidget {
  const CategoryManagementScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: showBackButton,
        title: const Text('Kategori'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showDialog(context, db),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Kategori'),
      ),
      body: StreamBuilder<List<Category>>(
        stream: db.select(db.categories).watch(),
        builder: (_, snapshot) {
          final categories = snapshot.data ?? [];
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 96),
            itemCount: categories.length + 1 + (categories.isEmpty ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, index) {
              if (index == 0) {
                return _AdminPageHeader(
                  title: 'Kategori produk',
                  subtitle: 'Kelompokkan produk agar katalog mudah dikelola.',
                  icon: Icons.category_outlined,
                  count: '${categories.length} kategori',
                );
              }
              if (categories.isEmpty) {
                return const _AdminEmptyState(
                  icon: Icons.category_outlined,
                  message: 'Belum ada kategori. Buat kategori pertama Anda.',
                );
              }
              final category = categories[index - 1];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: Text(category.name),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Edit',
                        onPressed: () => _showDialog(context, db, category),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Hapus',
                        onPressed: () async {
                          final used =
                              await (db.select(db.products)..where(
                                    (tbl) => tbl.categoryId.equals(category.id),
                                  ))
                                  .get();
                          if (!context.mounted) return;
                          if (used.isNotEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Kategori masih digunakan oleh produk',
                                ),
                              ),
                            );
                            return;
                          }
                          await (db.delete(
                            db.categories,
                          )..where((tbl) => tbl.id.equals(category.id))).go();
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showDialog(
    BuildContext context,
    AppDatabase db, [
    Category? existing,
  ]) async {
    final controller = TextEditingController(text: existing?.name);
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Tambah Kategori' : 'Edit Kategori'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nama kategori'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              try {
                if (existing == null) {
                  await db
                      .into(db.categories)
                      .insert(CategoriesCompanion.insert(name: name));
                } else {
                  await (db.update(db.categories)
                        ..where((tbl) => tbl.id.equals(existing.id)))
                      .write(CategoriesCompanion(name: Value(name)));
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Nama kategori sudah digunakan'),
                    ),
                  );
                }
                return;
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();
  }
}

class TransactionManagementScreen extends ConsumerStatefulWidget {
  const TransactionManagementScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  ConsumerState<TransactionManagementScreen> createState() =>
      _TransactionManagementScreenState();
}

class _TransactionManagementScreenState
    extends ConsumerState<TransactionManagementScreen> {
  static const _pageSize = 50;
  final _searchController = TextEditingController();
  String _query = '';
  String _status = 'Semua';
  DateTimeRange? _range;
  late Future<_PagedResult<Transaction>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<_PagedResult<Transaction>> _load({int offset = 0}) {
    final db = ref.read(databaseProvider);
    final endExclusive = _range == null
        ? null
        : DateTime(
            _range!.end.year,
            _range!.end.month,
            _range!.end.day,
          ).add(const Duration(days: 1));
    final start = _range?.start;
    final status = _status == 'Semua' ? null : _status;
    return Future.wait([
      db.listTransactionsPage(
        start: start,
        endExclusive: endExclusive,
        status: status,
        query: _query,
        limit: _pageSize,
        offset: offset,
      ),
      db.countTransactions(
        start: start,
        endExclusive: endExclusive,
        status: status,
        query: _query,
      ),
    ]).then(
      (values) => _PagedResult<Transaction>(
        items: values[0] as List<Transaction>,
        total: values[1] as int,
        offset: offset,
      ),
    );
  }

  void _refresh({int offset = 0}) {
    setState(() {
      _future = _load(offset: offset);
    });
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _range,
    );
    if (picked != null) {
      setState(() => _range = picked);
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text('Riwayat Transaksi'),
      ),
      body: FutureBuilder<_PagedResult<Transaction>>(
        future: _future,
        builder: (_, snapshot) {
          final data = snapshot.data;
          final transactions = data?.items ?? const <Transaction>[];
          final total = data?.total ?? 0;
          final offset = data?.offset ?? 0;
          final loading = snapshot.connectionState == ConnectionState.waiting;
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            children: [
              _AdminPageHeader(
                title: 'Riwayat transaksi',
                subtitle: 'Lihat rincian pembayaran dan status penjualan.',
                icon: Icons.receipt_long_outlined,
                count: '$total transaksi',
              ),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 260,
                    child: TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Cari nomor/catatan...',
                        isDense: true,
                      ),
                      onSubmitted: (value) {
                        _query = value.trim();
                        _refresh();
                      },
                    ),
                  ),
                  DropdownButton<String>(
                    value: _status,
                    items: const ['Semua', 'SELESAI', 'REFUND']
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _status = value);
                      _refresh();
                    },
                  ),
                  OutlinedButton.icon(
                    onPressed: _pickRange,
                    icon: const Icon(Icons.date_range_outlined),
                    label: Text(
                      _range == null
                          ? 'Filter tanggal'
                          : '${DateFormat('d/M/yy').format(_range!.start)} - ${DateFormat('d/M/yy').format(_range!.end)}',
                    ),
                  ),
                  if (_range != null || _query.isNotEmpty || _status != 'Semua')
                    TextButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _query = '';
                          _status = 'Semua';
                          _range = null;
                        });
                        _refresh();
                      },
                      child: const Text('Reset'),
                    ),
                  if (loading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (!loading && transactions.isEmpty)
                const _AdminEmptyState(
                  icon: Icons.receipt_long_outlined,
                  message: 'Tidak ada transaksi yang cocok dengan filter.',
                ),
              ...transactions.map(
                (transaction) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.primaryContainer,
                        child: Icon(
                          Icons.receipt_long_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      title: Text(
                        transaction.transactionNumber,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(transaction.createdAt)} â€¢ ${transaction.paymentMethod}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                currency.format(transaction.total),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (transaction.status == 'REFUND')
                                const Text(
                                  'REFUND',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                          if (transaction.status != 'REFUND')
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'refund') {
                                  _confirmRefund(context, db, transaction);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'refund',
                                  child: Text('Refund transaksi'),
                                ),
                              ],
                            ),
                        ],
                      ),
                      onTap: () => _showDetails(context, db, transaction),
                    ),
                  ),
                ),
              ),
              if (total > _pageSize)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: offset <= 0
                            ? null
                            : () => _refresh(
                                offset: (offset - _pageSize).clamp(0, total),
                              ),
                        child: const Text('Sebelumnya'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          '${offset + 1}-${(offset + transactions.length).clamp(0, total)} dari $total',
                        ),
                      ),
                      OutlinedButton(
                        onPressed: offset + _pageSize >= total
                            ? null
                            : () => _refresh(offset: offset + _pageSize),
                        child: const Text('Berikutnya'),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmRefund(
    BuildContext context,
    AppDatabase db,
    Transaction transaction,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Refund transaksi?'),
        content: const Text(
          'Stok produk akan dikembalikan dan transaksi ditandai REFUND.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Refund'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await db.refundSale(transaction.id);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Refund berhasil')));
      }
      _refresh();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Refund gagal: $error')));
      }
    }
  }

  Future<void> _showDetails(
    BuildContext context,
    AppDatabase db,
    Transaction transaction,
  ) async {
    final items = await (db.select(
      db.transactionItems,
    )..where((tbl) => tbl.transactionId.equals(transaction.id))).get();
    if (!context.mounted) return;
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(transaction.transactionNumber),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('${item.quantity}x ${item.productName}'),
                      ),
                      Text(currency.format(item.lineTotal)),
                    ],
                  ),
                ),
              ),
              if (transaction.note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Catatan: ${transaction.note}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const Divider(),
              _detailRow('Subtotal', currency.format(transaction.subtotal)),
              _detailRow('Diskon', currency.format(transaction.discount)),
              _detailRow('Pajak', currency.format(transaction.tax)),
              _detailRow('Total', currency.format(transaction.total)),
              _detailRow('Bayar', currency.format(transaction.paidAmount)),
              _detailRow(
                'Kembalian',
                currency.format(transaction.changeAmount),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
          ElevatedButton.icon(
            onPressed: () => _printReceipt(context, transaction, items),
            icon: const Icon(Icons.print_outlined),
            label: const Text('Cetak'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );

  Future<void> _printReceipt(
    BuildContext context,
    Transaction transaction,
    List<TransactionItem> items,
  ) async {
    final document = pw.Document();
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Text(
                'TOKO SEJAHTERA',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Text(transaction.transactionNumber),
            pw.Text(
              DateFormat(
                'd MMM yyyy, HH:mm',
                'id_ID',
              ).format(transaction.createdAt),
            ),
            pw.Divider(),
            ...items.map(
              (item) => pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Text('${item.quantity}x ${item.productName}'),
                  ),
                  pw.Text(currency.format(item.lineTotal)),
                ],
              ),
            ),
            pw.Divider(),
            pw.Row(
              children: [
                pw.Expanded(child: pw.Text('Total')),
                pw.Text(
                  currency.format(transaction.total),
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
            pw.Text('Bayar: ${currency.format(transaction.paidAmount)}'),
            pw.Text('Kembalian: ${currency.format(transaction.changeAmount)}'),
            pw.SizedBox(height: 12),
            pw.Center(child: pw.Text('Terima kasih')),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => document.save());
  }
}

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: showBackButton,
        title: const Text('Inventori'),
      ),
      body: StreamBuilder<List<Product>>(
        stream: db.select(db.products).watch(),
        builder: (_, snapshot) {
          final products = snapshot.data ?? [];
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            itemCount: products.length + 2 + (products.isEmpty ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, index) {
              if (index == 0) {
                return _AdminPageHeader(
                  title: 'Kontrol inventori',
                  subtitle: 'Pantau stok dan catat penyesuaian persediaan.',
                  icon: Icons.warehouse_outlined,
                  count: '${products.length} produk',
                );
              }
              if (products.isEmpty) {
                return const _AdminEmptyState(
                  icon: Icons.warehouse_outlined,
                  message: 'Belum ada data stok untuk ditampilkan.',
                );
              }
              if (index == products.length + 1) {
                return StreamBuilder<List<InventoryMovement>>(
                  stream:
                      (db.select(db.inventoryMovements)
                            ..orderBy([
                              (movement) =>
                                  OrderingTerm.desc(movement.createdAt),
                            ])
                            ..limit(20))
                          .watch(),
                  builder: (context, movementSnapshot) {
                    final movements = movementSnapshot.data ?? [];
                    return Card(
                      margin: const EdgeInsets.only(top: 18),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Riwayat pergerakan stok',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (movements.isEmpty)
                              const ListTile(
                                title: Text('Belum ada riwayat stok.'),
                              ),
                            ...movements.map((movement) {
                              final product = products
                                  .where((row) => row.id == movement.productId)
                                  .firstOrNull;
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  movement.quantity < 0 ||
                                          movement.type == 'KELUAR'
                                      ? Icons.south_west
                                      : Icons.north_east,
                                ),
                                title: Text(
                                  '${product?.name ?? 'Produk'} Â· ${movement.type} ${movement.quantity.abs()}',
                                ),
                                subtitle: Text(
                                  '${movement.note} Â· ${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(movement.createdAt)}',
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  },
                );
              }
              final product = products[index - 1];
              final low = product.stock <= product.minimumStock;
              return Card(
                child: ListTile(
                  leading: Icon(
                    low ? Icons.warning_amber : Icons.inventory_2_outlined,
                    color: low
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(product.name),
                  subtitle: Text(
                    'Stok ${product.stock} â€¢ Minimum ${product.minimumStock}${product.expirationDate == null ? '' : ' â€¢ Kedaluwarsa ${DateFormat('d MMM yyyy', 'id_ID').format(product.expirationDate!)}'}',
                  ),
                  trailing: ElevatedButton(
                    onPressed: () => _adjustStock(context, db, product),
                    child: const Text('Sesuaikan'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _adjustStock(
    BuildContext context,
    AppDatabase db,
    Product product,
  ) async {
    final quantity = TextEditingController();
    final note = TextEditingController();
    String type = 'MASUK';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setState) => AlertDialog(
          title: Text('Penyesuaian Stok â€¢ ${product.name}'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'MASUK', label: Text('Stok masuk')),
                    ButtonSegment(value: 'KELUAR', label: Text('Stok keluar')),
                    ButtonSegment(value: 'OPNAME', label: Text('Opname')),
                  ],
                  selected: {type},
                  onSelectionChanged: (values) =>
                      setState(() => type = values.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: quantity,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: type == 'OPNAME' ? 'Jumlah fisik' : 'Jumlah',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(labelText: 'Catatan'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final amount = int.tryParse(quantity.text);
                if (amount == null ||
                    amount < 0 ||
                    (type != 'OPNAME' && amount == 0)) {
                  return;
                }
                if (note.text.trim().isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Catatan/alasan wajib diisi.'),
                    ),
                  );
                  return;
                }
                final nextStock = type == 'MASUK'
                    ? product.stock + amount
                    : type == 'KELUAR'
                    ? product.stock - amount
                    : amount;
                if (nextStock < 0) return;
                final movementQuantity = type == 'OPNAME'
                    ? nextStock - product.stock
                    : amount;
                if (type == 'OPNAME' && movementQuantity == 0) {
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  return;
                }
                await db.transaction(() async {
                  await (db.update(db.products)
                        ..where((tbl) => tbl.id.equals(product.id)))
                      .write(ProductsCompanion(stock: Value(nextStock)));
                  await db
                      .into(db.inventoryMovements)
                      .insert(
                        InventoryMovementsCompanion.insert(
                          productId: product.id,
                          type: type,
                          quantity: movementQuantity,
                          note: Value(note.text.trim()),
                        ),
                      );
                });
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    quantity.dispose();
    note.dispose();
  }
}

class _ReportData {
  const _ReportData({
    required this.transactions,
    required this.items,
    required this.expenses,
    required this.purchases,
  });

  final List<Transaction> transactions;
  final List<TransactionItem> items;
  final List<Expense> expenses;
  final List<Purchase> purchases;
}

class SalesReportScreen extends ConsumerStatefulWidget {
  const SalesReportScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  ConsumerState<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends ConsumerState<SalesReportScreen> {
  String period = 'Semua';
  DateTimeRange? customRange;
  late Future<_ReportData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ({DateTime? start, DateTime? endExclusive})? _periodBounds() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (period) {
      case 'Hari ini':
        return (start: today, endExclusive: null);
      case '7 hari':
        return (
          start: today.subtract(const Duration(days: 6)),
          endExclusive: null,
        );
      case 'Bulan ini':
        return (
          start: DateTime(now.year, now.month),
          endExclusive: DateTime(now.year, now.month + 1),
        );
      case 'Tahun ini':
        return (
          start: DateTime(now.year),
          endExclusive: DateTime(now.year + 1),
        );
      case 'Rentang tanggal':
        if (customRange == null) return null;
        return (
          start: DateTime(
            customRange!.start.year,
            customRange!.start.month,
            customRange!.start.day,
          ),
          endExclusive: DateTime(
            customRange!.end.year,
            customRange!.end.month,
            customRange!.end.day,
          ).add(const Duration(days: 1)),
        );
      default:
        return (start: null, endExclusive: null);
    }
  }

  Future<_ReportData> _load() => _loadReport(ref.read(databaseProvider));

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  Future<_ReportData> _loadReport(AppDatabase db) async {
    final bounds = _periodBounds();
    if (bounds == null) {
      return const _ReportData(
        transactions: [],
        items: [],
        expenses: [],
        purchases: [],
      );
    }
    final results = await Future.wait<Object>([
      db.listTransactionsForReport(
        start: bounds.start,
        endExclusive: bounds.endExclusive,
      ),
      db.listExpensesForReport(
        start: bounds.start,
        endExclusive: bounds.endExclusive,
      ),
      db.listPurchasesForReport(
        start: bounds.start,
        endExclusive: bounds.endExclusive,
      ),
    ]);
    final transactions = results[0] as List<Transaction>;
    final items = await db.listTransactionItemsByTransactionIds(
      transactions
          .where((transaction) => transaction.status != 'REFUND')
          .map((transaction) => transaction.id),
    );
    return _ReportData(
      transactions: transactions,
      items: items,
      expenses: results[1] as List<Expense>,
      purchases: results[2] as List<Purchase>,
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text('Laporan Penjualan'),
        actions: [
          IconButton(
            tooltip: 'Ekspor Excel',
            onPressed: () => _exportExcel(context, db),
            icon: const Icon(Icons.grid_on_outlined),
          ),
          IconButton(
            tooltip: 'Cetak / ekspor PDF',
            onPressed: () => _exportPdf(context, db),
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
          IconButton(
            tooltip: 'Export CSV',
            onPressed: () => _exportCsv(context, db),
            icon: const Icon(Icons.download_outlined),
          ),
        ],
      ),
      body: FutureBuilder<_ReportData>(
        future: _future,
        builder: (_, snapshot) {
          final data = snapshot.data;
          final transactions = data?.transactions ?? const <Transaction>[];
          final items = data?.items ?? const <TransactionItem>[];
          final expenses = data?.expenses ?? const <Expense>[];
          final purchases = data?.purchases ?? const <Purchase>[];
          final loading = snapshot.connectionState == ConnectionState.waiting;
          final completed = transactions
              .where((transaction) => transaction.status != 'REFUND')
              .toList();
          final refunds = transactions
              .where((transaction) => transaction.status == 'REFUND')
              .toList();
          final revenue = completed.fold<int>(
            0,
            (sum, item) => sum + item.total,
          );
          final quantities = <String, int>{};
          for (final item in items) {
            quantities.update(
              item.productName,
              (value) => value + item.quantity,
              ifAbsent: () => item.quantity,
            );
          }
          final ranked = quantities.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));
          final grossProfit = calculateSalesGrossProfit(completed, items);
          final taxTotal = completed.fold<int>(0, (sum, row) => sum + row.tax);
          final payments = <String, int>{};
          for (final transaction in completed) {
            payments.update(
              transaction.paymentMethod,
              (count) => count + 1,
              ifAbsent: () => 1,
            );
          }
          final categoryRows = _salesByCategory(items).entries.toList()
            ..sort((a, b) => b.value.sales.compareTo(a.value.sales));
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _AdminPageHeader(
                  title: 'Performa penjualan',
                  subtitle: 'Ringkasan transaksi dan pendapatan toko.',
                  icon: Icons.query_stats_outlined,
                ),
                const SizedBox(height: 14),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    const Text('Periode'),
                    DropdownButton<String>(
                      value: period,
                      items:
                          const [
                                'Semua',
                                'Hari ini',
                                '7 hari',
                                'Bulan ini',
                                'Tahun ini',
                                'Rentang tanggal',
                              ]
                              .map(
                                (value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(value),
                                ),
                              )
                              .toList(),
                      onChanged: (value) async {
                        if (value == null) return;
                        if (value == 'Rentang tanggal') {
                          final range = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(2000),
                            lastDate: DateTime.now(),
                            initialDateRange: customRange,
                          );
                          if (range == null) return;
                          setState(() => customRange = range);
                        }
                        setState(() => period = value);
                        _refresh();
                      },
                    ),
                    if (period == 'Rentang tanggal' && customRange != null)
                      Text(
                        '${DateFormat('d MMM yyyy', 'id_ID').format(customRange!.start)} â€“ ${DateFormat('d MMM yyyy', 'id_ID').format(customRange!.end)}',
                      ),
                    if (loading)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Wrap(
                      spacing: 36,
                      runSpacing: 18,
                      children: [
                        _ReportMetric(
                          label: 'Transaksi selesai',
                          value: '${completed.length}',
                          icon: Icons.receipt_long_outlined,
                        ),
                        _ReportMetric(
                          label: 'Refund',
                          value: '${refunds.length}',
                          icon: Icons.assignment_return_outlined,
                        ),
                        _ReportMetric(
                          label: 'Penjualan bersih',
                          value: currency.format(revenue),
                          icon: Icons.payments_outlined,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Analitik periode',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 26,
                          runSpacing: 14,
                          children: [
                            _ReportMetric(
                              label: 'Laba kotor produk',
                              value: currency.format(grossProfit),
                              icon: Icons.trending_up_outlined,
                            ),
                            _ReportMetric(
                              label: 'Pajak terkumpul',
                              value: currency.format(taxTotal),
                              icon: Icons.receipt_outlined,
                            ),
                            ...payments.entries.map(
                              (entry) => _ReportMetric(
                                label: 'Pembayaran ${entry.key}',
                                value: '${entry.value} transaksi',
                                icon: Icons.credit_card_outlined,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (categoryRows.isNotEmpty)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Penjualan per kategori Â· nilai item sebelum diskon transaksi dan pajak',
                              ),
                              ...categoryRows.map(
                                (entry) => ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(entry.key),
                                  subtitle: Text(
                                    '${entry.value.quantity} unit',
                                  ),
                                  trailing: Text(
                                    currency.format(entry.value.sales),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 8),
                        if (ranked.isNotEmpty) ...[
                          const Text('Produk terlaris'),
                          ...ranked
                              .take(5)
                              .map(
                                (entry) => ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(entry.key),
                                  trailing: Text('${entry.value} terjual'),
                                ),
                              ),
                          if (ranked.length > 5) ...[
                            const Divider(),
                            const Text('Produk paling sedikit terjual'),
                            ...ranked.reversed
                                .take(5)
                                .map(
                                  (entry) => ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(entry.key),
                                    trailing: Text('${entry.value} terjual'),
                                  ),
                                ),
                          ],
                        ] else
                          const Text(
                            'Belum ada item penjualan pada periode ini.',
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: ExpansionTile(
                    leading: const Icon(Icons.money_off_csred_outlined),
                    title: const Text('Pengeluaran periode'),
                    subtitle: Text(
                      '${expenses.length} catatan Â· ${currency.format(expenses.fold<int>(0, (sum, row) => sum + row.amount))}',
                    ),
                    children: expenses
                        .take(20)
                        .map(
                          (expense) => ListTile(
                            dense: true,
                            title: Text(expense.description),
                            subtitle: Text(
                              '${expense.category} Â· ${DateFormat('d MMM yyyy', 'id_ID').format(expense.createdAt)}',
                            ),
                            trailing: Text(currency.format(expense.amount)),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: ExpansionTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: const Text('Pembelian periode'),
                    subtitle: Text(
                      '${purchases.length} dokumen Â· ${currency.format(purchases.fold<int>(0, (sum, row) => sum + row.total))} Â· Utang ${currency.format(purchases.where((row) => row.status == 'DITERIMA').fold<int>(0, (sum, row) => sum + supplierPurchaseDue(row)))}',
                    ),
                    children: purchases
                        .take(20)
                        .map(
                          (purchase) => ListTile(
                            dense: true,
                            title: Text(purchase.purchaseNumber),
                            subtitle: Text(
                              '${purchase.status} Â· ${DateFormat('d MMM yyyy', 'id_ID').format(purchase.createdAt)}',
                            ),
                            trailing: Text(currency.format(purchase.total)),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Transaksi terbaru',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                if (transactions.isEmpty)
                  const _AdminEmptyState(
                    icon: Icons.bar_chart_outlined,
                    message:
                        'Data penjualan akan muncul setelah transaksi pertama.',
                  ),
                ...transactions.map(
                  (transaction) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primaryContainer,
                          child: Icon(
                            Icons.receipt_long_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        title: Text(
                          transaction.transactionNumber,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          DateFormat(
                            'd MMM yyyy, HH:mm',
                            'id_ID',
                          ).format(transaction.createdAt),
                        ),
                        trailing: Text(
                          currency.format(transaction.total),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Map<String, ({int quantity, int sales})> _salesByCategory(
    List<TransactionItem> items,
  ) {
    final totals = <String, ({int quantity, int sales})>{};
    for (final item in items) {
      final name = item.categoryName.isEmpty
          ? 'Tanpa kategori'
          : item.categoryName;
      final current = totals[name] ?? (quantity: 0, sales: 0);
      totals[name] = (
        quantity: current.quantity + item.quantity,
        sales: current.sales + item.lineTotal,
      );
    }
    return totals;
  }

  Future<void> _exportCsv(BuildContext context, AppDatabase db) async {
    final data = await _loadReport(db);
    final transactions = data.transactions;
    final expenses = data.expenses;
    final purchases = data.purchases;
    final categoryTotals = _salesByCategory(data.items);
    String csvValue(Object value) {
      final text = value.toString().replaceAll('"', '""');
      return '"$text"';
    }

    final rows = <String>[
      'Nomor,Tanggal,Subtotal,Diskon,Pajak,Total,Bayar,Kembalian,Metode,Status',
      ...transactions.map(
        (transaction) => [
          csvValue(transaction.transactionNumber),
          csvValue(transaction.createdAt.toIso8601String()),
          csvValue(transaction.subtotal),
          csvValue(transaction.discount),
          csvValue(transaction.tax),
          csvValue(transaction.total),
          csvValue(transaction.paidAmount),
          csvValue(transaction.changeAmount),
          csvValue(transaction.paymentMethod),
          csvValue(transaction.status),
        ].join(','),
      ),
      '',
      'PENJUALAN PER KATEGORI (nilai item sebelum diskon transaksi dan pajak)',
      'Kategori,Unit,Nilai item',
      ...categoryTotals.entries.map(
        (entry) => [
          csvValue(entry.key),
          csvValue(entry.value.quantity),
          csvValue(entry.value.sales),
        ].join(','),
      ),
      '',
      'PENGELUARAN',
      'Kategori,Keterangan,Tanggal,Nominal,Catatan',
      ...expenses.map(
        (expense) => [
          csvValue(expense.category),
          csvValue(expense.description),
          csvValue(expense.createdAt.toIso8601String()),
          csvValue(expense.amount),
          csvValue(expense.note),
        ].join(','),
      ),
      '',
      'PEMBELIAN',
      'Nomor,Tanggal,Total,Dibayar,Kredit supplier,Utang,Status',
      ...purchases.map(
        (purchase) => [
          csvValue(purchase.purchaseNumber),
          csvValue(purchase.createdAt.toIso8601String()),
          csvValue(purchase.total),
          csvValue(purchase.paidAmount),
          csvValue(purchase.creditApplied),
          csvValue(
            purchase.status == 'DITERIMA' ? supplierPurchaseDue(purchase) : 0,
          ),
          csvValue(purchase.status),
        ].join(','),
      ),
    ];
    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}laporan_penjualan_${DateTime.now().millisecondsSinceEpoch}.csv',
    );
    await file.writeAsString(rows.join('\n'));
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Laporan disimpan: ${file.path}')));
    }
  }

  Future<void> _exportExcel(BuildContext context, AppDatabase db) async {
    final data = await _loadReport(db);
    final transactions = data.transactions;
    final expenses = data.expenses;
    final purchases = data.purchases;
    final categoryTotals = _salesByCategory(data.items);
    final workbook = xlsx.Excel.createExcel();
    workbook.rename('Sheet1', 'Penjualan');
    final salesSheet = workbook['Penjualan'];
    salesSheet.appendRow([
      xlsx.TextCellValue('Nomor'),
      xlsx.TextCellValue('Tanggal'),
      xlsx.TextCellValue('Subtotal'),
      xlsx.TextCellValue('Diskon'),
      xlsx.TextCellValue('Pajak'),
      xlsx.TextCellValue('Total'),
      xlsx.TextCellValue('Dibayar'),
      xlsx.TextCellValue('Kembalian'),
      xlsx.TextCellValue('Metode'),
      xlsx.TextCellValue('Status'),
    ]);
    for (final row in transactions) {
      salesSheet.appendRow([
        xlsx.TextCellValue(row.transactionNumber),
        xlsx.TextCellValue(
          DateFormat('yyyy-MM-dd HH:mm').format(row.createdAt),
        ),
        xlsx.IntCellValue(row.subtotal),
        xlsx.IntCellValue(row.discount),
        xlsx.IntCellValue(row.tax),
        xlsx.IntCellValue(row.total),
        xlsx.IntCellValue(row.paidAmount),
        xlsx.IntCellValue(row.changeAmount),
        xlsx.TextCellValue(row.paymentMethod),
        xlsx.TextCellValue(row.status),
      ]);
    }
    final categorySheet = workbook['Penjualan per kategori'];
    categorySheet.appendRow([
      xlsx.TextCellValue('Kategori'),
      xlsx.TextCellValue('Unit'),
      xlsx.TextCellValue('Nilai item sebelum diskon transaksi dan pajak'),
    ]);
    for (final entry in categoryTotals.entries) {
      categorySheet.appendRow([
        xlsx.TextCellValue(entry.key),
        xlsx.IntCellValue(entry.value.quantity),
        xlsx.IntCellValue(entry.value.sales),
      ]);
    }
    final expenseSheet = workbook['Pengeluaran'];
    expenseSheet.appendRow([
      xlsx.TextCellValue('Kategori'),
      xlsx.TextCellValue('Keterangan'),
      xlsx.TextCellValue('Tanggal'),
      xlsx.TextCellValue('Nominal'),
      xlsx.TextCellValue('Catatan'),
    ]);
    for (final row in expenses) {
      expenseSheet.appendRow([
        xlsx.TextCellValue(row.category),
        xlsx.TextCellValue(row.description),
        xlsx.TextCellValue(
          DateFormat('yyyy-MM-dd HH:mm').format(row.createdAt),
        ),
        xlsx.IntCellValue(row.amount),
        xlsx.TextCellValue(row.note),
      ]);
    }
    final purchaseSheet = workbook['Pembelian'];
    purchaseSheet.appendRow([
      xlsx.TextCellValue('Nomor'),
      xlsx.TextCellValue('Tanggal'),
      xlsx.TextCellValue('Total'),
      xlsx.TextCellValue('Dibayar'),
      xlsx.TextCellValue('Kredit supplier'),
      xlsx.TextCellValue('Utang'),
      xlsx.TextCellValue('Status'),
    ]);
    for (final row in purchases) {
      purchaseSheet.appendRow([
        xlsx.TextCellValue(row.purchaseNumber),
        xlsx.TextCellValue(
          DateFormat('yyyy-MM-dd HH:mm').format(row.createdAt),
        ),
        xlsx.IntCellValue(row.total),
        xlsx.IntCellValue(row.paidAmount),
        xlsx.IntCellValue(row.creditApplied),
        xlsx.IntCellValue(
          row.status == 'DITERIMA' ? supplierPurchaseDue(row) : 0,
        ),
        xlsx.TextCellValue(row.status),
      ]);
    }
    final bytes = workbook.save();
    if (bytes == null || !context.mounted) return;
    try {
      String path;
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        final location = await getSaveLocation(
          suggestedName: 'laporan_penjualan.xlsx',
        );
        if (location == null) return;
        path = location.path;
      } else {
        path = p.join(
          (await getApplicationDocumentsDirectory()).path,
          'laporan_penjualan.xlsx',
        );
      }
      await File(path).writeAsBytes(bytes, flush: true);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Laporan Excel tersimpan di $path')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ekspor Excel gagal: $error')));
      }
    }
  }

  Future<void> _exportPdf(BuildContext context, AppDatabase db) async {
    final data = await _loadReport(db);
    final transactions = [...data.transactions]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final completed = transactions.where((row) => row.status != 'REFUND');
    final refunds = transactions.where((row) => row.status == 'REFUND');
    final expenses = data.expenses;
    final purchases = data.purchases;
    final netRevenue = completed.fold<int>(0, (sum, row) => sum + row.total);
    final refundValue = refunds.fold<int>(0, (sum, row) => sum + row.total);
    final categoryTotals = _salesByCategory(data.items);
    final grossProfit = calculateSalesGrossProfit(completed, data.items);
    final expenseTotal = expenses.fold<int>(0, (sum, row) => sum + row.amount);
    final money = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Text(
            'Laporan Penjualan',
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Periode: $period${customRange == null ? '' : ' (${DateFormat('d MMM yyyy', 'id_ID').format(customRange!.start)} â€“ ${DateFormat('d MMM yyyy', 'id_ID').format(customRange!.end)})'}',
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'Transaksi selesai: ${completed.length}  |  Penjualan bersih: ${money.format(netRevenue)}  |  Refund: ${money.format(refundValue)}',
          ),
          pw.Text(
            'Laba kotor: ${money.format(grossProfit)}  |  Pengeluaran: ${money.format(expenseTotal)}  |  Laba setelah pengeluaran: ${money.format(grossProfit - expenseTotal)}',
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Nomor',
              'Tanggal',
              'Metode',
              'Subtotal',
              'Diskon',
              'Pajak',
              'Total',
              'Status',
            ],
            data: transactions
                .map(
                  (row) => [
                    row.transactionNumber,
                    DateFormat('yyyy-MM-dd HH:mm').format(row.createdAt),
                    row.paymentMethod,
                    money.format(row.subtotal),
                    money.format(row.discount),
                    money.format(row.tax),
                    money.format(row.total),
                    row.status,
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8,
            ),
            cellStyle: const pw.TextStyle(fontSize: 7),
            cellAlignment: pw.Alignment.centerLeft,
            headerDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFE5EFE8),
            ),
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Penjualan per kategori Â· nilai item sebelum diskon transaksi dan pajak',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.TableHelper.fromTextArray(
            headers: const ['Kategori', 'Unit', 'Nilai item'],
            data: categoryTotals.entries
                .map(
                  (entry) => [
                    entry.key,
                    '${entry.value.quantity}',
                    money.format(entry.value.sales),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8,
            ),
            cellStyle: const pw.TextStyle(fontSize: 7),
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Pengeluaran (${money.format(expenses.fold<int>(0, (sum, row) => sum + row.amount))})',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.TableHelper.fromTextArray(
            headers: const ['Kategori', 'Keterangan', 'Tanggal', 'Nominal'],
            data: expenses
                .map(
                  (row) => [
                    row.category,
                    row.description,
                    DateFormat('yyyy-MM-dd HH:mm').format(row.createdAt),
                    money.format(row.amount),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8,
            ),
            cellStyle: const pw.TextStyle(fontSize: 7),
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Pembelian (${money.format(purchases.fold<int>(0, (sum, row) => sum + row.total))})',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Nomor',
              'Tanggal',
              'Total',
              'Dibayar',
              'Kredit supplier',
              'Utang',
              'Status',
            ],
            data: purchases
                .map(
                  (row) => [
                    row.purchaseNumber,
                    DateFormat('yyyy-MM-dd HH:mm').format(row.createdAt),
                    money.format(row.total),
                    money.format(row.paidAmount),
                    money.format(row.creditApplied),
                    money.format(
                      row.status == 'DITERIMA' ? supplierPurchaseDue(row) : 0,
                    ),
                    row.status,
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8,
            ),
            cellStyle: const pw.TextStyle(fontSize: 7),
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (_) => document.save());
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Laporan PDF siap dicetak atau disimpan.'),
        ),
      );
    }
  }
}

class _ReportMetric extends StatelessWidget {
  const _ReportMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: Theme.of(context).colorScheme.primary),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 3),
            Text(value, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      ],
    );
  }
}

class _SupplierPurchaseData {
  const _SupplierPurchaseData({
    required this.suppliers,
    required this.purchases,
    required this.itemsByPurchase,
    required this.creditBalances,
    required this.total,
    required this.offset,
  });

  final List<Supplier> suppliers;
  final List<Purchase> purchases;
  final Map<int, List<PurchaseItem>> itemsByPurchase;
  final Map<int, int> creditBalances;
  final int total;
  final int offset;
}

class SupplierPurchaseScreen extends ConsumerStatefulWidget {
  const SupplierPurchaseScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  ConsumerState<SupplierPurchaseScreen> createState() =>
      _SupplierPurchaseScreenState();
}

class _SupplierPurchaseScreenState
    extends ConsumerState<SupplierPurchaseScreen> {
  static const _pageSize = 50;
  String _status = 'Semua';
  int? _supplierId;
  DateTimeRange? _range;
  late Future<_SupplierPurchaseData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_SupplierPurchaseData> _load({int offset = 0}) async {
    final db = ref.read(databaseProvider);
    final endExclusive = _range == null
        ? null
        : DateTime(
            _range!.end.year,
            _range!.end.month,
            _range!.end.day,
          ).add(const Duration(days: 1));
    final start = _range?.start;
    final status = _status == 'Semua' ? null : _status;
    final suppliers = await (db.select(
      db.suppliers,
    )..orderBy([(row) => OrderingTerm.asc(row.name)])).get();
    final results = await Future.wait([
      db.listPurchasesPage(
        start: start,
        endExclusive: endExclusive,
        status: status,
        supplierId: _supplierId,
        limit: _pageSize,
        offset: offset,
      ),
      db.countPurchases(
        start: start,
        endExclusive: endExclusive,
        status: status,
        supplierId: _supplierId,
      ),
    ]);
    final purchases = results[0] as List<Purchase>;
    final total = results[1] as int;
    final items = await db.listPurchaseItemsByPurchaseIds(
      purchases.map((purchase) => purchase.id),
    );
    final credits = await (db.select(
      db.supplierCredits,
    )..where((row) => row.remainingAmount.isBiggerThanValue(0))).get();
    final balances = <int, int>{};
    for (final credit in credits) {
      balances.update(
        credit.supplierId,
        (amount) => amount + credit.remainingAmount,
        ifAbsent: () => credit.remainingAmount,
      );
    }
    final itemsByPurchase = <int, List<PurchaseItem>>{};
    for (final item in items) {
      (itemsByPurchase[item.purchaseId] ??= []).add(item);
    }
    return _SupplierPurchaseData(
      suppliers: suppliers,
      purchases: purchases,
      itemsByPurchase: itemsByPurchase,
      creditBalances: balances,
      total: total,
      offset: offset,
    );
  }

  void _refresh({int offset = 0}) {
    setState(() {
      _future = _load(offset: offset);
    });
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _range,
    );
    if (picked != null) {
      setState(() => _range = picked);
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final money = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text('Supplier & pembelian'),
      ),
      body: FutureBuilder<_SupplierPurchaseData>(
        future: _future,
        builder: (context, snapshot) {
          final data = snapshot.data;
          final suppliers = data?.suppliers ?? const <Supplier>[];
          final purchases = data?.purchases ?? const <Purchase>[];
          final total = data?.total ?? 0;
          final offset = data?.offset ?? 0;
          final loading = snapshot.connectionState == ConnectionState.waiting;
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
            children: [
              _AdminPageHeader(
                title: 'Supplier & pembelian',
                subtitle:
                    'Catat barang masuk, saldo utang, pembayaran, dan retur supplier.',
                icon: Icons.local_shipping_outlined,
                count: '${suppliers.length} supplier Â· $total pembelian',
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      await _addSupplier(context, db);
                      if (mounted) _refresh();
                    },
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Tambah supplier'),
                  ),
                  FilledButton.icon(
                    onPressed: suppliers.isEmpty
                        ? null
                        : () async {
                            await _addPurchase(context, db, suppliers);
                            if (mounted) _refresh();
                          },
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Catat pembelian'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Daftar supplier',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (suppliers.isEmpty)
                const _AdminEmptyState(
                  icon: Icons.local_shipping_outlined,
                  message: 'Tambahkan supplier untuk mulai mencatat pembelian.',
                ),
              ...suppliers.map(
                (supplier) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.storefront_outlined),
                    title: Text(supplier.name),
                    subtitle: Text(
                      [
                        supplier.contactName,
                        supplier.phone,
                        supplier.address,
                      ].where((value) => value.trim().isNotEmpty).join(' Â· '),
                    ),
                    trailing: IconButton(
                      tooltip: 'Ubah supplier',
                      onPressed: () async {
                        await _addSupplier(context, db, existing: supplier);
                        if (mounted) _refresh();
                      },
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
                ),
              ),
              _buildSupplierCreditCard(
                context,
                suppliers,
                data?.creditBalances ?? const <int, int>{},
                money,
              ),
              const SizedBox(height: 20),
              Text(
                'Riwayat pembelian & utang',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DropdownButton<String>(
                    value: _status,
                    items:
                        const [
                              'Semua',
                              'DRAFT',
                              'MENUNGGU',
                              'DISETUJUI',
                              'DITERIMA',
                              'DIBATALKAN',
                            ]
                            .map(
                              (s) => DropdownMenuItem(value: s, child: Text(s)),
                            )
                            .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _status = value);
                      _refresh();
                    },
                  ),
                  DropdownButton<int?>(
                    value: _supplierId,
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Semua supplier'),
                      ),
                      ...suppliers.map(
                        (supplier) => DropdownMenuItem<int?>(
                          value: supplier.id,
                          child: Text(supplier.name),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _supplierId = value);
                      _refresh();
                    },
                  ),
                  OutlinedButton.icon(
                    onPressed: _pickRange,
                    icon: const Icon(Icons.date_range_outlined),
                    label: Text(
                      _range == null
                          ? 'Filter tanggal'
                          : '${DateFormat('d/M/yy').format(_range!.start)} - ${DateFormat('d/M/yy').format(_range!.end)}',
                    ),
                  ),
                  if (_range != null ||
                      _status != 'Semua' ||
                      _supplierId != null)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _status = 'Semua';
                          _supplierId = null;
                          _range = null;
                        });
                        _refresh();
                      },
                      child: const Text('Reset'),
                    ),
                  if (loading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (!loading && purchases.isEmpty)
                const _AdminEmptyState(
                  icon: Icons.receipt_long_outlined,
                  message: 'Tidak ada pembelian yang cocok dengan filter.',
                ),
              ...purchases.map((purchase) {
                final supplier = suppliers
                    .where((item) => item.id == purchase.supplierId)
                    .firstOrNull;
                final due = purchase.status == 'DITERIMA'
                    ? supplierPurchaseDue(purchase)
                    : 0;
                final items = data?.itemsByPurchase[purchase.id] ?? const [];
                return Card(
                  child: ExpansionTile(
                    leading: Icon(
                      Icons.inventory_2_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: Text(
                      purchase.purchaseNumber,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${supplier?.name ?? 'Supplier'} Â· ${DateFormat('d MMM yyyy', 'id_ID').format(purchase.createdAt)} Â· ${purchase.status} Â· ${due > 0
                          ? 'Utang ${money.format(due)}'
                          : purchase.creditApplied > 0
                          ? 'Kredit dipakai ${money.format(purchase.creditApplied)}'
                          : 'Lunas'}',
                    ),
                    trailing: Text(
                      money.format(purchase.total),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    children: [
                      ListTile(
                        leading: const Icon(Icons.print_outlined),
                        title: const Text('Cetak dokumen pembelian'),
                        subtitle: const Text(
                          'Buka pratinjau dan pilih printer atau simpan sebagai PDF.',
                        ),
                        onTap: () => _printPurchase(
                          context,
                          purchase,
                          supplier?.name ?? 'Supplier',
                          items,
                        ),
                      ),
                      if (purchase.status == 'MENUNGGU')
                        ListTile(
                          title: const Text(
                            'Purchase order menunggu persetujuan',
                          ),
                          trailing: Wrap(
                            children: [
                              TextButton(
                                onPressed: () async {
                                  await _cancelOrder(context, db, purchase);
                                  if (mounted) _refresh();
                                },
                                child: const Text('Batalkan'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  await _approveOrder(context, db, purchase);
                                  if (mounted) _refresh();
                                },
                                icon: const Icon(Icons.verified_outlined),
                                label: const Text('Setujui'),
                              ),
                            ],
                          ),
                        ),
                      if (purchase.status == 'DRAFT')
                        ListTile(
                          title: const Text('Draft belum dikirim ke supplier'),
                          trailing: Wrap(
                            children: [
                              TextButton(
                                onPressed: () async {
                                  await _cancelOrder(context, db, purchase);
                                  if (mounted) _refresh();
                                },
                                child: const Text('Hapus draft'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  await _submitOrder(context, db, purchase);
                                  if (mounted) _refresh();
                                },
                                icon: const Icon(Icons.send_outlined),
                                label: const Text('Kirim PO'),
                              ),
                            ],
                          ),
                        ),
                      if (purchase.status == 'DISETUJUI')
                        ListTile(
                          title: const Text(
                            'PO disetujui, stok belum bertambah',
                          ),
                          trailing: Wrap(
                            children: [
                              TextButton(
                                onPressed: () async {
                                  await _cancelOrder(context, db, purchase);
                                  if (mounted) _refresh();
                                },
                                child: const Text('Batalkan'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  await _receiveOrder(context, db, purchase);
                                  if (mounted) _refresh();
                                },
                                icon: const Icon(Icons.inventory_2_outlined),
                                label: const Text('Terima barang'),
                              ),
                            ],
                          ),
                        ),
                      if (due > 0)
                        ListTile(
                          title: const Text('Sisa utang supplier'),
                          subtitle: Text(money.format(due)),
                          trailing: FilledButton.tonalIcon(
                            onPressed: () async {
                              await _payDebt(context, db, purchase);
                              if (mounted) _refresh();
                            },
                            icon: const Icon(Icons.payments_outlined),
                            label: const Text('Bayar'),
                          ),
                        ),
                      if (purchase.creditApplied > 0)
                        ListTile(
                          title: const Text('Kredit supplier digunakan'),
                          subtitle: Text(money.format(purchase.creditApplied)),
                        ),
                      ...items.map(
                        (item) => ListTile(
                          title: Text(item.productName),
                          subtitle: Text(
                            '${item.quantity} Ã— ${money.format(item.unitCost)} Â· retur ${item.returnedQuantity}',
                          ),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              if (purchase.status == 'DITERIMA' &&
                                  item.returnedQuantity < item.quantity)
                                IconButton(
                                  tooltip: 'Retur barang',
                                  onPressed: () async {
                                    await _returnItem(context, db, item);
                                    if (mounted) _refresh();
                                  },
                                  icon: const Icon(
                                    Icons.assignment_return_outlined,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              if (total > _pageSize)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: offset <= 0
                            ? null
                            : () => _refresh(
                                offset: (offset - _pageSize).clamp(0, total),
                              ),
                        child: const Text('Sebelumnya'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          '${offset + 1}-${(offset + purchases.length).clamp(0, total)} dari $total',
                        ),
                      ),
                      OutlinedButton(
                        onPressed: offset + _pageSize >= total
                            ? null
                            : () => _refresh(offset: offset + _pageSize),
                        child: const Text('Berikutnya'),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSupplierCreditCard(
    BuildContext context,
    List<Supplier> suppliers,
    Map<int, int> balances,
    NumberFormat money,
  ) {
    final availableCredits = suppliers
        .where((supplier) => balances.containsKey(supplier.id))
        .toList();
    if (availableCredits.isEmpty) {
      return const SizedBox.shrink();
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kredit supplier tersedia',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            ...availableCredits.map(
              (supplier) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(supplier.name),
                trailing: Text(money.format(balances[supplier.id])),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _printPurchase(
    BuildContext context,
    Purchase purchase,
    String supplierName,
    List<PurchaseItem> items,
  ) async {
    final money = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Text(
            purchase.status == 'DRAFT' ||
                    purchase.status == 'MENUNGGU' ||
                    purchase.status == 'DISETUJUI'
                ? 'PURCHASE ORDER'
                : 'BUKTI PEMBELIAN',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 12),
          pw.Text('Nomor: ${purchase.purchaseNumber}'),
          pw.Text('Supplier: $supplierName'),
          pw.Text(
            'Tanggal: ${DateFormat('d MMMM yyyy, HH:mm', 'id_ID').format(purchase.createdAt)}',
          ),
          pw.Text('Status: ${purchase.status}'),
          pw.SizedBox(height: 18),
          pw.TableHelper.fromTextArray(
            headers: ['Produk', 'Jumlah', 'Harga beli', 'Subtotal'],
            data: items
                .map(
                  (item) => [
                    item.productName,
                    '${item.quantity - item.returnedQuantity}',
                    money.format(item.unitCost),
                    money.format(
                      (item.quantity - item.returnedQuantity) * item.unitCost,
                    ),
                  ],
                )
                .toList(),
          ),
          pw.SizedBox(height: 16),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Total: ${money.format(purchase.total)}'),
                pw.Text('Dibayar: ${money.format(purchase.paidAmount)}'),
                pw.Text(
                  'Kredit supplier: ${money.format(purchase.creditApplied)}',
                ),
                pw.Text(
                  'Sisa: ${money.format(supplierPurchaseDue(purchase))}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 30),
          pw.Text('Dicetak dari sistem POS.'),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => document.save());
  }

  Future<void> _addSupplier(
    BuildContext context,
    AppDatabase db, {
    Supplier? existing,
  }) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final contact = TextEditingController(text: existing?.contactName ?? '');
    final phone = TextEditingController(text: existing?.phone ?? '');
    final address = TextEditingController(text: existing?.address ?? '');
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(existing == null ? 'Tambah supplier' : 'Ubah supplier'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Nama supplier'),
              ),
              TextField(
                controller: contact,
                decoration: const InputDecoration(labelText: 'Nama kontak'),
              ),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Telepon'),
              ),
              TextField(
                controller: address,
                decoration: const InputDecoration(labelText: 'Alamat'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (save == true && name.text.trim().isNotEmpty) {
      try {
        if (existing == null) {
          if (name.text.trim().isEmpty) {
            throw ArgumentError('Nama supplier wajib diisi');
          }
          await db
              .into(db.suppliers)
              .insert(
                SuppliersCompanion.insert(
                  name: name.text.trim(),
                  contactName: Value(contact.text.trim()),
                  phone: Value(phone.text.trim()),
                  address: Value(address.text.trim()),
                ),
              );
        } else {
          await db.updateSupplier(
            supplierId: existing.id,
            name: name.text,
            contactName: contact.text,
            phone: phone.text,
            address: address.text,
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Nama supplier sudah digunakan.')),
          );
        }
      }
    }
    name.dispose();
    contact.dispose();
    phone.dispose();
    address.dispose();
  }

  Future<void> _addPurchase(
    BuildContext context,
    AppDatabase db,
    List<Supplier> suppliers,
  ) async {
    final products = await (db.select(
      db.products,
    )..where((row) => row.isActive.equals(true))).get();
    if (!context.mounted) return;
    if (products.isEmpty) return;
    var supplierId = suppliers.first.id;
    var productId = products.first.id;
    final lines = <PurchaseLineInput>[];
    final quantity = TextEditingController(text: '1');
    final cost = TextEditingController(text: '${products.first.costPrice}');
    final paid = TextEditingController(text: '0');
    final accepted = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Catat penerimaan barang'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: supplierId,
                    decoration: const InputDecoration(labelText: 'Supplier'),
                    items: suppliers
                        .map(
                          (item) => DropdownMenuItem(
                            value: item.id,
                            child: Text(item.name),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => supplierId = value);
                    },
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: productId,
                    decoration: const InputDecoration(labelText: 'Produk'),
                    items: products
                        .map(
                          (item) => DropdownMenuItem(
                            value: item.id,
                            child: Text('${item.name} â€¢ stok ${item.stock}'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          productId = value;
                          cost.text =
                              '${products.firstWhere((p) => p.id == value).costPrice}';
                        });
                      }
                    },
                  ),
                  TextField(
                    controller: quantity,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah diterima',
                    ),
                  ),
                  TextField(
                    controller: cost,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harga beli per unit',
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () {
                        final count = int.tryParse(quantity.text);
                        final price = int.tryParse(cost.text);
                        if (count == null ||
                            count <= 0 ||
                            price == null ||
                            price <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Jumlah dan harga beli harus lebih besar dari nol.',
                              ),
                            ),
                          );
                          return;
                        }
                        setState(() {
                          lines.add((
                            productId: productId,
                            quantity: count,
                            unitCost: price,
                          ));
                          quantity.text = '1';
                        });
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah item ke dokumen'),
                    ),
                  ),
                  if (lines.isNotEmpty) ...[
                    const Divider(),
                    ...lines.indexed.map((entry) {
                      final line = entry.$2;
                      final product = products.firstWhere(
                        (item) => item.id == line.productId,
                      );
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(product.name),
                        subtitle: Text(
                          '${line.quantity} Ã— ${NumberFormat.decimalPattern('id_ID').format(line.unitCost)}',
                        ),
                        trailing: IconButton(
                          tooltip: 'Hapus item',
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              setState(() => lines.removeAt(entry.$1)),
                        ),
                      );
                    }),
                    Text(
                      'Total dokumen: ${NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(lines.fold<int>(0, (sum, line) => sum + line.quantity * line.unitCost))}',
                    ),
                  ],
                  TextField(
                    controller: paid,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Dibayar sekarang',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 0),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () {
                if (lines.isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Tambahkan setidaknya satu item PO.'),
                    ),
                  );
                  return;
                }
                Navigator.pop(dialogContext, 2);
              },
              child: const Text('Buat PO menunggu'),
            ),
            TextButton(
              onPressed: () {
                if (lines.isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Tambahkan setidaknya satu item draft.'),
                    ),
                  );
                  return;
                }
                Navigator.pop(dialogContext, 3);
              },
              child: const Text('Simpan draft'),
            ),
            FilledButton(
              onPressed: () {
                if (lines.isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Tambahkan setidaknya satu item pembelian.',
                      ),
                    ),
                  );
                  return;
                }
                Navigator.pop(dialogContext, 1);
              },
              child: const Text('Simpan & tambah stok'),
            ),
          ],
        ),
      ),
    );
    if (accepted == 1 || accepted == 2 || accepted == 3) {
      try {
        final now = DateTime.now();
        final number =
            'PO-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.microsecondsSinceEpoch}';
        if (accepted == 2) {
          await db.createPurchaseOrder(
            purchaseNumber: number,
            supplierId: supplierId,
            items: List<PurchaseLineInput>.of(lines),
          );
        } else if (accepted == 3) {
          await db.createPurchaseOrder(
            purchaseNumber: number,
            supplierId: supplierId,
            items: List<PurchaseLineInput>.of(lines),
            status: 'DRAFT',
          );
        } else {
          await db.recordPurchaseBatch(
            purchaseNumber: number,
            supplierId: supplierId,
            items: List<PurchaseLineInput>.of(lines),
            paidAmount: int.parse(paid.text),
          );
        }
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Pembelian gagal: $error')));
        }
      }
    }
    quantity.dispose();
    cost.dispose();
    paid.dispose();
  }

  Future<void> _approveOrder(
    BuildContext context,
    AppDatabase db,
    Purchase purchase,
  ) async {
    try {
      await db.approvePurchaseOrder(purchase.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _submitOrder(
    BuildContext context,
    AppDatabase db,
    Purchase purchase,
  ) async {
    try {
      await db.submitPurchaseOrder(purchase.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _receiveOrder(
    BuildContext context,
    AppDatabase db,
    Purchase purchase,
  ) async {
    try {
      await db.receivePurchaseOrder(purchase.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _cancelOrder(
    BuildContext context,
    AppDatabase db,
    Purchase purchase,
  ) async {
    try {
      await db.cancelPurchaseOrder(purchase.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _payDebt(
    BuildContext context,
    AppDatabase db,
    Purchase purchase,
  ) async {
    final amount = TextEditingController(
      text: '${supplierPurchaseDue(purchase)}',
    );
    final note = TextEditingController();
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pembayaran utang supplier'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nominal pembayaran',
                ),
              ),
              TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'Catatan'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Simpan pembayaran'),
          ),
        ],
      ),
    );
    if (save == true) {
      try {
        await db.paySupplierDebt(
          purchaseId: purchase.id,
          amount: int.parse(amount.text),
          note: note.text,
        );
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('$error')));
        }
      }
    }
    amount.dispose();
    note.dispose();
  }

  Future<void> _returnItem(
    BuildContext context,
    AppDatabase db,
    PurchaseItem item,
  ) async {
    final quantity = TextEditingController(
      text: '${item.quantity - item.returnedQuantity}',
    );
    final note = TextEditingController(text: 'Retur ke supplier');
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Retur ${item.productName}'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: quantity,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText:
                      'Jumlah (maks ${item.quantity - item.returnedQuantity})',
                ),
              ),
              TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'Alasan retur'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Proses retur'),
          ),
        ],
      ),
    );
    if (save == true) {
      try {
        await db.returnPurchaseItems(
          purchaseItemId: item.id,
          quantity: int.parse(quantity.text),
          note: note.text,
        );
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('$error')));
        }
      }
    }
    quantity.dispose();
    note.dispose();
  }
}

class ExpenseManagementScreen extends ConsumerStatefulWidget {
  const ExpenseManagementScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  ConsumerState<ExpenseManagementScreen> createState() =>
      _ExpenseManagementScreenState();
}

class _ExpenseManagementScreenState
    extends ConsumerState<ExpenseManagementScreen> {
  static const _pageSize = 50;
  final _searchController = TextEditingController();
  String _query = '';
  String? _category;
  DateTimeRange? _range;
  late Future<
    ({_PagedResult<Expense> page, int todayTotal, List<String> categories})
  >
  _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<
    ({_PagedResult<Expense> page, int todayTotal, List<String> categories})
  >
  _load({int offset = 0}) {
    final db = ref.read(databaseProvider);
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final endExclusive = _range == null
        ? null
        : DateTime(
            _range!.end.year,
            _range!.end.month,
            _range!.end.day,
          ).add(const Duration(days: 1));
    final start = _range?.start;
    return Future.wait([
      db.listExpensesPage(
        start: start,
        endExclusive: endExclusive,
        category: _category,
        query: _query,
        limit: _pageSize,
        offset: offset,
      ),
      db.countExpenses(
        start: start,
        endExclusive: endExclusive,
        category: _category,
        query: _query,
      ),
      db.sumExpenses(
        start: todayStart,
        endExclusive: todayStart.add(const Duration(days: 1)),
      ),
      db.listExpenseCategories(),
    ]).then(
      (values) => (
        page: _PagedResult<Expense>(
          items: values[0] as List<Expense>,
          total: values[1] as int,
          offset: offset,
        ),
        todayTotal: values[2] as int,
        categories: values[3] as List<String>,
      ),
    );
  }

  void _refresh({int offset = 0}) {
    setState(() {
      _future = _load(offset: offset);
    });
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _range,
    );
    if (picked != null) {
      setState(() => _range = picked);
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final money = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text('Pengeluaran'),
      ),
      body:
          FutureBuilder<
            ({
              _PagedResult<Expense> page,
              int todayTotal,
              List<String> categories,
            })
          >(
            future: _future,
            builder: (context, snapshot) {
              final data = snapshot.data;
              final expenses = data?.page.items ?? const <Expense>[];
              final total = data?.page.total ?? 0;
              final offset = data?.page.offset ?? 0;
              final categories = data?.categories ?? const <String>[];
              final loading =
                  snapshot.connectionState == ConnectionState.waiting;
              return ListView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                children: [
                  _AdminPageHeader(
                    title: 'Pengeluaran toko',
                    subtitle:
                        'Catat biaya operasional agar laporan menggambarkan kondisi usaha.',
                    icon: Icons.money_off_csred_outlined,
                    count: 'Hari ini ${money.format(data?.todayTotal ?? 0)}',
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final saved = await _addExpense(context, db);
                        if (saved) _refresh();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Catat pengeluaran'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 260,
                        child: TextField(
                          controller: _searchController,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Cari keterangan/catatan...',
                            isDense: true,
                          ),
                          onSubmitted: (value) {
                            _query = value.trim();
                            _refresh();
                          },
                        ),
                      ),
                      DropdownButton<String?>(
                        value: _category,
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Semua kategori'),
                          ),
                          ...categories.map(
                            (category) => DropdownMenuItem<String?>(
                              value: category,
                              child: Text(category),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _category = value);
                          _refresh();
                        },
                      ),
                      OutlinedButton.icon(
                        onPressed: _pickRange,
                        icon: const Icon(Icons.date_range_outlined),
                        label: Text(
                          _range == null
                              ? 'Filter tanggal'
                              : '${DateFormat('d/M/yy').format(_range!.start)} - ${DateFormat('d/M/yy').format(_range!.end)}',
                        ),
                      ),
                      if (_range != null ||
                          _query.isNotEmpty ||
                          _category != null)
                        TextButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _query = '';
                              _category = null;
                              _range = null;
                            });
                            _refresh();
                          },
                          child: const Text('Reset'),
                        ),
                      if (loading)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (!loading && expenses.isEmpty)
                    const _AdminEmptyState(
                      icon: Icons.receipt_long_outlined,
                      message:
                          'Tidak ada pengeluaran yang cocok dengan filter.',
                    ),
                  ...expenses.map(
                    (expense) => Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primaryContainer,
                          child: Icon(
                            Icons.payments_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        title: Text(
                          expense.description,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${expense.category} Â· ${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(expense.createdAt)}${expense.note.isEmpty ? '' : ' Â· ${expense.note}'}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              money.format(expense.amount),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Aksi pengeluaran',
                              onSelected: (action) async {
                                if (action == 'edit') {
                                  final saved = await _addExpense(
                                    context,
                                    db,
                                    existing: expense,
                                  );
                                  if (saved) _refresh();
                                } else {
                                  final deleted = await _deleteExpense(
                                    context,
                                    db,
                                    expense,
                                  );
                                  if (deleted) _refresh();
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: ListTile(
                                    dense: true,
                                    leading: Icon(Icons.edit_outlined),
                                    title: Text('Ubah'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: ListTile(
                                    dense: true,
                                    leading: Icon(Icons.delete_outline),
                                    title: Text('Hapus'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (total > _pageSize)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton(
                            onPressed: offset <= 0
                                ? null
                                : () => _refresh(
                                    offset: (offset - _pageSize).clamp(
                                      0,
                                      total,
                                    ),
                                  ),
                            child: const Text('Sebelumnya'),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Text(
                              '${offset + 1}-${(offset + expenses.length).clamp(0, total)} dari $total',
                            ),
                          ),
                          OutlinedButton(
                            onPressed: offset + _pageSize >= total
                                ? null
                                : () => _refresh(offset: offset + _pageSize),
                            child: const Text('Berikutnya'),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
    );
  }

  Future<bool> _addExpense(
    BuildContext context,
    AppDatabase db, {
    Expense? existing,
  }) async {
    const categories = [
      'Operasional',
      'Transportasi',
      'Listrik & air',
      'Perlengkapan',
      'Gaji',
      'Lainnya',
    ];
    final categoryChoices = [
      ...categories,
      if (existing != null && !categories.contains(existing.category))
        existing.category,
    ];
    var category = existing?.category ?? categories.first;
    final description = TextEditingController(
      text: existing?.description ?? '',
    );
    final amount = TextEditingController(
      text: existing?.amount.toString() ?? '',
    );
    final note = TextEditingController(text: existing?.note ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(
            existing == null ? 'Catat pengeluaran' : 'Ubah pengeluaran',
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: categoryChoices
                      .map(
                        (item) =>
                            DropdownMenuItem(value: item, child: Text(item)),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => category = value);
                    }
                  },
                ),
                TextField(
                  controller: description,
                  decoration: const InputDecoration(labelText: 'Keterangan'),
                ),
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nominal',
                    prefixText: 'Rp ',
                  ),
                ),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(existing == null ? 'Simpan' : 'Simpan perubahan'),
            ),
          ],
        ),
      ),
    );
    var success = false;
    if (saved == true) {
      try {
        final expenseAmount = int.tryParse(amount.text);
        if (expenseAmount == null) {
          throw ArgumentError('Nominal harus berupa angka');
        }
        if (existing == null) {
          await db.recordExpense(
            category: category,
            description: description.text,
            amount: expenseAmount,
            note: note.text,
          );
        } else {
          await db.updateExpense(
            expenseId: existing.id,
            category: category,
            description: description.text,
            amount: expenseAmount,
            note: note.text,
          );
        }
        success = true;
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Pengeluaran gagal disimpan: $error')),
          );
        }
      }
    }
    description.dispose();
    amount.dispose();
    note.dispose();
    return success;
  }

  Future<bool> _deleteExpense(
    BuildContext context,
    AppDatabase db,
    Expense expense,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus pengeluaran?'),
        content: Text('Catatan "${expense.description}" akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
    try {
      await db.deleteExpense(expense.id);
      return true;
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pengeluaran gagal dihapus: $error')),
        );
      }
      return false;
    }
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: showBackButton,
        title: const Text('Pengaturan Toko'),
      ),
      body: StreamBuilder<List<StoreSetting>>(
        stream: db.select(db.storeSettings).watch(),
        builder: (_, snapshot) {
          final setting = snapshot.data?.firstOrNull;
          if (setting == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return _SettingsForm(db: db, setting: setting);
        },
      ),
    );
  }
}

class _SettingsForm extends StatefulWidget {
  const _SettingsForm({required this.db, required this.setting});

  final AppDatabase db;
  final StoreSetting setting;

  @override
  State<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<_SettingsForm> {
  late final name = TextEditingController(text: widget.setting.storeName);
  late final address = TextEditingController(text: widget.setting.address);
  late final phone = TextEditingController(text: widget.setting.phone);
  late final tax = TextEditingController(text: '${widget.setting.taxPercent}');

  Future<String> _backupPath() async {
    final directory = await getApplicationDocumentsDirectory();
    return p.join(directory.path, 'kasir_backup.sqlite');
  }

  Future<File?> _findValidBackup() async {
    final path = await _backupPath();
    final primary = File(path);
    final previous = File('$path.previous');
    if (await primary.exists()) {
      try {
        await AppDatabase.validateBackup(primary);
        return primary;
      } catch (error) {
        if (!await previous.exists()) rethrow;
        await AppDatabase.validateBackup(previous);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Backup utama tidak valid; memakai cadangan sebelumnya: $error',
              ),
            ),
          );
        }
        return previous;
      }
    }
    if (await previous.exists()) {
      await AppDatabase.validateBackup(previous);
      return previous;
    }
    return null;
  }

  Future<void> _backupDatabase() async {
    File? temporary;
    try {
      final destination = File(await _backupPath());
      temporary = File(
        '${destination.path}.tmp.${DateTime.now().microsecondsSinceEpoch}',
      );
      final previous = File('${destination.path}.previous');
      await widget.db.createBackupSnapshot(temporary);
      await AppDatabase.validateBackup(temporary);
      if (await previous.exists()) await previous.delete();
      if (await destination.exists()) {
        await destination.rename(previous.path);
      }
      try {
        await temporary.rename(destination.path);
      } catch (_) {
        if (!await destination.exists() && await previous.exists()) {
          await previous.rename(destination.path);
        }
        rethrow;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup disimpan ke ${destination.path}')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Backup gagal: $error')));
      }
    } finally {
      if (temporary != null && await temporary.exists()) {
        await temporary.delete();
      }
    }
  }

  Future<void> _restoreDatabase() async {
    File? staging;
    try {
      final backup = await _findValidBackup();
      if (backup == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File backup belum tersedia')),
          );
        }
        return;
      }
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Restore database?'),
          content: Text(
            'Data saat ini akan diganti dengan ${p.basename(backup.path)}. '
            'Salinan database saat ini akan disimpan sebelum restore. '
            'Aplikasi akan ditutup setelah restore.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      final support = await getApplicationSupportDirectory();
      final documents = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      final target = File(p.join(support.path, 'kasir_local.sqlite'));
      staging = File(p.join(support.path, 'kasir_local.restore.$timestamp'));
      final recovery = File(p.join(support.path, 'kasir_local.before_restore'));
      final recoverySnapshot = File(
        p.join(documents.path, 'kasir_before_restore_$timestamp.sqlite'),
      );
      await widget.db.createBackupSnapshot(recoverySnapshot);
      await AppDatabase.validateBackup(recoverySnapshot);
      await backup.copy(staging.path);
      await AppDatabase.validateBackup(staging);
      await widget.db.close();

      var targetMoved = false;
      var replacementInstalled = false;
      try {
        if (await target.exists()) {
          if (await recovery.exists()) await recovery.delete();
          await target.rename(recovery.path);
          targetMoved = true;
        }
        await staging.rename(target.path);
        replacementInstalled = true;
        await AppDatabase.validateBackup(target);
      } catch (error) {
        if (replacementInstalled && await target.exists()) {
          await target.delete();
        }
        if (targetMoved && await recovery.exists()) {
          await recovery.rename(target.path);
        }
        if (mounted) {
          await showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('Restore gagal'),
              content: Text(
                'Database sebelumnya dipulihkan. Tutup lalu buka kembali '
                'aplikasi. Detail: $error',
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Tutup aplikasi'),
                ),
              ],
            ),
          );
        }
        await SystemNavigator.pop();
        return;
      }
      await SystemNavigator.pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Restore gagal: $error')));
      }
    } finally {
      if (staging != null && await staging.exists()) {
        await staging.delete();
      }
    }
  }

  @override
  void dispose() {
    name.dispose();
    address.dispose();
    phone.dispose();
    tax.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          Icons.storefront_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Informasi toko',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Atur detail struk dan identitas usaha.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nama toko'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: address,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Alamat toko'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor telepon',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tax,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Pajak',
                      suffixText: '%',
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        final taxPercent = int.tryParse(tax.text);
                        if (taxPercent == null ||
                            taxPercent < 0 ||
                            taxPercent > 100) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Pajak harus berada antara 0 sampai 100%',
                                ),
                              ),
                            );
                          }
                          return;
                        }
                        await (widget.db.update(
                          widget.db.storeSettings,
                        )..where((tbl) => tbl.id.equals(1))).write(
                          StoreSettingsCompanion(
                            storeName: Value(name.text.trim()),
                            address: Value(address.text.trim()),
                            phone: Value(phone.text.trim()),
                            taxPercent: Value(taxPercent),
                          ),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Pengaturan tersimpan'),
                            ),
                          );
                        }
                      },
                      child: const Text('Simpan Pengaturan'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Database',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Simpan salinan atau pulihkan data toko.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _backupDatabase,
                        icon: const Icon(Icons.backup_outlined),
                        label: const Text('Backup Database'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _restoreDatabase,
                        icon: const Icon(Icons.restore_outlined),
                        label: const Text('Restore Database'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
