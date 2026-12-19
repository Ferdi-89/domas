import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/period_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/ledger_visuals.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../accounts/domain/cash_account.dart';
import '../../budgets/application/budgets_providers.dart';
import '../../split_bills/application/split_bills_providers.dart';
import '../../subscriptions/application/subscriptions_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';

enum _ChartViewMode { line, bar, list }

class _CategoryStat {
  const _CategoryStat({
    required this.name,
    required this.amount,
    required this.percentage,
    required this.visual,
  });

  final String name;
  final double amount;
  final int percentage;
  final CategoryVisual visual;
}

/// Halaman Dashboard Overview DOMAS dengan Bento Grid 1-to-1 Google Stitch (`dashboard.html`).
class DashboardOverviewPage extends ConsumerStatefulWidget {
  const DashboardOverviewPage({super.key});

  @override
  ConsumerState<DashboardOverviewPage> createState() =>
      _DashboardOverviewPageState();
}

class _DashboardOverviewPageState extends ConsumerState<DashboardOverviewPage> {
  _ChartViewMode _chartMode = _ChartViewMode.line;

  @override
  Widget build(BuildContext context) {
    final accountsState = ref.watch(accountsControllerProvider);
    final txState = ref.watch(transactionsControllerProvider);
    final budgetSummary = ref.watch(budgetsPeriodSummaryProvider);
    final splitState = ref.watch(splitBillsControllerProvider);
    final subscriptionsState = ref.watch(subscriptionsControllerProvider);
    final dueSubscriptions = ref.watch(dueSubscriptionsAlertsProvider);
    final period = ref.watch(ledgerPeriodProvider);

    final activeAccounts = accountsState.accounts
        .where((a) => a.isActive)
        .toList(growable: false);
    final totalBalance = accountsState.summary.totalLiquidity;
    final txSummary = txState.periodSummary;
    final categoriesById = txState.categoriesById;
    final shortPeriodLabel =
        DateFormatter.formatMonthYearShort(period.year, period.month);

    final expenseByCategory = <String, double>{};
    for (final tx in txState.transactions) {
      if (tx.type == TransactionType.expense) {
        final catName = categoriesById[tx.categoryId]?.name ?? 'Lainnya';
        expenseByCategory[catName] =
            (expenseByCategory[catName] ?? 0) + tx.amount;
      }
    }
    final sortedEntries = expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final categoryStats = <_CategoryStat>[];
    for (var i = 0; i < sortedEntries.length; i++) {
      final entry = sortedEntries[i];
      final pct = txSummary.totalExpense > 0
          ? ((entry.value / txSummary.totalExpense) * 100).round()
          : 0;
      categoryStats.add(
        _CategoryStat(
          name: entry.key,
          amount: entry.value,
          percentage: pct,
          visual: LedgerVisuals.forCategoryName(
            entry.key,
            type: TransactionType.expense,
            fallbackIndex: i,
          ),
        ),
      );
    }

    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;
    final isTabletOrDesktop = width >= AppSpacing.tabletBreakpoint;

    // Pilih pengingat split bill & langganan terdekat dari data real
    final pendingBills = splitState.bills.where((b) => !b.isSettled).toList();
    final activeSubscriptions = subscriptionsState.subscriptions
        .where((s) => s.isActive)
        .toList()
      ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
    final nearestSubscription = dueSubscriptions.isNotEmpty
        ? dueSubscriptions.first.subscription
        : (activeSubscriptions.isNotEmpty ? activeSubscriptions.first : null);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isTabletOrDesktop ? 24 : 16,
        isTabletOrDesktop ? 24 : 16,
        isTabletOrDesktop ? 24 : 16,
        isDesktop ? 88 : 104,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1152),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Baris 1: Total Saldo Sekarang (6 col), Pemasukan (3 col), Pengeluaran (3 col)
              if (isTabletOrDesktop)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 6,
                        child: _HeroBalanceTile(
                          totalBalance: totalBalance,
                          accountCount: activeAccounts.length,
                          isMobileText: !isDesktop,
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 3,
                        child: _MetricTile(
                          title: 'Pemasukan Bulan Ini',
                          periodLabel: shortPeriodLabel,
                          amount: txSummary.totalIncome,
                          icon: Icons.arrow_downward_rounded,
                          tintColor: AppColors.tintGreen,
                          borderColor: AppColors.googleGreen,
                          onTintColor: AppColors.onTintGreen,
                          compact: !isDesktop,
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 3,
                        child: _MetricTile(
                          title: 'Pengeluaran Bulan Ini',
                          periodLabel: shortPeriodLabel,
                          amount: txSummary.totalExpense,
                          icon: Icons.arrow_upward_rounded,
                          tintColor: AppColors.tintRed,
                          borderColor: AppColors.googleRed,
                          onTintColor: AppColors.onTintRed,
                          compact: !isDesktop,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                _HeroBalanceTile(
                  totalBalance: totalBalance,
                  accountCount: activeAccounts.length,
                  isMobileText: true,
                  compactPadding: true,
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _MobileMetricCard(
                          label: 'Pemasukan',
                          periodLabel: shortPeriodLabel,
                          amount: txSummary.totalIncome,
                          icon: Icons.arrow_downward_rounded,
                          tintColor: AppColors.tintGreen,
                          borderColor: AppColors.googleGreen,
                          onTintColor: AppColors.onTintGreen,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _MobileMetricCard(
                          label: 'Pengeluaran',
                          periodLabel: shortPeriodLabel,
                          amount: txSummary.totalExpense,
                          icon: Icons.arrow_upward_rounded,
                          tintColor: AppColors.tintRed,
                          borderColor: AppColors.googleRed,
                          onTintColor: AppColors.onTintRed,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: isTabletOrDesktop ? 20 : 16),

              // Baris 2: Kartu Pengeluaran per Kategori (12 col)
              _ExpenseCategoryCard(
                periodLabel: shortPeriodLabel,
                stats: categoryStats,
                totalExpense: txSummary.totalExpense,
                mode: _chartMode,
                isCompactMobile: !isTabletOrDesktop,
                onModeChanged: (mode) => setState(() => _chartMode = mode),
                onSeeAll: () => context.go('/transaksi'),
              ),
              SizedBox(height: isTabletOrDesktop ? 20 : 16),

              // Baris 3: Akun Kas (6 col) + Sorotan (6 col)
              if (isTabletOrDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: _AccountsCard(
                        accounts: activeAccounts,
                        onManage: () => context.go('/saldo'),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 6,
                      child: _HighlightsCard(
                        totalLimit: budgetSummary.totalLimit,
                        totalSpent: budgetSummary.totalSpent,
                        budgetCount: budgetSummary.evaluations.length,
                        pendingBillsCount: pendingBills.length,
                        firstPendingBillTitle: pendingBills.isNotEmpty
                            ? pendingBills.first.bill.title
                            : null,
                        firstPendingBillAmount: pendingBills.isNotEmpty
                            ? pendingBills.first.unpaidReceivableAmount
                            : 0,
                        nearestSubName: nearestSubscription?.serviceName,
                        nearestSubAmount: nearestSubscription?.amount ?? 0,
                        nearestSubDueDate: nearestSubscription?.nextDueDate,
                        onTapBudgets: () => context.go('/anggaran'),
                        onTapSplitBill: () => context.go('/split-bill'),
                        onTapSubscriptions: () => context.go('/langganan'),
                      ),
                    ),
                  ],
                )
              else ...[
                _AccountsCard(
                  accounts: activeAccounts,
                  isCompactMobile: true,
                  onManage: () => context.go('/saldo'),
                ),
                const SizedBox(height: 16),
                _HighlightsCard(
                  totalLimit: budgetSummary.totalLimit,
                  totalSpent: budgetSummary.totalSpent,
                  budgetCount: budgetSummary.evaluations.length,
                  pendingBillsCount: pendingBills.length,
                  firstPendingBillTitle: pendingBills.isNotEmpty
                      ? pendingBills.first.bill.title
                      : null,
                  firstPendingBillAmount: pendingBills.isNotEmpty
                      ? pendingBills.first.unpaidReceivableAmount
                      : 0,
                  nearestSubName: nearestSubscription?.serviceName,
                  nearestSubAmount: nearestSubscription?.amount ?? 0,
                  nearestSubDueDate: nearestSubscription?.nextDueDate,
                  isCompactMobile: true,
                  onTapBudgets: () => context.go('/anggaran'),
                  onTapSplitBill: () => context.go('/split-bill'),
                  onTapSubscriptions: () => context.go('/langganan'),
                ),
              ],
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
    required this.isMobileText,
    this.compactPadding = false,
  });

  final double totalBalance;
  final int accountCount;
  final bool isMobileText;
  final bool compactPadding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compactPadding ? 16 : 24),
      decoration: BoxDecoration(
        color: AppColors.tintBlue,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.googleBlue),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: compactPadding ? 32 : 36,
                      height: compactPadding ? 32 : 36,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLowest,
                        borderRadius: AppBorders.controlRadius,
                      ),
                      child: Icon(
                        Icons.account_balance_wallet,
                        color: AppColors.onTintBlue,
                        size: compactPadding ? 18 : 20,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Total Saldo Sekarang',
                        overflow: TextOverflow.ellipsis,
                        style: compactPadding
                            ? AppTypography.labelMd(color: AppColors.onTintBlue)
                            : AppTypography.labelLg(
                                color: AppColors.onTintBlue,
                              ),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compactPadding ? 8 : 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLowest,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Text(
                    '$accountCount Akun Aktif',
                    style: compactPadding
                        ? AppTypography.labelSm(color: AppColors.onTintBlue)
                        : AppTypography.labelMd(color: AppColors.onTintBlue),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compactPadding ? 12 : 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  CurrencyFormatter.formatIdr(totalBalance),
                  style: isMobileText
                      ? AppTypography.displayLgMobile()
                      : AppTypography.displayLg(),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Diperbarui hari ini, ${DateFormatter.formatShort(DateTime.now())}',
                style: AppTypography.bodySm(color: AppColors.onTintBlue),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MobileMetricCard extends StatelessWidget {
  const _MobileMetricCard({
    required this.label,
    required this.periodLabel,
    required this.amount,
    required this.icon,
    required this.tintColor,
    required this.borderColor,
    required this.onTintColor,
  });

  final String label;
  final String periodLabel;
  final double amount;
  final IconData icon;
  final Color tintColor;
  final Color borderColor;
  final Color onTintColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tintColor,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.controlRadius,
                ),
                child: Icon(icon, color: onTintColor, size: 18),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: AppTypography.labelSm(color: onTintColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  CurrencyFormatter.formatIdr(amount),
                  style: AppTypography.titleLg(),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                periodLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySm(color: onTintColor),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.title,
    required this.periodLabel,
    required this.amount,
    required this.icon,
    required this.tintColor,
    required this.borderColor,
    required this.onTintColor,
    this.compact = false,
  });

  final String title;
  final String periodLabel;
  final double amount;
  final IconData icon;
  final Color tintColor;
  final Color borderColor;
  final Color onTintColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 18 : 24),
      decoration: BoxDecoration(
        color: tintColor,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.controlRadius,
                ),
                child: Icon(icon, color: onTintColor, size: 20),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    periodLabel,
                    maxLines: 1,
                    softWrap: false,
                    style: AppTypography.labelMd(color: onTintColor),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.labelLg(color: onTintColor),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  CurrencyFormatter.formatIdr(amount),
                  style: AppTypography.headlineMd(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExpenseCategoryCard extends StatelessWidget {
  const _ExpenseCategoryCard({
    required this.periodLabel,
    required this.stats,
    required this.totalExpense,
    required this.mode,
    required this.onModeChanged,
    required this.onSeeAll,
    this.isCompactMobile = false,
  });

  final String periodLabel;
  final List<_CategoryStat> stats;
  final double totalExpense;
  final _ChartViewMode mode;
  final ValueChanged<_ChartViewMode> onModeChanged;
  final VoidCallback onSeeAll;
  final bool isCompactMobile;

  @override
  Widget build(BuildContext context) {
    final visibleStats = stats.take(6).toList(growable: false);

    return Container(
      padding: EdgeInsets.all(isCompactMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pengeluaran per Kategori', style: AppTypography.titleMd()),
                    const SizedBox(height: 2),
                    Text(
                      isCompactMobile
                          ? '$periodLabel · ${stats.length} kategori aktif'
                          : 'Distribusi belanja $periodLabel · ${stats.length} kategori aktif',
                      style: AppTypography.bodySm(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: EdgeInsets.all(isCompactMobile ? 2 : 4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppBorders.controlRadius,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ChartSwitchButton(
                          icon: Icons.show_chart,
                          tooltip: 'Tampilan grafik garis',
                          active: mode == _ChartViewMode.line,
                          onTap: () => onModeChanged(_ChartViewMode.line),
                        ),
                        SizedBox(width: isCompactMobile ? 2 : 4),
                        _ChartSwitchButton(
                          icon: Icons.bar_chart,
                          tooltip: 'Tampilan grafik batang',
                          active: mode == _ChartViewMode.bar,
                          onTap: () => onModeChanged(_ChartViewMode.bar),
                        ),
                        SizedBox(width: isCompactMobile ? 2 : 4),
                        _ChartSwitchButton(
                          icon: Icons.format_list_bulleted,
                          tooltip: 'Tampilan daftar progres',
                          active: mode == _ChartViewMode.list,
                          onTap: () => onModeChanged(_ChartViewMode.list),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: isCompactMobile ? 16 : 20),
          if (visibleStats.isEmpty || totalExpense <= 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  'Belum ada pengeluaran pada periode $periodLabel.',
                  style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
                ),
              ),
            )
          else
            switch (mode) {
              _ChartViewMode.line => _LineChartPanel(
                  stats: visibleStats,
                  isCompactMobile: isCompactMobile,
                ),
              _ChartViewMode.bar => _BarChartPanel(stats: visibleStats),
              _ChartViewMode.list => _ProgressListPanel(stats: visibleStats),
            },
          if (isCompactMobile) ...[
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Total pengeluaran bulan ini',
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySm(),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: onSeeAll,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Text(
                      'Lihat semua',
                      style: AppTypography.labelMd(color: AppColors.primary),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ChartSwitchButton extends StatelessWidget {
  const _ChartSwitchButton({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? AppColors.surfaceLowest : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 28,
            height: 28,
            child: Icon(
              icon,
              size: 16,
              color: active ? AppColors.primary : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _LineChartPanel extends StatelessWidget {
  const _LineChartPanel({
    required this.stats,
    this.isCompactMobile = false,
  });

  final List<_CategoryStat> stats;
  final bool isCompactMobile;

  @override
  Widget build(BuildContext context) {
    final maxAmount =
        stats.map((s) => s.amount).fold<double>(0, math.max).clamp(1.0, 1e15);
    final maxY = maxAmount * 1.2;
    final stepY = maxY / 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: isCompactMobile ? 168 : 190,
          child: LineChart(
            LineChartData(
              minX: -0.35,
              maxX: (stats.length - 1) + 0.35,
              minY: 0,
              maxY: maxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: stepY,
                getDrawingHorizontalLine: (value) => FlLine(
                  color: AppColors.border,
                  strokeWidth: 1,
                  dashArray: value == 0 ? null : const [4, 4],
                ),
              ),
              borderData: FlBorderData(
                show: true,
                border: const Border(
                  bottom: BorderSide(color: AppColors.border, width: 1),
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: isCompactMobile ? 54 : 66,
                    interval: stepY,
                    getTitlesWidget: (value, meta) {
                      if (value > maxY * 0.99) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text(
                          value <= 0
                              ? 'Rp 0'
                              : CurrencyFormatter.formatCompactIdr(value),
                          textAlign: TextAlign.right,
                          style: AppTypography.monoMd(
                            color: AppColors.onSurfaceVariant,
                          ).copyWith(fontSize: isCompactMobile ? 9.5 : 11),
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final idx = value.round();
                      if ((value - idx).abs() > 0.01 ||
                          idx < 0 ||
                          idx >= stats.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isCompactMobile ? 54 : 88,
                          ),
                          child: Text(
                            stats[idx].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppTypography.bodySm(
                              color: AppColors.onSurfaceVariant,
                            ).copyWith(
                              fontSize: isCompactMobile ? 10 : 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => AppColors.onSurface,
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      final idx = spot.x.round().clamp(0, stats.length - 1);
                      final item = stats[idx];
                      return LineTooltipItem(
                        '${item.name}\n${CurrencyFormatter.formatIdr(item.amount)} (${item.percentage}%)',
                        AppTypography.labelSm(color: AppColors.onPrimary),
                      );
                    }).toList();
                  },
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < stats.length; i++)
                      FlSpot(i.toDouble(), stats[i].amount),
                  ],
                  isCurved: true,
                  preventCurveOverShooting: true,
                  gradient: const LinearGradient(
                    colors: [
                      AppColors.googleBlue,
                      AppColors.googleGreen,
                      AppColors.googleYellow,
                      AppColors.googleRed,
                    ],
                  ),
                  barWidth: isCompactMobile ? 3 : 3.5,
                  isStrokeCapRound: true,
                  isStrokeJoinRound: true,
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.primary.withValues(alpha: 0.18),
                        AppColors.googleBlue.withValues(alpha: 0.06),
                        AppColors.googleBlue.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) {
                      final color = stats[index % stats.length].visual.accent;
                      return FlDotCirclePainter(
                        radius: isCompactMobile ? 4.5 : 5.5,
                        color: color,
                        strokeWidth: 2,
                        strokeColor: AppColors.surfaceLowest,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: isCompactMobile ? 14 : 20),
        _CategoryLegendGrid(stats: stats, isCompactMobile: isCompactMobile),
      ],
    );
  }
}

class _BarChartPanel extends StatelessWidget {
  const _BarChartPanel({required this.stats});

  final List<_CategoryStat> stats;

  @override
  Widget build(BuildContext context) {
    final maxAmount =
        stats.map((s) => s.amount).fold<double>(0, math.max).clamp(1.0, 1e15);
    final maxY = maxAmount * 1.25;

    return LayoutBuilder(
      builder: (context, constraints) {
        final slotWidth = constraints.maxWidth / math.max(1, stats.length);
        final barWidth = math.min(48.0, (slotWidth * 0.58).clamp(18.0, 48.0));
        final labelSlotWidth = (slotWidth - 6).clamp(28.0, 140.0);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(
                    show: true,
                    border: const Border(
                      bottom: BorderSide(color: AppColors.border, width: 1),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => AppColors.onSurface,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final item = stats[groupIndex];
                        return BarTooltipItem(
                          '${item.name}\n${CurrencyFormatter.formatIdr(item.amount)} (${item.percentage}%)',
                          AppTypography.labelSm(color: AppColors.onPrimary),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= stats.length) {
                            return const SizedBox.shrink();
                          }
                          final s = stats[idx];
                          return SizedBox(
                            width: labelSlotWidth,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${CurrencyFormatter.formatCompactIdr(s.amount)} (${s.percentage}%)',
                                maxLines: 1,
                                softWrap: false,
                                style: AppTypography.labelSm(
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 68,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= stats.length) {
                            return const SizedBox.shrink();
                          }
                          final s = stats[idx];
                          return SizedBox(
                            width: labelSlotWidth,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: s.visual.tint,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(
                                      s.visual.icon,
                                      size: 16,
                                      color: s.visual.onTint,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    s.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: AppTypography.bodySm(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < stats.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: stats[i].amount,
                            color: stats[i].visual.accent,
                            width: barWidth,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProgressListPanel extends StatelessWidget {
  const _ProgressListPanel({required this.stats});

  final List<_CategoryStat> stats;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCols = constraints.maxWidth >= 560;
        final itemWidth =
            twoCols ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth;

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final stat in stats)
              SizedBox(
                width: itemWidth,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppBorders.controlRadius,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: stat.visual.tint,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              stat.visual.icon,
                              size: 16,
                              color: stat.visual.onTint,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              stat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodyMd(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: itemWidth * 0.46,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                '${CurrencyFormatter.formatIdr(stat.amount)} (${stat.percentage}%)',
                                style: AppTypography.labelMd(
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(9999),
                        child: LinearProgressIndicator(
                          value: (stat.percentage / 100).clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: AppColors.surfaceSubtle,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(stat.visual.accent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CategoryLegendGrid extends StatelessWidget {
  const _CategoryLegendGrid({
    required this.stats,
    this.isCompactMobile = false,
  });

  final List<_CategoryStat> stats;
  final bool isCompactMobile;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCols = constraints.maxWidth >= 560;
        final itemWidth =
            twoCols ? (constraints.maxWidth - 12) / 2 : constraints.maxWidth;

        return Wrap(
          spacing: 12,
          runSpacing: isCompactMobile ? 8 : 12,
          children: [
            for (final stat in stats)
              SizedBox(
                width: itemWidth,
                child: Container(
                  padding: EdgeInsets.all(isCompactMobile ? 10 : 12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppBorders.controlRadius,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: isCompactMobile ? 32 : 36,
                        height: isCompactMobile ? 32 : 36,
                        decoration: BoxDecoration(
                          color: stat.visual.tint,
                          borderRadius: AppBorders.controlRadius,
                        ),
                        child: Icon(
                          stat.visual.icon,
                          size: isCompactMobile ? 17 : 18,
                          color: stat.visual.onTint,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              stat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.titleSm(),
                            ),
                            Text(
                              '${stat.percentage}% dari total',
                              style: AppTypography.bodySm(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: itemWidth * 0.42),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            CurrencyFormatter.formatIdr(stat.amount),
                            style: AppTypography.titleSm(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AccountsCard extends StatelessWidget {
  const _AccountsCard({
    required this.accounts,
    required this.onManage,
    this.isCompactMobile = false,
  });

  final List<CashAccount> accounts;
  final VoidCallback onManage;
  final bool isCompactMobile;

  @override
  Widget build(BuildContext context) {
    final preview = accounts.take(4).toList(growable: false);

    return Container(
      padding: EdgeInsets.all(isCompactMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Akun Kas', style: AppTypography.titleMd()),
                    const SizedBox(height: 2),
                    Text(
                      'Saldo tiap dompet aktif',
                      style: AppTypography.bodySm(),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onManage,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Text(
                    'Kelola',
                    style: AppTypography.labelMd(color: AppColors.primary),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isCompactMobile ? 12 : 16),
          if (preview.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Belum ada akun kas aktif.',
                  style: AppTypography.bodySm(),
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < preview.length; i++) ...[
                  _AccountSummaryRow(
                    account: preview[i],
                    isCompactMobile: isCompactMobile,
                  ),
                  if (i != preview.length - 1)
                    SizedBox(height: isCompactMobile ? 8 : 12),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _AccountSummaryRow extends StatelessWidget {
  const _AccountSummaryRow({
    required this.account,
    this.isCompactMobile = false,
  });

  final CashAccount account;
  final bool isCompactMobile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(isCompactMobile ? 10 : 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppBorders.controlRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(
        builder: (context, rowConstraints) {
          final balanceWidget = Text(
            CurrencyFormatter.formatIdr(account.balance),
            style: AppTypography.titleSm(),
          );
          return Row(
            children: [
              LedgerVisuals.accountBadge(
                account,
                size: isCompactMobile ? 36 : 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleSm(),
                    ),
                    Text(
                      account.type.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (isCompactMobile)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: rowConstraints.maxWidth * 0.42,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: balanceWidget,
                  ),
                )
              else
                balanceWidget,
            ],
          );
        },
      ),
    );
  }
}

class _HighlightsCard extends StatelessWidget {
  const _HighlightsCard({
    required this.totalLimit,
    required this.totalSpent,
    required this.budgetCount,
    required this.pendingBillsCount,
    required this.firstPendingBillTitle,
    required this.firstPendingBillAmount,
    required this.nearestSubName,
    required this.nearestSubAmount,
    required this.nearestSubDueDate,
    required this.onTapBudgets,
    required this.onTapSplitBill,
    required this.onTapSubscriptions,
    this.isCompactMobile = false,
  });

  final double totalLimit;
  final double totalSpent;
  final int budgetCount;
  final int pendingBillsCount;
  final String? firstPendingBillTitle;
  final double firstPendingBillAmount;
  final String? nearestSubName;
  final double nearestSubAmount;
  final DateTime? nearestSubDueDate;
  final VoidCallback onTapBudgets;
  final VoidCallback onTapSplitBill;
  final VoidCallback onTapSubscriptions;
  final bool isCompactMobile;

  @override
  Widget build(BuildContext context) {
    final hasBudgets = budgetCount > 0 && totalLimit > 0;
    final ratio = hasBudgets ? (totalSpent / totalLimit) : 0.0;
    final pct = (ratio * 100).round();
    final remaining = totalLimit - totalSpent;

    final Color budgetTint;
    final Color budgetOnTint;
    if (!hasBudgets || ratio < 0.8) {
      budgetTint = AppColors.tintGreen;
      budgetOnTint = AppColors.onTintGreen;
    } else if (ratio < 1.0) {
      budgetTint = AppColors.tintYellow;
      budgetOnTint = AppColors.onTintYellow;
    } else {
      budgetTint = AppColors.tintRed;
      budgetOnTint = AppColors.onTintRed;
    }

    final budgetSubtitle = !hasBudgets
        ? 'Belum ada anggaran aktif bulan ini.'
        : (remaining >= 0
            ? 'Sisa ${CurrencyFormatter.formatIdr(remaining)} dari batas ${CurrencyFormatter.formatIdr(totalLimit)} bulan ini.'
            : 'Melampaui batas ${CurrencyFormatter.formatIdr(totalLimit)} sebesar ${CurrencyFormatter.formatIdr(remaining.abs())}.');

    return Container(
      padding: EdgeInsets.all(isCompactMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Sorotan', style: AppTypography.titleMd()),
              InkWell(
                onTap: onTapBudgets,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Text(
                    'Anggaran',
                    style: AppTypography.labelMd(color: AppColors.primary),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isCompactMobile ? 12 : 16),

          // 1. Status Anggaran
          Material(
            color: budgetTint,
            borderRadius: AppBorders.controlRadius,
            child: InkWell(
              onTap: onTapBudgets,
              borderRadius: AppBorders.controlRadius,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Status Anggaran',
                          style: AppTypography.labelMd(color: budgetOnTint),
                        ),
                        Text(
                          hasBudgets ? '$pct%' : '0%',
                          style: AppTypography.labelMd(color: budgetOnTint),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      budgetSubtitle,
                      style: AppTypography.bodySm(color: AppColors.onSurface),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 2. Pengingat Split Bill
          Material(
            color: AppColors.tintYellow,
            borderRadius: AppBorders.controlRadius,
            child: InkWell(
              onTap: onTapSplitBill,
              borderRadius: AppBorders.controlRadius,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.group_outlined,
                      size: 18,
                      color: AppColors.onTintYellow,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pendingBillsCount > 0
                                ? (firstPendingBillTitle ?? 'Split Bill Aktif')
                                : 'Split Bill',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.titleSm(),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            pendingBillsCount > 0
                                ? '${CurrencyFormatter.formatIdr(firstPendingBillAmount)} belum lunas · $pendingBillsCount acara'
                                : 'Semua split bill sudah lunas.',
                            style: AppTypography.bodySm(
                              color: AppColors.onTintYellow,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. Langganan terdekat
          Material(
            color: AppColors.surface,
            borderRadius: AppBorders.controlRadius,
            child: InkWell(
              onTap: onTapSubscriptions,
              borderRadius: AppBorders.controlRadius,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: AppBorders.controlRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.subscriptions_outlined,
                      size: 18,
                      color: AppColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nearestSubName ?? 'Langganan Berkala',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.titleSm(),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            nearestSubName != null && nearestSubDueDate != null
                                ? '${CurrencyFormatter.formatIdr(nearestSubAmount)} · Jatuh tempo ${DateFormatter.formatShort(nearestSubDueDate!)}'
                                : 'Tidak ada langganan aktif saat ini.',
                            style: AppTypography.bodySm(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
