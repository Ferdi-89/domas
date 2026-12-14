import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/providers/period_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../budgets/application/budgets_providers.dart';
import '../../split_bills/application/split_bills_providers.dart';
import '../../subscriptions/application/subscriptions_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../../transactions/presentation/widgets/transaction_drawer.dart';

/// Halaman Beranda Overview dengan layout Bento Grid responsif bergaya Google Minimalis Modern.
class DashboardOverviewPage extends ConsumerStatefulWidget {
  const DashboardOverviewPage({super.key});

  @override
  ConsumerState<DashboardOverviewPage> createState() =>
      _DashboardOverviewPageState();
}

class _DashboardOverviewPageState extends ConsumerState<DashboardOverviewPage> {
  bool _hideBalance = false;

  static const List<Color> _chartPalette = [
    AppColors.googleBlue,
    AppColors.googleRed,
    AppColors.googleYellow,
    AppColors.googleGreen,
    Color(0xFF9334E6),
    Color(0xFF00ACC1),
  ];

  @override
  Widget build(BuildContext context) {
    final accountsState = ref.watch(accountsControllerProvider);
    final txState = ref.watch(transactionsControllerProvider);
    final budgetSummary = ref.watch(budgetsPeriodSummaryProvider);
    final splitState = ref.watch(splitBillsControllerProvider);
    final dueSubscriptions = ref.watch(dueSubscriptionsAlertsProvider);
    final period = ref.watch(ledgerPeriodProvider);

    final totalBalance = accountsState.summary.totalLiquidity;
    final activeAccounts = accountsState.accounts;
    final txSummary = txState.periodSummary;
    final categoriesById = txState.categoriesById;

    // Hitung pengeluaran per kategori untuk grafik fl_chart
    final expenseByCategory = <String, double>{};
    for (final tx in txState.transactions) {
      if (tx.type == TransactionType.expense) {
        final catName = categoriesById[tx.categoryId]?.name ?? 'Lainnya';
        expenseByCategory[catName] =
            (expenseByCategory[catName] ?? 0) + tx.amount;
      }
    }
    final sortedCategories = expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;
    final isTablet = width >= AppSpacing.tabletBreakpoint;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isDesktop ? 24 : 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header ringkas
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ringkasan Keuangan',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Periode ${DateFormatter.formatMonthYearUpper(period.year, period.month)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => showTransactionDrawer(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Catat'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.googleBlueDark,
                      foregroundColor: AppColors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppBorders.controlRadius,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Bento Row 1: Hero Total Saldo + Pemasukan + Pengeluaran
              if (isTablet)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 5,
                      child: _HeroBalanceTile(
                        totalBalance: totalBalance,
                        accountCount: activeAccounts.length,
                        hideBalance: _hideBalance,
                        onToggleHide: () =>
                            setState(() => _hideBalance = !_hideBalance),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 3,
                      child: _MetricTile(
                        title: 'Pemasukan Bulan Ini',
                        amount: txSummary.totalIncome,
                        hideBalance: _hideBalance,
                        icon: Icons.arrow_downward_rounded,
                        accentColor: AppColors.googleGreenDark,
                        tintColor: AppColors.googleGreenTint,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 3,
                      child: _MetricTile(
                        title: 'Pengeluaran Bulan Ini',
                        amount: txSummary.totalExpense,
                        hideBalance: _hideBalance,
                        icon: Icons.arrow_upward_rounded,
                        accentColor: AppColors.googleRedDark,
                        tintColor: AppColors.googleRedTint,
                      ),
                    ),
                  ],
                )
              else ...[
                _HeroBalanceTile(
                  totalBalance: totalBalance,
                  accountCount: activeAccounts.length,
                  hideBalance: _hideBalance,
                  onToggleHide: () =>
                      setState(() => _hideBalance = !_hideBalance),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _MetricTile(
                        title: 'Pemasukan',
                        amount: txSummary.totalIncome,
                        hideBalance: _hideBalance,
                        icon: Icons.arrow_downward_rounded,
                        accentColor: AppColors.googleGreenDark,
                        tintColor: AppColors.googleGreenTint,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MetricTile(
                        title: 'Pengeluaran',
                        amount: txSummary.totalExpense,
                        hideBalance: _hideBalance,
                        icon: Icons.arrow_upward_rounded,
                        accentColor: AppColors.googleRedDark,
                        tintColor: AppColors.googleRedTint,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),

              // Bento Row 2: Grafik Pengeluaran per Kategori + Daftar Akun Kas
              if (isDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: _ExpenseChartTile(
                        categories: sortedCategories,
                        totalExpense: txSummary.totalExpense,
                        palette: _chartPalette,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 5,
                      child: _AccountsListTile(
                        accounts: activeAccounts,
                        hideBalance: _hideBalance,
                        onSeeAll: () => context.go('/saldo'),
                      ),
                    ),
                  ],
                )
              else ...[
                _ExpenseChartTile(
                  categories: sortedCategories,
                  totalExpense: txSummary.totalExpense,
                  palette: _chartPalette,
                ),
                const SizedBox(height: 12),
                _AccountsListTile(
                  accounts: activeAccounts,
                  hideBalance: _hideBalance,
                  onSeeAll: () => context.go('/saldo'),
                ),
              ],
              const SizedBox(height: 16),

              // Bento Row 3: Sorotan (Anggaran, Split Bill, Langganan)
              _HighlightsTile(
                alertCount: budgetSummary.alertEvaluations.length,
                totalBudgets: budgetSummary.evaluations.length,
                pendingSplitBills: splitState.bills
                    .where((b) => !b.isSettled)
                    .length,
                dueSubscriptionsCount: dueSubscriptions.length,
                onTapBudgets: () => context.go('/anggaran'),
                onTapSplitBills: () => context.go('/split-bill'),
                onTapSubscriptions: () => context.go('/langganan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroBalanceTile extends StatelessWidget {
  const _HeroBalanceTile({
    required this.totalBalance,
    required this.accountCount,
    required this.hideBalance,
    required this.onToggleHide,
  });

  final double totalBalance;
  final int accountCount;
  final bool hideBalance;
  final VoidCallback onToggleHide;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.googleBlueTint,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(
          color: AppColors.googleBlue.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: AppColors.googleBlueDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Total Saldo Sekarang',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.googleBlueDark,
                  ),
                ),
              ),
              IconButton(
                onPressed: onToggleHide,
                tooltip: hideBalance ? 'Tampilkan saldo' : 'Sembunyikan saldo',
                icon: Icon(
                  hideBalance
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: AppColors.googleBlueDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            hideBalance ? 'Rp ••••••••' : CurrencyFormatter.formatIdr(totalBalance),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$accountCount akun kas aktif',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.title,
    required this.amount,
    required this.hideBalance,
    required this.icon,
    required this.accentColor,
    required this.tintColor,
  });

  final String title;
  final double amount;
  final bool hideBalance;
  final IconData icon;
  final Color accentColor;
  final Color tintColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tintColor,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: accentColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accentColor, size: 18),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hideBalance ? 'Rp ••••••' : CurrencyFormatter.formatIdr(amount),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpenseChartTile extends StatelessWidget {
  const _ExpenseChartTile({
    required this.categories,
    required this.totalExpense,
    required this.palette,
  });

  final List<MapEntry<String, double>> categories;
  final double totalExpense;
  final List<Color> palette;

  @override
  Widget build(BuildContext context) {
    final topCategories = categories.take(5).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pengeluaran per Kategori',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 16),
          if (topCategories.isEmpty || totalExpense <= 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  'Belum ada pengeluaran pada periode ini.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 140,
                  height: 140,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 34,
                      sections: [
                        for (var i = 0; i < topCategories.length; i++)
                          PieChartSectionData(
                            value: topCategories[i].value.toDouble(),
                            color: palette[i % palette.length],
                            radius: 26,
                            showTitle: false,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < topCategories.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: palette[i % palette.length],
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  topCategories[i].key,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.onSurface,
                                  ),
                                ),
                              ),
                              Text(
                                '${((topCategories[i].value / totalExpense) * 100).round()}%',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _AccountsListTile extends StatelessWidget {
  const _AccountsListTile({
    required this.accounts,
    required this.hideBalance,
    required this.onSeeAll,
  });

  final List<dynamic> accounts;
  final bool hideBalance;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final preview = accounts.take(4).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Daftar Akun Kas',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              TextButton(
                onPressed: onSeeAll,
                child: const Text('Kelola'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (preview.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Belum ada akun kas.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            for (final acc in preview)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.account_balance_outlined,
                        size: 18,
                        color: AppColors.googleBlueDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        acc.name as String,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.onSurface,
                        ),
                      ),
                    ),
                    Text(
                      hideBalance
                          ? 'Rp •••••'
                          : CurrencyFormatter.formatIdr(acc.balance),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurface,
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

class _HighlightsTile extends StatelessWidget {
  const _HighlightsTile({
    required this.alertCount,
    required this.totalBudgets,
    required this.pendingSplitBills,
    required this.dueSubscriptionsCount,
    required this.onTapBudgets,
    required this.onTapSplitBills,
    required this.onTapSubscriptions,
  });

  final int alertCount;
  final int totalBudgets;
  final int pendingSplitBills;
  final int dueSubscriptionsCount;
  final VoidCallback onTapBudgets;
  final VoidCallback onTapSplitBills;
  final VoidCallback onTapSubscriptions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sorotan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _HighlightChip(
                icon: Icons.pie_chart_outline_rounded,
                label: alertCount > 0
                    ? '$alertCount anggaran perlu perhatian'
                    : '$totalBudgets anggaran aman',
                color: alertCount > 0
                    ? AppColors.googleYellowDark
                    : AppColors.googleGreenDark,
                tint: alertCount > 0
                    ? AppColors.googleYellowTint
                    : AppColors.googleGreenTint,
                onTap: onTapBudgets,
              ),
              _HighlightChip(
                icon: Icons.call_split_rounded,
                label: '$pendingSplitBills split bill belum lunas',
                color: AppColors.googleBlueDark,
                tint: AppColors.googleBlueTint,
                onTap: onTapSplitBills,
              ),
              _HighlightChip(
                icon: Icons.event_repeat_rounded,
                label: '$dueSubscriptionsCount langganan jatuh tempo',
                color: dueSubscriptionsCount > 0
                    ? AppColors.googleRedDark
                    : AppColors.onSurfaceVariant,
                tint: dueSubscriptionsCount > 0
                    ? AppColors.googleRedTint
                    : AppColors.surfaceLow,
                onTap: onTapSubscriptions,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HighlightChip extends StatelessWidget {
  const _HighlightChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.tint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
