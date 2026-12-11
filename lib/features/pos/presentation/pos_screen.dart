import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/pos_calculator.dart';
import '../../../shared/providers.dart';
import '../../../shared/widgets/store_name_text.dart';
import '../../authentication/presentation/admin_login_dialog.dart';
import '../../dashboard/presentation/admin_dashboard.dart';

class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final searchController = TextEditingController();
  final searchFocusNode = FocusNode();
  Timer? _searchDebounce;
  final cart = <int, int>{};
  final customPrices = <int, int>{};
  final itemDiscountPercent = <int, int>{};
  List<Product> currentProducts = const [];
  String pendingNote = '';
  int selectedCategory = 0;
  bool favoritesOnly = false;
  String search = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(databaseProvider).seedInitialData();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    searchController.dispose();
    searchFocusNode.dispose();
    super.dispose();
  }

  static final _rupiahFormatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  String formatRupiah(int value) => _rupiahFormatter.format(value);

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 140), () {
      if (mounted) setState(() => search = value);
    });
  }

  int cartCount(List<Product> products) =>
      cart.entries.fold(0, (sum, entry) => sum + entry.value);

  int cartTotal(List<Product> products) {
    final productsById = {for (final product in products) product.id: product};
    return cart.entries.fold(0, (sum, entry) {
      final product = productsById[entry.key]!;
      final gross =
          (customPrices[entry.key] ?? product.salePrice) * entry.value;
      final discount = ((gross * (itemDiscountPercent[entry.key] ?? 0)) / 100)
          .round();
      return sum + gross - discount;
    });
  }

  Future<void> _setItemDiscount(Product product) async {
    final authorized = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AdminLoginDialog(),
    );
    if (!mounted || authorized != true) return;
    final controller = TextEditingController(
      text: '${itemDiscountPercent[product.id] ?? 0}',
    );
    final percent = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Diskon produk • ${product.name}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Persentase diskon',
            suffixText: '%',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value < 0 || value > 100) return;
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Terapkan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (percent == null || !mounted) return;
    setState(() => itemDiscountPercent[product.id] = percent);
  }

  void addToCart(Product product) {
    final quantity = cart[product.id] ?? 0;
    if (quantity >= product.stock) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stok produk tidak mencukupi')),
      );
      return;
    }
    setState(
      () => cart.update(product.id, (value) => value + 1, ifAbsent: () => 1),
    );
  }

  Future<void> _setCustomPrice(Product product) async {
    final authorized = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AdminLoginDialog(),
    );
    if (!mounted || authorized != true) return;
    final priceController = TextEditingController(
      text: '${customPrices[product.id] ?? product.salePrice}',
    );
    final price = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Harga khusus • ${product.name}'),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: priceController,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Harga per unit',
              prefixText: 'Rp ',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              final value = int.tryParse(priceController.text.trim());
              if (value == null || value <= 0) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text('Harga harus lebih besar dari nol'),
                  ),
                );
                return;
              }
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Terapkan harga'),
          ),
        ],
      ),
    );
    priceController.dispose();
    if (price == null || !mounted) return;
    setState(() => customPrices[product.id] = price);
  }

  Future<void> _scanProductCode(String value) async {
    _searchDebounce?.cancel();
    final code = value.trim();
    if (code.isEmpty) return;
    final database = ref.read(databaseProvider);
    final product =
        await (database.select(database.products)..where(
              (tbl) =>
                  tbl.isActive.equals(true) &
                  (tbl.sku.equals(code) | tbl.barcode.equals(code)),
            ))
            .getSingleOrNull();
    if (!mounted) return;
    if (product == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Produk dengan kode "$code" tidak ditemukan')),
      );
      return;
    }
    searchController.clear();
    setState(() {
      search = '';
      selectedCategory = 0;
      favoritesOnly = false;
    });
    addToCart(product);
    searchFocusNode.requestFocus();
  }

  Future<void> holdCurrentSale() async {
    if (cart.isEmpty) return;
    final nameController = TextEditingController(
      text: 'Transaksi ${DateFormat('HH:mm').format(DateTime.now())}',
    );
    final noteController = TextEditingController();
    final details = await showDialog<({String name, String note})>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tunda transaksi'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Nama transaksi'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Kembali'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, (
              name: nameController.text.trim(),
              note: noteController.text.trim(),
            )),
            child: const Text('Simpan transaksi'),
          ),
        ],
      ),
    );
    nameController.dispose();
    noteController.dispose();
    if (details == null || !mounted) return;
    try {
      await ref
          .read(databaseProvider)
          .holdSale(
            name: details.name,
            note: details.note,
            quantities: Map<int, int>.from(cart),
          );
      if (!mounted) return;
      setState(() {
        cart.clear();
        customPrices.clear();
        itemDiscountPercent.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaksi berhasil ditunda')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Transaksi tidak dapat ditunda: $error')),
      );
    }
  }

  Future<void> resumeHeldSale() async {
    final database = ref.read(databaseProvider);
    final heldSales = await database.getHeldSales();
    if (!mounted) return;
    if (heldSales.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada transaksi tertunda')),
      );
      return;
    }
    final selected = await showDialog<HeldTransaction>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Lanjutkan transaksi'),
        content: SizedBox(
          width: 460,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: heldSales.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final sale = heldSales[index];
              final savedItems = Map<String, dynamic>.from(
                jsonDecode(sale.itemsJson) as Map,
              );
              final count = savedItems.values.fold<int>(
                0,
                (sum, value) => sum + (value as int),
              );
              return ListTile(
                leading: Icon(
                  Icons.pause_circle_outline,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(sale.name),
                subtitle: Text('$count barang · ${sale.note}'),
                trailing: Text(
                  DateFormat('d MMM, HH:mm', 'id_ID').format(sale.createdAt),
                ),
                onTap: () => Navigator.pop(dialogContext, sale),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    final decoded = Map<String, dynamic>.from(
      jsonDecode(selected.itemsJson) as Map,
    );
    final savedQuantities = decoded.map(
      (key, value) => MapEntry(int.parse(key), value as int),
    );
    final products = await (database.select(
      database.products,
    )..where((tbl) => tbl.id.isIn(savedQuantities.keys.toList()))).get();
    if (!mounted) return;
    final available = {for (final product in products) product.id: product};
    final unavailable = savedQuantities.entries.any((entry) {
      final product = available[entry.key];
      return product == null ||
          !product.isActive ||
          product.stock < entry.value;
    });
    if (unavailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Stok transaksi tertunda sudah berubah. Periksa stok lalu coba lagi.',
          ),
        ),
      );
      return;
    }
    setState(() {
      cart
        ..clear()
        ..addAll(savedQuantities);
      customPrices.clear();
      itemDiscountPercent.clear();
      search = '';
      selectedCategory = 0;
      favoritesOnly = false;
      pendingNote = selected.note;
    });
    await database.deleteHeldSale(selected.id);
  }

  Future<void> openAdminLogin() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AdminLoginDialog(),
    );
    if (!mounted || result != true) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AdminDashboard()));
  }

  Future<void> checkout(List<Product> products) async {
    if (cart.isEmpty) return;
    final database = ref.read(databaseProvider);
    final setting = await (database.select(
      database.storeSettings,
    )..where((tbl) => tbl.id.equals(1))).getSingleOrNull();
    final taxPercent = setting?.taxPercent ?? 0;
    final subtotal = cartTotal(products);
    var discount = 0;
    var tax = PosCalculator.calculateTax(subtotal - discount, taxPercent);
    var total = PosCalculator.calculateTotal(subtotal - discount, tax);
    String paymentMethod = 'Tunai';
    String saleNote = pendingNote;
    if (!mounted) return;
    final paidController = TextEditingController(text: total.toString());
    final result =
        await showDialog<
          ({int paid, int discount, String paymentMethod, String note})
        >(
          context: context,
          builder: (dialogContext) {
            int? paid;
            int? discountValue;
            return StatefulBuilder(
              builder: (_, setDialogState) => AlertDialog(
                title: const Text('Pembayaran'),
                content: SizedBox(
                  width: 380,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatRupiah(total),
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      if (tax > 0)
                        Text('Pajak $taxPercent%: ${formatRupiah(tax)}'),
                      const SizedBox(height: 8),
                      TextField(
                        autofocus: false,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Diskon',
                          prefixText: 'Rp ',
                        ),
                        onChanged: (value) {
                          setDialogState(() {
                            discountValue =
                                int.tryParse(value.replaceAll('.', '')) ?? 0;
                            discountValue = discountValue!
                                .clamp(0, subtotal)
                                .toInt();
                            tax = PosCalculator.calculateTax(
                              subtotal - discountValue!,
                              taxPercent,
                            );
                            total = PosCalculator.calculateTotal(
                              subtotal - discountValue!,
                              tax,
                            );
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: paymentMethod,
                        decoration: const InputDecoration(
                          labelText: 'Metode pembayaran',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Tunai',
                            child: Text('Tunai'),
                          ),
                          DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
                          DropdownMenuItem(
                            value: 'Debit',
                            child: Text('Debit'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => paymentMethod = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Catatan transaksi (opsional)',
                          alignLabelWithHint: true,
                          prefixIcon: Icon(Icons.notes_outlined),
                        ),
                        onChanged: (value) =>
                            setDialogState(() => saleNote = value),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: paidController,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Nominal pembayaran',
                          prefixText: 'Rp ',
                        ),
                        onChanged: (value) {
                          setDialogState(
                            () =>
                                paid = int.tryParse(value.replaceAll('.', '')),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Kembalian: ${formatRupiah(((paid ?? int.tryParse(paidController.text) ?? 0) - total).clamp(0, 999999999))}',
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
                    onPressed: () {
                      final enteredPaid =
                          paid ??
                          int.tryParse(paidController.text.replaceAll('.', ''));
                      if (enteredPaid == null || enteredPaid < total) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Nominal pembayaran kurang dari total',
                            ),
                          ),
                        );
                        return;
                      }
                      Navigator.pop(dialogContext, (
                        paid: enteredPaid,
                        discount: discountValue ?? 0,
                        paymentMethod: paymentMethod,
                        note: saleNote.trim(),
                      ));
                    },
                    child: const Text('Selesaikan transaksi'),
                  ),
                ],
              ),
            );
          },
        );

    paidController.dispose();
    if (result == null) return;

    final now = DateTime.now();
    final number =
        'POS-${now.year}${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}-${now.microsecondsSinceEpoch}';

    late final SaleReceipt receipt;
    try {
      receipt = await database.createSale(
        transactionNumber: number,
        quantities: Map<int, int>.from(cart),
        discount: result.discount,
        paidAmount: result.paid,
        paymentMethod: result.paymentMethod,
        note: result.note,
        priceOverrides: Map<int, int>.from(customPrices),
        itemDiscountPercent: Map<int, int>.from(itemDiscountPercent),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
      return;
    }

    if (!mounted) return;
    await _showReceipt(receipt, number);
    if (!mounted) return;
    setState(() {
      cart.clear();
      customPrices.clear();
      itemDiscountPercent.clear();
    });
    pendingNote = '';
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Transaksi berhasil disimpan')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final database = ref.watch(databaseProvider);
    final viewport = MediaQuery.sizeOf(context);
    final isWide = viewport.width >= 760;

    return Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final focusedWidget =
            FocusManager.instance.primaryFocus?.context?.widget;
        if (focusedWidget is EditableText) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.f2) {
          searchFocusNode.requestFocus();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.f4 && cart.isNotEmpty) {
          unawaited(checkout(currentProducts));
          return KeyEventResult.handled;
        }
        if (HardwareKeyboard.instance.isControlPressed &&
            event.logicalKey == LogicalKeyboardKey.keyH &&
            cart.isNotEmpty) {
          unawaited(holdCurrentSale());
          return KeyEventResult.handled;
        }
        if (HardwareKeyboard.instance.isControlPressed &&
            event.logicalKey == LogicalKeyboardKey.keyR) {
          unawaited(resumeHeldSale());
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(isWide: isWide),
              Expanded(
                child: StreamBuilder<List<Product>>(
                  stream: (database.select(
                    database.products,
                  )..where((tbl) => tbl.isActive.equals(true))).watch(),
                  builder: (context, snapshot) {
                    final products = snapshot.data ?? const <Product>[];
                    currentProducts = products;
                    final productsById = {
                      for (final product in products) product.id: product,
                    };
                    final normalizedSearch = search.trim().toLowerCase();
                    final filtered = products.where((product) {
                      final matchesSearch =
                          product.name.toLowerCase().contains(
                            normalizedSearch,
                          ) ||
                          product.sku.toLowerCase().contains(
                            normalizedSearch,
                          ) ||
                          (product.barcode?.toLowerCase().contains(
                                normalizedSearch,
                              ) ??
                              false);
                      final matchesCategory =
                          selectedCategory == 0 ||
                          product.categoryId == selectedCategory;
                      final matchesFavorite =
                          !favoritesOnly || product.isFavorite;
                      return matchesSearch &&
                          matchesCategory &&
                          matchesFavorite;
                    }).toList();

                    final catalog = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Katalog produk',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${filtered.length} produk tersedia',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              if (cart.isNotEmpty)
                                _CountBadge(count: cartCount(products)),
                            ],
                          ),
                        ),
                        StreamBuilder<List<Category>>(
                          stream: database.select(database.categories).watch(),
                          builder: (context, categorySnapshot) =>
                              _buildCategoryFilters(
                                categorySnapshot.data ?? const <Category>[],
                              ),
                        ),
                        Expanded(
                          child: snapshot.hasError
                              ? SingleChildScrollView(
                                  child: _CatalogMessage(
                                    icon: Icons.error_outline,
                                    title: 'Produk gagal dimuat',
                                    detail:
                                        'Database tidak dapat membaca katalog. ${snapshot.error}',
                                    action: OutlinedButton.icon(
                                      onPressed: () => setState(() {}),
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Coba muat ulang'),
                                    ),
                                  ),
                                )
                              : snapshot.connectionState ==
                                        ConnectionState.waiting &&
                                    !snapshot.hasData
                              ? const Center(child: CircularProgressIndicator())
                              : filtered.isEmpty
                              ? SingleChildScrollView(
                                  child: _CatalogMessage(
                                    icon: Icons.search_off,
                                    title: 'Produk tidak ditemukan',
                                    detail: search.isEmpty
                                        ? 'Tambahkan produk melalui menu admin.'
                                        : 'Coba kata kunci atau kategori lain.',
                                    action: search.isEmpty
                                        ? null
                                        : TextButton.icon(
                                            onPressed: () {
                                              _searchDebounce?.cancel();
                                              searchController.clear();
                                              setState(() {
                                                search = '';
                                                selectedCategory = 0;
                                                favoritesOnly = false;
                                              });
                                            },
                                            icon: const Icon(Icons.refresh),
                                            label: const Text(
                                              'Atur ulang filter',
                                            ),
                                          ),
                                  ),
                                )
                              : LayoutBuilder(
                                  builder: (context, constraints) {
                                    final columns = constraints.maxWidth >= 820
                                        ? 4
                                        : constraints.maxWidth >= 560
                                        ? 3
                                        : 2;
                                    return GridView.builder(
                                      padding: const EdgeInsets.fromLTRB(
                                        24,
                                        10,
                                        24,
                                        24,
                                      ),
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: columns,
                                            crossAxisSpacing: 12,
                                            mainAxisSpacing: 12,
                                            childAspectRatio:
                                                columns == 2 &&
                                                    constraints.maxWidth < 380
                                                ? 0.72
                                                : columns >= 4
                                                ? 1.12
                                                : columns == 3
                                                ? 1.02
                                                : 0.92,
                                          ),
                                      itemCount: filtered.length,
                                      itemBuilder: (_, index) => _ProductCard(
                                        product: filtered[index],
                                        formatRupiah: formatRupiah,
                                        onAdd: () => addToCart(filtered[index]),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    );

                    final cartPanel = _CartPanel(
                      productsById: productsById,
                      cart: cart,
                      customPrices: customPrices,
                      itemDiscountPercent: itemDiscountPercent,
                      formatRupiah: formatRupiah,
                      compact: !isWide,
                      onHold: holdCurrentSale,
                      onResume: resumeHeldSale,
                      onQuantityChanged: (id, delta) {
                        setState(() {
                          final next = (cart[id] ?? 0) + delta;
                          if (next <= 0) {
                            cart.remove(id);
                            customPrices.remove(id);
                            itemDiscountPercent.remove(id);
                          } else {
                            final product = productsById[id]!;
                            cart[id] = next > product.stock
                                ? product.stock
                                : next;
                          }
                        });
                      },
                      onRemove: (id) => setState(() {
                        cart.remove(id);
                        customPrices.remove(id);
                        itemDiscountPercent.remove(id);
                      }),
                      onClear: () => setState(() {
                        cart.clear();
                        customPrices.clear();
                        itemDiscountPercent.clear();
                      }),
                      onCustomPrice: (id) => _setCustomPrice(productsById[id]!),
                      onItemDiscount: (id) =>
                          _setItemDiscount(productsById[id]!),
                      onCheckout: () => checkout(products),
                    );

                    if (isWide) {
                      return Row(
                        children: [
                          Expanded(child: catalog),
                          SizedBox(width: 360, child: cartPanel),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Expanded(child: catalog),
                        SizedBox(
                          height: (viewport.height * 0.42).clamp(230.0, 300.0),
                          child: cartPanel,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showReceipt(
    SaleReceipt receipt,
    String transactionNumber,
  ) async {
    final settings = await ref
        .read(databaseProvider)
        .select(ref.read(databaseProvider).storeSettings)
        .getSingleOrNull();
    final storeName = settings?.storeName ?? 'Toko Saya';
    final receiptTime = DateFormat(
      'dd MMM yyyy · HH:mm',
      'id_ID',
    ).format(DateTime.now());
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;

        Widget amountLine(
          String label,
          String value, {
          bool emphasized = false,
          Color? valueColor,
        }) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontWeight: emphasized ? FontWeight.w700 : null,
                    ),
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    color: valueColor ?? colors.onSurface,
                    fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }

        return Dialog(
          clipBehavior: Clip.antiAlias,
          insetPadding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 720),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(22, 20, 12, 18),
                  color: colors.surfaceContainerLow,
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          Icons.receipt_long_rounded,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              storeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(
                                dialogContext,
                              ).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'PEMBAYARAN BERHASIL',
                              style: Theme.of(dialogContext)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup struk',
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'NOMOR TRANSAKSI',
                                    style: Theme.of(dialogContext)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                          letterSpacing: 0.6,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  SelectableText(
                                    transactionNumber,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              receiptTime,
                              style: Theme.of(
                                dialogContext,
                              ).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'RINCIAN BELANJA',
                          style: Theme.of(dialogContext).textTheme.labelSmall
                              ?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                        ),
                        const SizedBox(height: 8),
                        ...receipt.items.map(
                          (item) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 34,
                                  height: 30,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: colors.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Text(
                                    '${item.quantity}×',
                                    style: TextStyle(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.product.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        formatRupiah(item.unitPrice),
                                        style: Theme.of(
                                          dialogContext,
                                        ).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  formatRupiah(item.lineTotal),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 24),
                        amountLine('Subtotal', formatRupiah(receipt.subtotal)),
                        if (receipt.discount > 0)
                          amountLine(
                            'Diskon',
                            '−${formatRupiah(receipt.discount)}',
                            valueColor: colors.primary,
                          ),
                        if (receipt.tax > 0)
                          amountLine('Pajak', formatRupiah(receipt.tax)),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'TOTAL',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ),
                              Text(
                                formatRupiah(receipt.total),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        amountLine('Metode pembayaran', receipt.paymentMethod),
                        amountLine('Dibayar', formatRupiah(receipt.paid)),
                        amountLine('Kembalian', formatRupiah(receipt.change)),
                        if (receipt.note.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Text(
                              'Catatan: ${receipt.note}',
                              style: Theme.of(
                                dialogContext,
                              ).textTheme.bodySmall,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        Center(
                          child: Text(
                            'Terima kasih telah berbelanja di $storeName',
                            textAlign: TextAlign.center,
                            style: Theme.of(dialogContext).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final document = pw.Document();

                        pw.Widget pdfAmountLine(
                          String label,
                          String value, {
                          bool bold = false,
                        }) {
                          return pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(vertical: 3),
                            child: pw.Row(
                              children: [
                                pw.Expanded(
                                  child: pw.Text(
                                    label,
                                    style: pw.TextStyle(
                                      color: PdfColors.blueGrey700,
                                      fontWeight: bold
                                          ? pw.FontWeight.bold
                                          : pw.FontWeight.normal,
                                    ),
                                  ),
                                ),
                                pw.Text(
                                  value,
                                  style: pw.TextStyle(
                                    fontWeight: bold
                                        ? pw.FontWeight.bold
                                        : pw.FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        document.addPage(
                          pw.Page(
                            pageFormat: PdfPageFormat.roll80,
                            build: (_) => pw.Padding(
                              padding: const pw.EdgeInsets.all(12),
                              child: pw.Column(
                                crossAxisAlignment:
                                    pw.CrossAxisAlignment.stretch,
                                children: [
                                  pw.Center(
                                    child: pw.Text(
                                      storeName.toUpperCase(),
                                      textAlign: pw.TextAlign.center,
                                      style: pw.TextStyle(
                                        color: PdfColors.blueGrey900,
                                        fontSize: 17,
                                        fontWeight: pw.FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  if (settings?.address.isNotEmpty ?? false)
                                    pw.Padding(
                                      padding: const pw.EdgeInsets.only(top: 3),
                                      child: pw.Text(
                                        settings!.address,
                                        textAlign: pw.TextAlign.center,
                                        style: const pw.TextStyle(
                                          color: PdfColors.blueGrey700,
                                          fontSize: 8,
                                        ),
                                      ),
                                    ),
                                  if (settings?.phone.isNotEmpty ?? false)
                                    pw.Padding(
                                      padding: const pw.EdgeInsets.only(top: 2),
                                      child: pw.Text(
                                        settings!.phone,
                                        textAlign: pw.TextAlign.center,
                                        style: const pw.TextStyle(
                                          color: PdfColors.blueGrey700,
                                          fontSize: 8,
                                        ),
                                      ),
                                    ),
                                  pw.SizedBox(height: 9),
                                  pw.Center(
                                    child: pw.Container(
                                      padding: const pw.EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: const pw.BoxDecoration(
                                        color: PdfColors.grey200,
                                      ),
                                      child: pw.Text(
                                        'BUKTI PEMBAYARAN',
                                        style: pw.TextStyle(
                                          color: PdfColors.blueGrey800,
                                          fontSize: 8,
                                          fontWeight: pw.FontWeight.bold,
                                          letterSpacing: 1,
                                        ),
                                      ),
                                    ),
                                  ),
                                  pw.SizedBox(height: 8),
                                  pw.Divider(color: PdfColors.grey400),
                                  pdfAmountLine('No.', transactionNumber),
                                  pdfAmountLine('Waktu', receiptTime),
                                  pw.Divider(color: PdfColors.grey400),
                                  pw.SizedBox(height: 3),
                                  ...receipt.items.map(
                                    (item) => pw.Padding(
                                      padding: const pw.EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: pw.Column(
                                        crossAxisAlignment:
                                            pw.CrossAxisAlignment.start,
                                        children: [
                                          pw.Row(
                                            crossAxisAlignment:
                                                pw.CrossAxisAlignment.start,
                                            children: [
                                              pw.Expanded(
                                                child: pw.Text(
                                                  item.product.name,
                                                  style: pw.TextStyle(
                                                    fontWeight:
                                                        pw.FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              pw.SizedBox(width: 6),
                                              pw.Text(
                                                formatRupiah(item.lineTotal),
                                              ),
                                            ],
                                          ),
                                          pw.Text(
                                            '${item.quantity} × ${formatRupiah(item.unitPrice)}',
                                            style: const pw.TextStyle(
                                              color: PdfColors.blueGrey700,
                                              fontSize: 8,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  pw.Divider(color: PdfColors.grey400),
                                  pdfAmountLine(
                                    'Subtotal',
                                    formatRupiah(receipt.subtotal),
                                  ),
                                  if (receipt.discount > 0)
                                    pdfAmountLine(
                                      'Diskon',
                                      '-${formatRupiah(receipt.discount)}',
                                    ),
                                  if (receipt.tax > 0)
                                    pdfAmountLine(
                                      'Pajak',
                                      formatRupiah(receipt.tax),
                                    ),
                                  pw.Container(
                                    margin: const pw.EdgeInsets.symmetric(
                                      vertical: 5,
                                    ),
                                    padding: const pw.EdgeInsets.all(8),
                                    color: PdfColors.grey200,
                                    child: pdfAmountLine(
                                      'TOTAL',
                                      formatRupiah(receipt.total),
                                      bold: true,
                                    ),
                                  ),
                                  pdfAmountLine(
                                    'Pembayaran',
                                    receipt.paymentMethod,
                                  ),
                                  pdfAmountLine(
                                    'Dibayar',
                                    formatRupiah(receipt.paid),
                                  ),
                                  pdfAmountLine(
                                    'Kembalian',
                                    formatRupiah(receipt.change),
                                  ),
                                  if (receipt.note.isNotEmpty) ...[
                                    pw.SizedBox(height: 6),
                                    pw.Text(
                                      'Catatan: ${receipt.note}',
                                      style: const pw.TextStyle(fontSize: 8),
                                    ),
                                  ],
                                  pw.SizedBox(height: 12),
                                  pw.Center(
                                    child: pw.Text(
                                      'Terima kasih telah berbelanja',
                                      style: pw.TextStyle(
                                        color: PdfColors.blueGrey700,
                                        fontSize: 9,
                                        fontWeight: pw.FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  pw.Center(
                                    child: pw.Text(
                                      storeName,
                                      style: const pw.TextStyle(
                                        color: PdfColors.blueGrey700,
                                        fontSize: 8,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                        await Printing.layoutPdf(
                          onLayout: (_) => document.save(),
                        );
                      },
                      icon: const Icon(Icons.print_rounded),
                      label: const Text('Cetak / Simpan PDF'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader({required bool isWide}) {
    final compactHeader = MediaQuery.sizeOf(context).width < 400;
    final colors = Theme.of(context).colorScheme;
    final brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(Icons.storefront_outlined, color: colors.onPrimary),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              StoreNameText(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Icon(Icons.circle, size: 8, color: colors.primary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Kasir aktif · ${DateFormat('EEE, d MMM • HH:mm', 'id_ID').format(DateTime.now())}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    final searchField = TextField(
      controller: searchController,
      focusNode: searchFocusNode,
      onChanged: _onSearchChanged,
      onSubmitted: _scanProductCode,
      decoration: InputDecoration(
        labelText: 'Cari produk',
        hintText: 'Nama atau kode produk',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: search.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                onPressed: () {
                  _searchDebounce?.cancel();
                  searchController.clear();
                  setState(() => search = '');
                },
                icon: const Icon(Icons.close),
              ),
      ),
    );

    final adminButton = compactHeader
        ? IconButton(
            tooltip: 'Login Admin',
            onPressed: openAdminLogin,
            icon: const Icon(Icons.lock_outline),
          )
        : OutlinedButton.icon(
            onPressed: openAdminLogin,
            icon: const Icon(Icons.lock_outline),
            label: const Text('Login Admin'),
          );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: isWide
          ? Row(
              children: [
                SizedBox(width: 270, child: brand),
                const SizedBox(width: 20),
                Expanded(child: searchField),
                const SizedBox(width: 14),
                adminButton,
              ],
            )
          : Column(
              children: [
                Row(
                  children: [
                    Expanded(child: brand),
                    const SizedBox(width: 12),
                    adminButton,
                  ],
                ),
                const SizedBox(height: 12),
                searchField,
              ],
            ),
    );
  }

  Widget _buildCategoryFilters(List<Category> categories) {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: [
          ChoiceChip(
            label: const Text('Semua'),
            selected: selectedCategory == 0,
            showCheckmark: false,
            onSelected: (_) => setState(() {
              selectedCategory = 0;
              favoritesOnly = false;
            }),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            avatar: Icon(
              favoritesOnly ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 18,
            ),
            label: const Text('Favorit'),
            selected: favoritesOnly,
            onSelected: (selected) => setState(() => favoritesOnly = selected),
          ),
          const SizedBox(width: 8),
          ...categories.map(
            (category) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(category.name),
                selected: selectedCategory == category.id,
                showCheckmark: false,
                onSelected: (_) =>
                    setState(() => selectedCategory = category.id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogMessage extends StatelessWidget {
  const _CatalogMessage({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 40,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (action != null) ...[const SizedBox(height: 12), action!],
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$count item${count == 1 ? '' : 's'}',
        style: TextStyle(
          color: colors.onPrimaryContainer,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.formatRupiah,
    required this.onAdd,
  });

  final Product product;
  final String Function(int) formatRupiah;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: product.stock > 0 ? onAdd : null,
        child: Semantics(
          button: true,
          enabled: product.stock > 0,
          label:
              'Tambah ${product.name} ke keranjang. ${formatRupiah(product.salePrice)}. Stok ${product.stock}.',
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: product.imagePath == null
                          ? Container(
                              width: 46,
                              height: 46,
                              color: colors.primaryContainer,
                              child: Icon(
                                Icons.inventory_2_outlined,
                                color: colors.onPrimaryContainer,
                                size: 21,
                              ),
                            )
                          : Image.file(
                              File(product.imagePath!),
                              width: 46,
                              height: 46,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 46,
                                height: 46,
                                color: colors.primaryContainer,
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: colors.onPrimaryContainer,
                                ),
                              ),
                            ),
                    ),
                    const Spacer(),
                    _StockBadge(product: product),
                  ],
                ),
                const Spacer(),
                Text(
                  product.sku,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${product.name}${product.variantLabel == null ? '' : ' · ${product.variantLabel}'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatRupiah(product.salePrice),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    Icon(
                      Icons.add_circle_outline,
                      size: 22,
                      color: colors.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StockBadge extends StatelessWidget {
  const _StockBadge({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isOut = product.stock == 0;
    final isLow = product.stock <= product.minimumStock;
    final color = isOut
        ? colors.onErrorContainer
        : isLow
        ? colors.onSecondaryContainer
        : colors.onPrimaryContainer;
    final background = isOut
        ? colors.errorContainer
        : isLow
        ? colors.secondaryContainer
        : colors.primaryContainer;
    final label = isOut
        ? 'Habis'
        : isLow
        ? 'Menipis · ${product.stock}'
        : 'Stok ${product.stock}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CartPanel extends StatelessWidget {
  const _CartPanel({
    required this.productsById,
    required this.cart,
    required this.customPrices,
    required this.itemDiscountPercent,
    required this.formatRupiah,
    required this.compact,
    required this.onQuantityChanged,
    required this.onRemove,
    required this.onClear,
    required this.onCheckout,
    required this.onHold,
    required this.onResume,
    required this.onCustomPrice,
    required this.onItemDiscount,
  });

  final Map<int, Product> productsById;
  final Map<int, int> cart;
  final Map<int, int> customPrices;
  final Map<int, int> itemDiscountPercent;
  final String Function(int) formatRupiah;
  final bool compact;
  final void Function(int, int) onQuantityChanged;
  final void Function(int) onRemove;
  final VoidCallback onClear;
  final VoidCallback onCheckout;
  final VoidCallback onHold;
  final VoidCallback onResume;
  final Future<void> Function(int) onCustomPrice;
  final Future<void> Function(int) onItemDiscount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final total = cart.entries.fold(0, (sum, entry) {
      final product = productsById[entry.key]!;
      final gross =
          (customPrices[entry.key] ?? product.salePrice) * entry.value;
      return sum +
          gross -
          (gross * (itemDiscountPercent[entry.key] ?? 0) / 100).round();
    });
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          left: BorderSide(color: colors.outlineVariant, width: 1.2),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: compact
                ? const EdgeInsets.fromLTRB(14, 10, 10, 10)
                : const EdgeInsets.fromLTRB(18, 18, 14, 14),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            child: Row(
              children: [
                Container(
                  width: compact ? 34 : 40,
                  height: compact ? 34 : 40,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.shopping_basket_outlined,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Keranjang',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '${cart.values.fold<int>(0, (sum, quantity) => sum + quantity)} barang',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Lanjutkan transaksi tertunda',
                  onPressed: onResume,
                  icon: const Icon(Icons.history_outlined),
                ),
                if (cart.isNotEmpty)
                  IconButton(
                    tooltip: 'Tunda transaksi',
                    onPressed: onHold,
                    icon: const Icon(Icons.pause_circle_outline),
                  ),
                if (cart.isNotEmpty)
                  IconButton(
                    tooltip: 'Kosongkan keranjang',
                    onPressed: onClear,
                    icon: const Icon(Icons.delete_sweep_outlined),
                  ),
              ],
            ),
          ),
          Expanded(
            child: cart.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: compact ? 32 : 64,
                          height: compact ? 32 : 64,
                          decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.shopping_basket_outlined,
                            size: compact ? 18 : 28,
                            color: colors.primary,
                          ),
                        ),
                        SizedBox(height: compact ? 4 : 6),
                        Text(
                          'Keranjang masih kosong',
                          style: TextStyle(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (!compact) ...[
                          SizedBox(height: 4),
                          Text(
                            'Pilih produk untuk memulai transaksi',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: cart.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, index) {
                      final entry = cart.entries.elementAt(index);
                      final product = productsById[entry.key]!;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    product.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatRupiah(
                                      ((customPrices[entry.key] ??
                                                  product.salePrice) *
                                              entry.value) -
                                          ((((customPrices[entry.key] ??
                                                              product
                                                                  .salePrice) *
                                                          entry.value) *
                                                      (itemDiscountPercent[entry
                                                              .key] ??
                                                          0)) /
                                                  100)
                                              .round(),
                                    ),
                                    style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Kurangi ${product.name}',
                              onPressed: () => onQuantityChanged(entry.key, -1),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            SizedBox(
                              width: 22,
                              child: Text(
                                '${entry.value}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Tambah ${product.name}',
                              onPressed: entry.value >= product.stock
                                  ? null
                                  : () => onQuantityChanged(entry.key, 1),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Opsi ${product.name}',
                              onSelected: (value) {
                                if (value == 'price') {
                                  onCustomPrice(entry.key);
                                } else if (value == 'discount') {
                                  onItemDiscount(entry.key);
                                } else {
                                  onRemove(entry.key);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'price',
                                  child: Text('Ubah harga khusus'),
                                ),
                                PopupMenuItem(
                                  value: 'discount',
                                  child: Text('Diskon produk'),
                                ),
                                PopupMenuItem(
                                  value: 'remove',
                                  child: Text('Hapus dari keranjang'),
                                ),
                              ],
                              icon: const Icon(Icons.more_vert),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: compact
                ? const EdgeInsets.fromLTRB(14, 10, 14, 12)
                : const EdgeInsets.fromLTRB(18, 14, 18, 18),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              border: Border(top: BorderSide(color: colors.outlineVariant)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Total pembayaran',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      formatRupiah(total),
                      style:
                          (compact
                                  ? Theme.of(context).textTheme.titleLarge
                                  : Theme.of(context).textTheme.headlineSmall)
                              ?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 8 : 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: cart.isEmpty ? null : onCheckout,
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('Bayar'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
