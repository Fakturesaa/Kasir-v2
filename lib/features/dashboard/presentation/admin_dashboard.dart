import 'package:drift/drift.dart' hide Column;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/sales_analytics.dart';
import '../../../shared/providers.dart';
import '../../../shared/widgets/store_name_text.dart';
import '../../admin/presentation/management_screens.dart';

class AdminDashboard extends ConsumerStatefulWidget {
  const AdminDashboard({super.key});

  @override
  ConsumerState<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends ConsumerState<AdminDashboard> {
  int selectedIndex = 0;
  String chartPeriod = '7 hari';

  DateTime _chartStart(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (chartPeriod == '7 hari') {
      return today.subtract(const Duration(days: 6));
    }
    if (chartPeriod == '8 minggu') {
      final currentWeek = today.subtract(Duration(days: today.weekday - 1));
      return currentWeek.subtract(const Duration(days: 49));
    }
    final firstMonthOffset = now.year * 12 + now.month - 1 - 11;
    return DateTime(firstMonthOffset ~/ 12, firstMonthOffset % 12 + 1);
  }

  Widget _managementPage(int index, {required bool showBackButton}) {
    return switch (index) {
      1 => ProductManagementScreen(showBackButton: showBackButton),
      2 => CategoryManagementScreen(showBackButton: showBackButton),
      3 => TransactionManagementScreen(showBackButton: showBackButton),
      4 => SalesReportScreen(showBackButton: showBackButton),
      5 => InventoryScreen(showBackButton: showBackButton),
      6 => SettingsScreen(showBackButton: showBackButton),
      7 => SupplierPurchaseScreen(showBackButton: showBackButton),
      8 => ExpenseManagementScreen(showBackButton: showBackButton),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final database = ref.watch(databaseProvider);
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrow = todayStart.add(const Duration(days: 1));
    final chartStart = _chartStart(now);
    final monthStart = DateTime(now.year, now.month);
    final isWide = MediaQuery.of(context).size.width >= 760;

    return Scaffold(
      appBar: isWide
          ? null
          : AppBar(
              title: const Text('Admin Dashboard'),
              actions: [
                IconButton(
                  tooltip: 'Logout',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.logout),
                ),
              ],
            ),
      drawer: isWide ? null : _buildDrawer(context, isPersistent: false),
      body: Row(
        children: [
          if (isWide)
            SizedBox(
              width: 248,
              child: _buildDrawer(context, isPersistent: true),
            ),
          Expanded(
            child: isWide && selectedIndex != 0
                ? _managementPage(selectedIndex, showBackButton: false)
                : SingleChildScrollView(
                    padding: EdgeInsets.all(isWide ? 32 : 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Ringkasan hari ini',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineSmall,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Pantau aktivitas dan kondisi toko Anda.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            if (isWide)
                              OutlinedButton.icon(
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.logout),
                                label: const Text('Logout'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        StreamBuilder<List<Transaction>>(
                          stream:
                              (database.select(database.transactions)..where(
                                    (row) =>
                                        row.createdAt.isBiggerOrEqualValue(
                                          chartStart,
                                        ) &
                                        row.createdAt.isSmallerThanValue(
                                          tomorrow,
                                        ),
                                  ))
                                  .watch(),
                          builder: (_, transactionSnapshot) {
                            final transactions = transactionSnapshot.data ?? [];
                            final today = transactions.where((transaction) {
                              return transaction.status != 'REFUND' &&
                                  !transaction.createdAt.isBefore(todayStart);
                            }).toList();
                            final todayRevenue = today.fold<int>(
                              0,
                              (sum, transaction) => sum + transaction.total,
                            );
                            final currency = NumberFormat.currency(
                              locale: 'id_ID',
                              symbol: 'Rp ',
                              decimalDigits: 0,
                            );
                            return StreamBuilder<List<Product>>(
                              stream: database
                                  .select(database.products)
                                  .watch(),
                              builder: (_, productSnapshot) {
                                final products = productSnapshot.data ?? [];
                                final lowStock = products
                                    .where(
                                      (product) =>
                                          product.isActive &&
                                          product.stock <= product.minimumStock,
                                    )
                                    .length;
                                final expiringSoon = products.where((product) {
                                  final expiry = product.expirationDate;
                                  return product.isActive &&
                                      expiry != null &&
                                      !expiry.isAfter(
                                        DateTime.now().add(
                                          const Duration(days: 30),
                                        ),
                                      );
                                }).length;
                                return StreamBuilder<List<TransactionItem>>(
                                  stream:
                                      (database.select(
                                            database.transactionItems,
                                          )..where(
                                            (item) => item.transactionId.isIn(
                                              today.map(
                                                (transaction) => transaction.id,
                                              ),
                                            ),
                                          ))
                                          .watch(),
                                  builder: (_, itemSnapshot) {
                                    final todayItems =
                                        itemSnapshot.data ??
                                        const <TransactionItem>[];
                                    final soldUnits = todayItems.fold<int>(
                                      0,
                                      (sum, item) => sum + item.quantity,
                                    );
                                    final profit = calculateSalesGrossProfit(
                                      today,
                                      todayItems,
                                    );
                                    final refunded = transactions
                                        .where(
                                          (transaction) =>
                                              transaction.status == 'REFUND' &&
                                              transaction.createdAt.year ==
                                                  now.year &&
                                              transaction.createdAt.month ==
                                                  now.month &&
                                              transaction.createdAt.day ==
                                                  now.day,
                                        )
                                        .fold<int>(
                                          0,
                                          (sum, transaction) =>
                                              sum + transaction.total,
                                        );
                                    return LayoutBuilder(
                                      builder: (_, constraints) {
                                        final width = constraints.maxWidth;
                                        final columns = width > 900
                                            ? 4
                                            : (width > 560 ? 2 : 1);
                                        return GridView.count(
                                          crossAxisCount: columns,
                                          crossAxisSpacing: 12,
                                          mainAxisSpacing: 12,
                                          shrinkWrap: true,
                                          physics:
                                              const NeverScrollableScrollPhysics(),
                                          childAspectRatio: width < 560
                                              ? 2.4
                                              : 1.8,
                                          children: [
                                            _StatCard(
                                              title: 'Pendapatan hari ini',
                                              value: currency.format(
                                                todayRevenue,
                                              ),
                                              icon: Icons.payments_outlined,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                            ),
                                            _StatCard(
                                              title: 'Transaksi hari ini',
                                              value: '${today.length}',
                                              icon: Icons.receipt_long_outlined,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.secondary,
                                            ),
                                            _StatCard(
                                              title: 'Total produk',
                                              value:
                                                  '${products.where((p) => p.isActive).length}',
                                              icon: Icons.inventory_2_outlined,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                            ),
                                            _StatCard(
                                              title: 'Stok rendah',
                                              value: '$lowStock',
                                              icon:
                                                  Icons.warning_amber_outlined,
                                              color: Colors.red.shade700,
                                            ),
                                            _StatCard(
                                              title: 'Kedaluwarsa ≤30 hari',
                                              value: '$expiringSoon',
                                              icon: Icons.event_busy_outlined,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.secondary,
                                            ),
                                            _StatCard(
                                              title: 'Produk terjual hari ini',
                                              value: '$soldUnits',
                                              icon: Icons.shopping_bag_outlined,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                            ),
                                            _StatCard(
                                              title: 'Laba kotor hari ini',
                                              value: currency.format(profit),
                                              icon: Icons.trending_up_outlined,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                            ),
                                            _StatCard(
                                              title: 'Nilai refund hari ini',
                                              value: currency.format(refunded),
                                              icon: Icons
                                                  .assignment_return_outlined,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.error,
                                            ),
                                          ],
                                        );
                                      },
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                        const SizedBox(height: 18),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: StreamBuilder<List<Transaction>>(
                              stream:
                                  (database.select(
                                        database.transactions,
                                      )..where(
                                        (row) =>
                                            row.createdAt.isBiggerOrEqualValue(
                                              chartStart,
                                            ) &
                                            row.createdAt.isSmallerThanValue(
                                              tomorrow,
                                            ),
                                      ))
                                      .watch(),
                              builder: (_, snapshot) {
                                final transactions = snapshot.data ?? [];
                                final now = DateTime.now();
                                final count = chartPeriod == '7 hari'
                                    ? 7
                                    : chartPeriod == '8 minggu'
                                    ? 8
                                    : 12;
                                final spots = <FlSpot>[];
                                for (var index = 0; index < count; index++) {
                                  late final DateTime start;
                                  late final DateTime end;
                                  if (chartPeriod == '7 hari') {
                                    final today = DateTime(
                                      now.year,
                                      now.month,
                                      now.day,
                                    );
                                    start = today.subtract(
                                      Duration(days: count - 1 - index),
                                    );
                                    end = start.add(const Duration(days: 1));
                                  } else if (chartPeriod == '8 minggu') {
                                    final today = DateTime(
                                      now.year,
                                      now.month,
                                      now.day,
                                    );
                                    final currentWeek = today.subtract(
                                      Duration(days: today.weekday - 1),
                                    );
                                    start = currentWeek.subtract(
                                      Duration(days: (count - 1 - index) * 7),
                                    );
                                    end = start.add(const Duration(days: 7));
                                  } else {
                                    final monthOffset =
                                        now.year * 12 +
                                        now.month -
                                        1 -
                                        (count - 1 - index);
                                    start = DateTime(
                                      monthOffset ~/ 12,
                                      monthOffset % 12 + 1,
                                    );
                                    end = DateTime(start.year, start.month + 1);
                                  }
                                  final revenue = transactions
                                      .where((transaction) {
                                        final item = transaction.createdAt;
                                        return transaction.status != 'REFUND' &&
                                            !item.isBefore(start) &&
                                            item.isBefore(end);
                                      })
                                      .fold<int>(
                                        0,
                                        (sum, transaction) =>
                                            sum + transaction.total,
                                      );
                                  spots.add(
                                    FlSpot(index.toDouble(), revenue / 1000),
                                  );
                                }
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Penjualan · $chartPeriod',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleLarge,
                                          ),
                                        ),
                                        DropdownButton<String>(
                                          value: chartPeriod,
                                          underline: const SizedBox.shrink(),
                                          items:
                                              const [
                                                    '7 hari',
                                                    '8 minggu',
                                                    '12 bulan',
                                                  ]
                                                  .map(
                                                    (period) =>
                                                        DropdownMenuItem(
                                                          value: period,
                                                          child: Text(period),
                                                        ),
                                                  )
                                                  .toList(),
                                          onChanged: (value) {
                                            if (value != null) {
                                              setState(
                                                () => chartPeriod = value,
                                              );
                                            }
                                          },
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 20),
                                    SizedBox(
                                      height: 220,
                                      child: LineChart(
                                        LineChartData(
                                          gridData: const FlGridData(
                                            show: true,
                                          ),
                                          titlesData: const FlTitlesData(
                                            leftTitles: AxisTitles(
                                              sideTitles: SideTitles(
                                                showTitles: false,
                                              ),
                                            ),
                                            topTitles: AxisTitles(
                                              sideTitles: SideTitles(
                                                showTitles: false,
                                              ),
                                            ),
                                            rightTitles: AxisTitles(
                                              sideTitles: SideTitles(
                                                showTitles: false,
                                              ),
                                            ),
                                            bottomTitles: AxisTitles(
                                              sideTitles: SideTitles(
                                                showTitles: false,
                                              ),
                                            ),
                                          ),
                                          borderData: FlBorderData(show: false),
                                          lineBarsData: [
                                            LineChartBarData(
                                              spots: spots,
                                              isCurved: true,
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                              barWidth: 3,
                                              belowBarData: BarAreaData(
                                                show: true,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary
                                                    .withValues(alpha: 0.10),
                                              ),
                                              dotData: const FlDotData(
                                                show: false,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                        StreamBuilder<List<Expense>>(
                          stream:
                              (database.select(database.expenses)..where(
                                    (row) =>
                                        row.createdAt.isBiggerOrEqualValue(
                                          monthStart,
                                        ) &
                                        row.createdAt.isSmallerThanValue(
                                          tomorrow,
                                        ),
                                  ))
                                  .watch(),
                          builder: (_, snapshot) {
                            final now = DateTime.now();
                            final expenses = snapshot.data ?? [];
                            final todayExpense = expenses
                                .where(
                                  (expense) =>
                                      expense.createdAt.year == now.year &&
                                      expense.createdAt.month == now.month &&
                                      expense.createdAt.day == now.day,
                                )
                                .fold<int>(
                                  0,
                                  (sum, expense) => sum + expense.amount,
                                );
                            final monthExpense = expenses
                                .where(
                                  (expense) =>
                                      expense.createdAt.year == now.year &&
                                      expense.createdAt.month == now.month,
                                )
                                .fold<int>(
                                  0,
                                  (sum, expense) => sum + expense.amount,
                                );
                            final money = NumberFormat.currency(
                              locale: 'id_ID',
                              symbol: 'Rp ',
                              decimalDigits: 0,
                            );
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Wrap(
                                  spacing: 28,
                                  runSpacing: 16,
                                  children: [
                                    SizedBox(
                                      width: 280,
                                      child: _StatCard(
                                        title: 'Pengeluaran hari ini',
                                        value: money.format(todayExpense),
                                        icon: Icons.money_off_csred_outlined,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.secondary,
                                      ),
                                    ),
                                    SizedBox(
                                      width: 280,
                                      child: _StatCard(
                                        title: 'Pengeluaran bulan ini',
                                        value: money.format(monthExpense),
                                        icon: Icons
                                            .account_balance_wallet_outlined,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer(BuildContext context, {required bool isPersistent}) {
    final items = [
      ('Ringkasan', Icons.space_dashboard_rounded),
      ('Produk', Icons.inventory_2_rounded),
      ('Kategori', Icons.category_rounded),
      ('Transaksi', Icons.receipt_long_rounded),
      ('Laporan', Icons.bar_chart_rounded),
      ('Stok', Icons.warehouse_rounded),
      ('Pengaturan', Icons.settings_rounded),
      ('Supplier & pembelian', Icons.local_shipping_rounded),
      ('Pengeluaran', Icons.account_balance_wallet_rounded),
    ];
    return Material(
      color: AppTheme.primaryDark,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.all(Radius.circular(13)),
                    ),
                    child: Icon(Icons.storefront_outlined, color: Colors.white),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StoreNameText(
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'PANEL ADMIN',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'MENU UTAMA',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.58),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            ...items.indexed.map((entry) {
              final index = entry.$1;
              final item = entry.$2;
              final selected = index == selectedIndex;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: selected
                    ? BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      )
                    : null,
                child: Material(
                  color: Colors.transparent,
                  child: ListTile(
                    leading: Icon(
                      item.$2,
                      color: selected ? Colors.white : Colors.white70,
                      size: 20,
                    ),
                    title: Text(
                      item.$1,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    onTap: () {
                      if (isPersistent) {
                        setState(() => selectedIndex = index);
                      } else if (index != 0) {
                        final destination = _managementPage(
                          index,
                          showBackButton: true,
                        );
                        Navigator.of(
                          context,
                        ).push(MaterialPageRoute(builder: (_) => destination));
                      } else {
                        Navigator.pop(context);
                      }
                    },
                  ),
                ),
              );
            }),
            if (isPersistent) ...[
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                child: ListTile(
                  leading: const Icon(Icons.logout, color: Colors.white70),
                  title: const Text(
                    'Keluar admin',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  onTap: () => Navigator.pop(context),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(value, style: Theme.of(context).textTheme.titleLarge),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
