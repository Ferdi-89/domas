import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/ledger_visuals.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../accounts/domain/cash_account.dart';
import '../../subscriptions/application/subscriptions_providers.dart';
import '../../subscriptions/domain/subscription.dart';
import '../../subscriptions/presentation/pay_subscription_dialog.dart';
import '../../subscriptions/presentation/subscription_form_dialog.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../application/report_providers.dart';
import '../data/csv_export_helper.dart';
import '../domain/financial_report_calculator.dart';

enum LanggananLaporanTab {
  combined('Semua'),
  reports('Laporan'),
  subscriptions('Langganan');

  const LanggananLaporanTab(this.label);
  final String label;
}

enum _TrendChartMode { monthlyLine, weeklyBar }

/// Halaman Laporan Keuangan & Langganan Berkala DOMAS mengikuti Google Stitch (`laporan.html`).
class LanggananLaporanPage extends ConsumerStatefulWidget {
  const LanggananLaporanPage({
    super.key,
    this.initialTab = LanggananLaporanTab.combined,
  });

  final LanggananLaporanTab initialTab;

  @override
  ConsumerState<LanggananLaporanPage> createState() =>
      _LanggananLaporanPageState();
}

class _LanggananLaporanPageState extends ConsumerState<LanggananLaporanPage> {
  late LanggananLaporanTab _activeTab;
  _TrendChartMode _trendMode = _TrendChartMode.monthlyLine;

  static const List<Color> _googleCategoryPalette = <Color>[
    AppColors.googleBlue,
    AppColors.googleGreen,
    AppColors.googleYellow,
    AppColors.googleRed,
    AppColors.primary,
  ];

  static const List<Color> _googleCategoryTintPalette = <Color>[
    AppColors.tintBlue,
    AppColors.tintGreen,
    AppColors.tintYellow,
    AppColors.tintRed,
    AppColors.tintBlue,
  ];

  static const List<Color> _googleCategoryOnTintPalette = <Color>[
    AppColors.onTintBlue,
    AppColors.onTintGreen,
    AppColors.onTintYellow,
    AppColors.onTintRed,
    AppColors.onTintBlue,
  ];

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
  }

  @override
  void didUpdateWidget(covariant LanggananLaporanPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _activeTab = widget.initialTab;
    }
  }

  Future<void> _pickCustomRange(ReportDateRange current) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(2035, 12, 31),
      initialDateRange: DateTimeRange(
        start: current.startDate,
        end: current.endDate,
      ),
    );
    if (picked != null && mounted) {
      ref
          .read(reportDateRangeProvider.notifier)
          .setCustomRange(picked.start, picked.end);
    }
  }

  Future<void> _exportCsv(FinancialReportData report) async {
    final categoriesById = ref.read(transactionsControllerProvider).categoriesById;
    final accounts = ref.read(accountsControllerProvider).accounts;
    final accountsById = {for (final a in accounts) a.id: a};

    final csv = FinancialReportCalculator.generateCsv(
      report: report,
      categoriesById: categoriesById,
      accountsById: accountsById,
    );

    final startTag =
        '${report.startDate.year}${report.startDate.month.toString().padLeft(2, '0')}${report.startDate.day.toString().padLeft(2, '0')}';
    final fileName = 'domas_laporan_$startTag.csv';
    final result = await exportCsvFile(fileName: fileName, csvContent: csv);

    if (!mounted) return;
    if (result.downloadedOnWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Berkas $fileName berhasil diunduh.')),
      );
      return;
    }

    Clipboard.setData(ClipboardData(text: csv)).ignore();
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.surfaceLowest,
        shape: RoundedRectangleBorder(
          borderRadius: AppBorders.cardRadius,
          side: const BorderSide(color: AppColors.border),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 540),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Ekspor CSV Laporan', style: AppTypography.headlineSm()),
                const SizedBox(height: 6),
                Text(
                  result.savedFilePath != null
                      ? 'CSV disimpan ke: ${result.savedFilePath} (dan disalin ke clipboard).'
                      : 'CSV disalin ke clipboard.',
                  style: AppTypography.bodySm(color: AppColors.onTintGreen),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppBorders.controlRadius,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        csv,
                        style: AppTypography.monoMd().copyWith(fontSize: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Tutup'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteSub(Subscription sub) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus Langganan?', style: AppTypography.headlineSm()),
        content: Text(
          'Layanan "${sub.serviceName}" akan dihapus dari pengingat berkala.',
          style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerRed,
              foregroundColor: AppColors.onPrimary,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(subscriptionsControllerProvider.notifier)
          .deleteSubscription(sub.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subsState = ref.watch(subscriptionsControllerProvider);
    final categoriesById = ref.watch(
      transactionsControllerProvider.select((s) => s.categoriesById),
    );
    final accountsState = ref.watch(accountsControllerProvider);
    final range = ref.watch(reportDateRangeProvider);
    final reportAsync = ref.watch(financialReportDataProvider);
    final trendAsync = ref.watch(sixMonthTrendProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;
    final isTabletOrDesktop = width >= AppSpacing.tabletBreakpoint;

    final showReports = _activeTab == LanggananLaporanTab.combined ||
        _activeTab == LanggananLaporanTab.reports;
    final showSubs = _activeTab == LanggananLaporanTab.combined ||
        _activeTab == LanggananLaporanTab.subscriptions;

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
              if (subsState.errorMessage != null) ...[
                _FeedbackBar(
                  message: subsState.errorMessage!,
                  isError: true,
                  onClose: () => ref
                      .read(subscriptionsControllerProvider.notifier)
                      .clearFeedback(),
                ),
                const SizedBox(height: 16),
              ] else if (subsState.infoMessage != null) ...[
                _FeedbackBar(
                  message: subsState.infoMessage!,
                  isError: false,
                  onClose: () => ref
                      .read(subscriptionsControllerProvider.notifier)
                      .clearFeedback(),
                ),
                const SizedBox(height: 16),
              ],

              // 1. Top Segmented Tabs + Period Controls
              _buildTopControls(range: range, report: reportAsync.value),
              const SizedBox(height: 20),

              if (showReports) ...[
                _buildReportsSection(
                  range: range,
                  reportAsync: reportAsync,
                  trendAsync: trendAsync,
                  accounts: accountsState.accounts
                      .where((a) => a.isActive)
                      .toList(growable: false),
                  width: width,
                ),
                if (showSubs) const SizedBox(height: 32),
              ],

              if (showSubs)
                _buildSubscriptionsSection(
                  subsState: subsState,
                  categoriesById: categoriesById,
                  width: width,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopControls({
    required ReportDateRange range,
    required FinancialReportData? report,
  }) {
    final rangeText =
        '${DateFormatter.formatShort(range.startDate)} – ${DateFormatter.formatShort(range.endDate)}';

    // 6-month horizontal strip around selected startDate
    final monthOptions = <DateTime>[
      for (var i = -4; i <= 1; i++)
        DateTime(range.startDate.year, range.startDate.month + i, 1),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // Section Tabs (Semua, Laporan, Langganan)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: LanggananLaporanTab.values.map((tab) {
                final selected = _activeTab == tab;
                return _PillChoiceButton(
                  label: tab.label,
                  selected: selected,
                  onTap: () => setState(() => _activeTab = tab),
                );
              }).toList(growable: false),
            ),

            // Date Range Picker + Export CSV
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Material(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.controlRadius,
                  child: InkWell(
                    onTap: () => _pickCustomRange(range),
                    borderRadius: AppBorders.controlRadius,
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        borderRadius: AppBorders.controlRadius,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.date_range_outlined,
                            size: 16,
                            color: AppColors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              rangeText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelMd(
                                color: AppColors.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: report != null ? () => _exportCsv(report) : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Ekspor CSV'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Horizontal Scrollable Month Strip
        Row(
          children: [
            _CircleArrowButton(
              icon: Icons.chevron_left,
              tooltip: 'Bulan sebelumnya',
              onTap: () =>
                  ref.read(reportDateRangeProvider.notifier).shiftMonth(-1),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: monthOptions.map((dt) {
                    final selected = dt.year == range.startDate.year &&
                        dt.month == range.startDate.month;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _PillChoiceButton(
                        label: DateFormatter.formatMonthYearShort(
                          dt.year,
                          dt.month,
                        ),
                        selected: selected,
                        compact: true,
                        onTap: () => ref
                            .read(reportDateRangeProvider.notifier)
                            .setMonth(dt.year, dt.month),
                      ),
                    );
                  }).toList(growable: false),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _CircleArrowButton(
              icon: Icons.chevron_right,
              tooltip: 'Bulan berikutnya',
              onTap: () =>
                  ref.read(reportDateRangeProvider.notifier).shiftMonth(1),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReportsSection({
    required ReportDateRange range,
    required AsyncValue<FinancialReportData> reportAsync,
    required AsyncValue<List<MonthlyTrendPoint>> trendAsync,
    required List<CashAccount> accounts,
    required double width,
  }) {
    final isDesktop = width >= AppSpacing.desktopBreakpoint;
    final isTabletOrDesktop = width >= AppSpacing.tabletBreakpoint;

    return reportAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.tintRed,
          borderRadius: AppBorders.cardRadius,
          border: Border.all(color: AppColors.googleRed),
        ),
        child: Text(
          'Gagal memuat laporan: $err',
          style: AppTypography.bodyMd(color: AppColors.onTintRed),
        ),
      ),
      data: (report) {
        final savingsPct = (report.savingsRatio * 100).round();
        final incomeCount = report.transactionsInRange
            .where((t) => t.type == TransactionType.income)
            .length;
        final expenseCount = report.transactionsInRange
            .where((t) => t.type == TransactionType.expense)
            .length;
        final netAmountText = CurrencyFormatter.formatIdr(
          report.netSurplus,
          showSign: true,
        );
        final netBadgeText =
            report.netSurplus >= 0 ? 'Hemat $savingsPct%' : 'Defisit';

        final summaryCards = [
          _ReportSummaryCard(
            title: 'Total Pemasukan',
            amount: CurrencyFormatter.formatIdr(report.totalIncome),
            badgeText: '$incomeCount transaksi',
            icon: Icons.arrow_downward_rounded,
            tintColor: AppColors.tintGreen,
            borderColor: AppColors.googleGreen,
            onTintColor: AppColors.onTintGreen,
          ),
          _ReportSummaryCard(
            title: 'Total Pengeluaran',
            amount: CurrencyFormatter.formatIdr(report.totalExpense),
            badgeText: '$expenseCount transaksi',
            icon: Icons.arrow_upward_rounded,
            tintColor: AppColors.tintRed,
            borderColor: AppColors.googleRed,
            onTintColor: AppColors.onTintRed,
          ),
          _ReportSummaryCard(
            title: 'Arus Kas Bersih',
            amount: netAmountText,
            badgeText: netBadgeText,
            icon: Icons.savings_outlined,
            tintColor: AppColors.tintBlue,
            borderColor: AppColors.googleBlue,
            onTintColor: AppColors.onTintBlue,
          ),
        ];

        final categoryCard = _buildCategoryBreakdownCard(report, width);
        final balanceCard = _buildAccountDistributionCard(accounts, width);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. 3 Kartu Ringkasan (Desktop: 3 col; Android/Mobile: 2 col + Net full-width)
            if (isTabletOrDesktop)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: summaryCards[0]),
                    const SizedBox(width: 16),
                    Expanded(child: summaryCards[1]),
                    const SizedBox(width: 16),
                    Expanded(child: summaryCards[2]),
                  ],
                ),
              )
            else ...[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _CompactMobileReportCard(
                        title: 'Total Pemasukan',
                        amount: CurrencyFormatter.formatIdr(report.totalIncome),
                        badgeText: '$incomeCount transaksi',
                        tintColor: AppColors.tintGreen,
                        borderColor: AppColors.googleGreen,
                        onTintColor: AppColors.onTintGreen,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _CompactMobileReportCard(
                        title: 'Total Pengeluaran',
                        amount: CurrencyFormatter.formatIdr(report.totalExpense),
                        badgeText: '$expenseCount transaksi',
                        tintColor: AppColors.tintRed,
                        borderColor: AppColors.googleRed,
                        onTintColor: AppColors.onTintRed,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.tintBlue,
                  borderRadius: AppBorders.cardRadius,
                  border: Border.all(color: AppColors.googleBlue),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Arus Kas Bersih',
                            style: AppTypography.labelSm(
                              color: AppColors.onTintBlue,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              netAmountText,
                              style: AppTypography.titleLg(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLowest,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        netBadgeText,
                        style: AppTypography.labelSm(
                          color: AppColors.onTintBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            SizedBox(height: isTabletOrDesktop ? 20 : 16),

            // 2. Grafik Tren Bulanan / Mingguan (fl_chart)
            _buildTrendChartCard(
              report: report,
              trendAsync: trendAsync,
              range: range,
              isCompactMobile: !isTabletOrDesktop,
            ),
            SizedBox(height: isTabletOrDesktop ? 20 : 16),

            // 3. Bottom Grid: Rincian Pengeluaran + Distribusi Saldo Akun
            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: categoryCard),
                  const SizedBox(width: 20),
                  Expanded(flex: 5, child: balanceCard),
                ],
              )
            else ...[
              categoryCard,
              SizedBox(height: isTabletOrDesktop ? 20 : 16),
              balanceCard,
            ],
          ],
        );
      },
    );
  }

  Widget _buildTrendChartCard({
    required FinancialReportData report,
    required AsyncValue<List<MonthlyTrendPoint>> trendAsync,
    required ReportDateRange range,
    bool isCompactMobile = false,
  }) {
    final isLineMode = _trendMode == _TrendChartMode.monthlyLine;
    final periodLabel = DateFormatter.formatMonthYearShort(
      range.startDate.year,
      range.startDate.month,
    );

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
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isLineMode
                        ? 'Tren Pemasukan & Pengeluaran'
                        : 'Arus Kas Mingguan ($periodLabel)',
                    style: AppTypography.titleMd(),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isLineMode
                        ? 'Perbandingan 6 bulan terakhir'
                        : 'Rata-rata keluar/minggu: ${CurrencyFormatter.formatIdr(report.averageWeeklyExpense)}',
                    style: AppTypography.bodySm(),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _PillChoiceButton(
                    label: 'Tren 6 Bulan',
                    selected: isLineMode,
                    compact: true,
                    onTap: () =>
                        setState(() => _trendMode = _TrendChartMode.monthlyLine),
                  ),
                  _PillChoiceButton(
                    label: 'Mingguan (M1–M4)',
                    selected: !isLineMode,
                    compact: true,
                    onTap: () =>
                        setState(() => _trendMode = _TrendChartMode.weeklyBar),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: const [
              _LegendDot(color: AppColors.googleGreen, label: 'Pemasukan'),
              _LegendDot(color: AppColors.googleRed, label: 'Pengeluaran'),
            ],
          ),
          const SizedBox(height: 18),
          if (isLineMode)
            trendAsync.when(
              loading: () => Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Center(
                  child: Text(
                    'Memuat tren bulanan...',
                    style: AppTypography.bodySm(),
                  ),
                ),
              ),
              error: (err, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Gagal memuat grafik tren bulanan: $err',
                    style: AppTypography.bodySm(color: AppColors.onTintRed),
                  ),
                ),
              ),
              data: _buildMonthlyLineChart,
            )
          else
            _buildWeeklyBarChart(report),
        ],
      ),
    );
  }

  Widget _buildMonthlyLineChart(List<MonthlyTrendPoint> points) {
    if (points.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Text(
            'Memuat tren bulanan...',
            style: AppTypography.bodySm(),
          ),
        ),
      );
    }

    final maxVal = points.fold<double>(
      0.0,
      (m, p) => math.max(m, math.max(p.income, p.expense)),
    );
    final maxY = maxVal > 0 ? maxVal * 1.2 : 100000.0;
    final stepY = maxY / 3;
    const shortMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    return SizedBox(
      height: 220,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (points.length - 1).toDouble(),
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
                reservedSize: 68,
                interval: stepY,
                getTitlesWidget: (value, _) {
                  if (value > maxY * 0.99) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      value <= 0
                          ? 'Rp 0'
                          : CurrencyFormatter.formatCompactIdr(value),
                      textAlign: TextAlign.right,
                      style: AppTypography.monoMd().copyWith(fontSize: 11),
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
                getTitlesWidget: (value, _) {
                  final idx = value.round();
                  if ((value - idx).abs() > 0.01 ||
                      idx < 0 ||
                      idx >= points.length) {
                    return const SizedBox.shrink();
                  }
                  final p = points[idx];
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      shortMonths[p.month - 1],
                      style: AppTypography.labelMd(
                        color: idx == points.length - 1
                            ? AppColors.onSurface
                            : AppColors.onSurfaceVariant,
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
              getTooltipItems: (spots) {
                return spots.map((s) {
                  final idx = s.x.round().clamp(0, points.length - 1);
                  final p = points[idx];
                  final isIncome = s.barIndex == 0;
                  return LineTooltipItem(
                    '${shortMonths[p.month - 1]} · ${isIncome ? 'Masuk' : 'Keluar'}\n${CurrencyFormatter.formatIdr(s.y)}',
                    AppTypography.labelSm(color: AppColors.onPrimary),
                  );
                }).toList();
              },
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < points.length; i++)
                  FlSpot(i.toDouble(), points[i].income),
              ],
              isCurved: true,
              preventCurveOverShooting: true,
              color: AppColors.googleGreen,
              barWidth: 3,
              isStrokeCapRound: true,
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.googleGreen.withValues(alpha: 0.22),
                    AppColors.googleGreen.withValues(alpha: 0.01),
                  ],
                ),
              ),
              dotData: FlDotData(
                show: true,
                getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                  radius: 4,
                  color: AppColors.googleGreen,
                  strokeWidth: 2,
                  strokeColor: AppColors.surfaceLowest,
                ),
              ),
            ),
            LineChartBarData(
              spots: [
                for (var i = 0; i < points.length; i++)
                  FlSpot(i.toDouble(), points[i].expense),
              ],
              isCurved: true,
              preventCurveOverShooting: true,
              color: AppColors.googleRed,
              barWidth: 3,
              isStrokeCapRound: true,
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.googleRed.withValues(alpha: 0.16),
                    AppColors.googleRed.withValues(alpha: 0.01),
                  ],
                ),
              ),
              dotData: FlDotData(
                show: true,
                getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                  radius: 4,
                  color: AppColors.googleRed,
                  strokeWidth: 2,
                  strokeColor: AppColors.surfaceLowest,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyBarChart(FinancialReportData report) {
    final maxBucketValue = report.weeklyBuckets.fold<double>(
      0.0,
      (m, b) => math.max(m, math.max(b.income, b.expense)),
    );
    final maxY = maxBucketValue > 0 ? maxBucketValue * 1.2 : 100000.0;
    final stepY = maxY / 3;

    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          minY: 0,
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
                reservedSize: 68,
                interval: stepY,
                getTitlesWidget: (value, _) {
                  if (value > maxY * 0.99) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      value <= 0
                          ? 'Rp 0'
                          : CurrencyFormatter.formatCompactIdr(value),
                      style: AppTypography.monoMd().copyWith(fontSize: 11),
                      textAlign: TextAlign.right,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, _) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= report.weeklyBuckets.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      report.weeklyBuckets[idx].label,
                      style: AppTypography.labelMd(color: AppColors.onSurface),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: report.weeklyBuckets.asMap().entries.map((entry) {
            final i = entry.key;
            final b = entry.value;
            return BarChartGroupData(
              x: i,
              barsSpace: 6,
              barRods: [
                BarChartRodData(
                  toY: b.income,
                  color: AppColors.googleGreen,
                  width: 16,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
                BarChartRodData(
                  toY: b.expense,
                  color: AppColors.googleRed,
                  width: 16,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ],
            );
          }).toList(growable: false),
        ),
      ),
    );
  }

  Widget _buildCategoryBreakdownCard(FinancialReportData report, double width) {
    final rows = report.categoryBreakdowns;
    final topRow = rows.firstOrNull;
    final isWideInner = width >= 540;
    final isCompactMobile = width < AppSpacing.tabletBreakpoint;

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
          Wrap(
            spacing: 10,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Rincian Pengeluaran', style: AppTypography.titleMd()),
                  const SizedBox(height: 2),
                  Text(
                    'Kategori terbesar periode terpilih',
                    style: AppTypography.bodySm(),
                  ),
                ],
              ),
              Text(
                'Total ${CurrencyFormatter.formatIdr(report.totalExpense)}',
                style: AppTypography.labelMd(),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Text(
                'Belum ada transaksi pengeluaran pada periode ini.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
              ),
            )
          else ...[
            Builder(
              builder: (context) {
                final donut = SizedBox(
                  width: 176,
                  height: 176,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          centerSpaceRadius: 56,
                          sectionsSpace: 2,
                          startDegreeOffset: -90,
                          sections: rows.asMap().entries.map((entry) {
                            final i = entry.key;
                            final row = entry.value;
                            return PieChartSectionData(
                              value: row.amount > 0 ? row.amount : 1,
                              color: _googleCategoryPalette[
                                  i % _googleCategoryPalette.length],
                              radius: 22,
                              showTitle: false,
                            );
                          }).toList(growable: false),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Terbesar', style: AppTypography.bodySm()),
                          Text(
                            '${topRow?.percentageRounded ?? 0}%',
                            style: AppTypography.titleLg(),
                          ),
                        ],
                      ),
                    ],
                  ),
                );

                final rankedList = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rows.asMap().entries.map((entry) {
                    final i = entry.key;
                    final row = entry.value;
                    final color = _googleCategoryPalette[
                        i % _googleCategoryPalette.length];
                    final tint = _googleCategoryTintPalette[
                        i % _googleCategoryTintPalette.length];
                    final onTint = _googleCategoryOnTintPalette[
                        i % _googleCategoryOnTintPalette.length];

                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: i < rows.length - 1 ? 14 : 0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            row.categoryName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.titleSm(),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: tint,
                                            borderRadius:
                                                BorderRadius.circular(9999),
                                          ),
                                          child: Text(
                                            '${row.percentageRounded}%',
                                            style: AppTypography.labelSm(
                                              color: onTint,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      CurrencyFormatter.formatIdr(row.amount),
                                      style: AppTypography.titleSm(),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(9999),
                            child: Container(
                              height: 8,
                              color: AppColors.surfaceSubtle,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: row.percentage.clamp(0.0, 1.0),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: color,
                                      borderRadius: BorderRadius.circular(9999),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(growable: false),
                );

                if (isWideInner) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      donut,
                      const SizedBox(width: 24),
                      Expanded(child: rankedList),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: donut),
                    const SizedBox(height: 20),
                    rankedList,
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAccountDistributionCard(List<CashAccount> accounts, double width) {
    final totalBalance = accounts.fold<double>(
      0.0,
      (sum, acc) => sum + (acc.balance > 0 ? acc.balance : 0),
    );
    final isCompactMobile = width < AppSpacing.tabletBreakpoint;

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
                    Text('Distribusi Saldo Akun', style: AppTypography.titleMd()),
                    const SizedBox(height: 2),
                    Text(
                      'Posisi dana saat ini di ${accounts.length} dompet',
                      style: AppTypography.bodySm(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                CurrencyFormatter.formatIdr(totalBalance),
                style: AppTypography.titleSm(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (accounts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Belum ada akun kas aktif.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
              ),
            )
          else ...[
            // Horizontal Stacked Proportional Bar
            ClipRRect(
              borderRadius: BorderRadius.circular(9999),
              child: SizedBox(
                height: 12,
                child: totalBalance <= 0
                    ? Container(color: AppColors.surfaceSubtle)
                    : Row(
                        children: accounts.asMap().entries.map((entry) {
                          final i = entry.key;
                          final acc = entry.value;
                          final ratio = acc.balance > 0
                              ? (acc.balance / totalBalance)
                              : 0.0;
                          final flex = math.max(1, (ratio * 1000).round());
                          return Expanded(
                            flex: flex,
                            child: Container(
                              margin: EdgeInsets.only(
                                right: i < accounts.length - 1 ? 2 : 0,
                              ),
                              color: _googleCategoryPalette[
                                  i % _googleCategoryPalette.length],
                            ),
                          );
                        }).toList(growable: false),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            ...accounts.asMap().entries.map((entry) {
              final i = entry.key;
              final acc = entry.value;
              final pct = totalBalance > 0 && acc.balance > 0
                  ? ((acc.balance / totalBalance) * 100).round()
                  : 0;
              return Container(
                margin: EdgeInsets.only(bottom: i < accounts.length - 1 ? 10 : 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppBorders.controlRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    LedgerVisuals.accountBadge(acc, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                acc.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.titleSm(),
                              ),
                              Text(
                                '$pct% dari total saldo',
                                style: AppTypography.bodySm(),
                              ),
                            ],
                          ),
                          Text(
                            CurrencyFormatter.formatIdr(acc.balance),
                            style: AppTypography.titleSm(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildSubscriptionsSection({
    required SubscriptionsState subsState,
    required Map<int, TransactionCategory> categoriesById,
    required double width,
  }) {
    final summary = subsState.summary;
    final isTabletOrDesktop = width >= AppSpacing.tabletBreakpoint;
    final firstAlert = summary.alertEvaluations.firstOrNull;
    final paidSample = subsState.subscriptions
        .where((s) => SubscriptionStatusEvaluator.isPaidInMonth(s))
        .firstOrNull;

    final metricCards = [
      _SubMetricTile(
        title: 'Total Biaya / Bulan',
        value: CurrencyFormatter.formatIdr(summary.monthlyNormalizedTotal),
        subtitle: '${summary.activeCount} layanan aktif',
        icon: Icons.autorenew_rounded,
        tintColor: AppColors.tintBlue,
        onTintColor: AppColors.onTintBlue,
      ),
      _SubMetricTile(
        title: 'Sudah Dibayar Bulan Ini',
        value: '${summary.paidThisMonthCount} Layanan',
        subtitle: paidSample != null
            ? '${paidSample.serviceName} · ${CurrencyFormatter.formatIdr(summary.paidThisMonthTotal)}'
            : 'Belum ada pembayaran bulan ini',
        icon: Icons.check_circle_outline,
        tintColor: AppColors.tintGreen,
        onTintColor: AppColors.onTintGreen,
      ),
      _SubMetricTile(
        title: 'Mendekati Jatuh Tempo',
        value: '${summary.dueAlertCount} Layanan',
        subtitle: firstAlert != null
            ? '${firstAlert.subscription.serviceName} · ${CurrencyFormatter.formatIdr(firstAlert.subscription.amount)}'
            : 'Semua jadwal aman',
        badgeText: summary.dueAlertCount > 0 ? 'H-3' : null,
        icon: Icons.notifications_active_outlined,
        tintColor: summary.dueAlertCount > 0
            ? AppColors.tintYellow
            : AppColors.surfaceSubtle,
        onTintColor: summary.dueAlertCount > 0
            ? AppColors.onTintYellow
            : AppColors.onSurfaceVariant,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Langganan Berkala', style: AppTypography.headlineSm()),
                const SizedBox(height: 2),
                Text(
                  'Pengingat otomatis H-3 sebelum jatuh tempo (${summary.activeCount} layanan aktif)',
                  style: AppTypography.bodySm(),
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: () => showSubscriptionFormDialog(context, ref),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Tambah Langganan'),
            ),
          ],
        ),
        const SizedBox(height: 16),

        if (isTabletOrDesktop)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: metricCards[0]),
                const SizedBox(width: 16),
                Expanded(child: metricCards[1]),
                const SizedBox(width: 16),
                Expanded(child: metricCards[2]),
              ],
            ),
          )
        else ...[
          metricCards[0],
          const SizedBox(height: 12),
          metricCards[1],
          const SizedBox(height: 12),
          metricCards[2],
        ],
        const SizedBox(height: 16),

        if (subsState.isLoading && subsState.subscriptions.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (subsState.subscriptions.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              borderRadius: AppBorders.cardRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.tintBlue,
                    borderRadius: AppBorders.cardRadius,
                  ),
                  child: const Icon(
                    Icons.autorenew_rounded,
                    size: 26,
                    color: AppColors.onTintBlue,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Belum ada langganan berkala',
                  style: AppTypography.headlineSm(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Catat tagihan rutin seperti WiFi kos, listrik, atau Spotify untuk menerima pengingat otomatis H-3.',
                  style: AppTypography.bodySm(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () => showSubscriptionFormDialog(context, ref),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah Langganan Pertama'),
                ),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              borderRadius: AppBorders.cardRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: subsState.subscriptions.asMap().entries.map((entry) {
                final idx = entry.key;
                final sub = entry.value;
                final eval = SubscriptionStatusEvaluator.evaluate(sub);
                final catName = categoriesById[sub.categoryId]?.name ??
                    'Kategori #${sub.categoryId}';

                final Color badgeBg;
                final Color badgeFg;
                final String statusLabel;
                if (!sub.isActive) {
                  badgeBg = AppColors.surfaceSubtle;
                  badgeFg = AppColors.onSurfaceVariant;
                  statusLabel = 'Nonaktif';
                } else if (eval.alertLevel == SubscriptionAlertLevel.overdue) {
                  badgeBg = AppColors.tintRed;
                  badgeFg = AppColors.onTintRed;
                  statusLabel = 'Terlambat ${eval.daysUntilDue.abs()} Hari';
                } else if (eval.alertLevel == SubscriptionAlertLevel.dueSoon) {
                  badgeBg = AppColors.tintYellow;
                  badgeFg = AppColors.onTintYellow;
                  statusLabel = eval.daysUntilDue == 0
                      ? 'H-0 Jatuh Tempo'
                      : 'H-${eval.daysUntilDue} Jatuh Tempo';
                } else {
                  badgeBg = AppColors.surfaceSubtle;
                  badgeFg = AppColors.onSurfaceVariant;
                  statusLabel = '${eval.daysUntilDue} Hari Lagi';
                }

                return Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    border: idx < subsState.subscriptions.length - 1
                        ? const Border(
                            bottom: BorderSide(color: AppColors.border),
                          )
                        : null,
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: eval.needsAttention
                                    ? badgeBg
                                    : AppColors.tintBlue,
                                borderRadius: AppBorders.controlRadius,
                              ),
                              child: Icon(
                                Icons.autorenew_rounded,
                                size: 20,
                                color: eval.needsAttention
                                    ? badgeFg
                                    : AppColors.onTintBlue,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sub.serviceName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.titleMd(),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$catName · ${sub.billingCycle.label} · Tempo ${DateFormatter.formatShort(sub.nextDueDate)}',
                                    style: AppTypography.bodySm(),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            CurrencyFormatter.formatIdr(sub.amount),
                            style: AppTypography.headlineSm(),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(9999),
                            ),
                            child: Text(
                              statusLabel,
                              style: AppTypography.labelSm(color: badgeFg),
                            ),
                          ),
                          IconButton(
                            onPressed: () => showSubscriptionFormDialog(
                              context,
                              ref,
                              existing: sub,
                            ),
                            tooltip: 'Ubah langganan',
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          IconButton(
                            onPressed: () => _confirmDeleteSub(sub),
                            tooltip: 'Hapus langganan',
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.onTintRed,
                            ),
                          ),
                          if (sub.isActive)
                            eval.needsAttention
                                ? FilledButton(
                                    onPressed: subsState.isSubmitting
                                        ? null
                                        : () => showPaySubscriptionDialog(
                                              context,
                                              ref,
                                              subscription: sub,
                                            ),
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                    ),
                                    child: const Text('Bayar Sekarang'),
                                  )
                                : OutlinedButton(
                                    onPressed: subsState.isSubmitting
                                        ? null
                                        : () => showPaySubscriptionDialog(
                                              context,
                                              ref,
                                              subscription: sub,
                                            ),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                    ),
                                    child: const Text('Tandai Bayar'),
                                  ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(growable: false),
            ),
          ),
      ],
    );
  }
}

class _CompactMobileReportCard extends StatelessWidget {
  const _CompactMobileReportCard({
    required this.title,
    required this.amount,
    required this.badgeText,
    required this.tintColor,
    required this.borderColor,
    required this.onTintColor,
  });

  final String title;
  final String amount;
  final String badgeText;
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
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelSm(color: onTintColor),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(amount, style: AppTypography.titleLg()),
          ),
          const SizedBox(height: 4),
          Text(
            badgeText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelSm(color: onTintColor),
          ),
        ],
      ),
    );
  }
}

class _ReportSummaryCard extends StatelessWidget {
  const _ReportSummaryCard({
    required this.title,
    required this.amount,
    required this.badgeText,
    required this.icon,
    required this.tintColor,
    required this.borderColor,
    required this.onTintColor,
  });

  final String title;
  final String amount;
  final String badgeText;
  final IconData icon;
  final Color tintColor;
  final Color borderColor;
  final Color onTintColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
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
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.labelLg(color: onTintColor),
                ),
              ),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.controlRadius,
                ),
                child: Icon(icon, size: 18, color: onTintColor),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(amount, style: AppTypography.headlineMd()),
              ),
              Text(
                badgeText,
                style: AppTypography.labelSm(color: onTintColor),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubMetricTile extends StatelessWidget {
  const _SubMetricTile({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.tintColor,
    required this.onTintColor,
    this.badgeText,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color tintColor;
  final Color onTintColor;
  final String? badgeText;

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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.labelMd(),
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tintColor,
                  borderRadius: AppBorders.controlRadius,
                ),
                child: Icon(icon, size: 18, color: onTintColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(value, style: AppTypography.headlineMd()),
              if (badgeText != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.tintRed,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Text(
                    badgeText!,
                    style: AppTypography.labelSm(color: AppColors.onTintRed),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySm(),
          ),
        ],
      ),
    );
  }
}

class _PillChoiceButton extends StatelessWidget {
  const _PillChoiceButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.tintBlue : AppColors.surfaceLowest,
      borderRadius: BorderRadius.circular(9999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 16,
            vertical: compact ? 6 : 8,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(
              color: selected ? Colors.transparent : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.labelMd(
              color: selected
                  ? AppColors.onTintBlue
                  : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleArrowButton extends StatelessWidget {
  const _CircleArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surfaceLowest,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(icon, size: 18, color: AppColors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTypography.labelMd(color: AppColors.onSurface),
        ),
      ],
    );
  }
}

class _FeedbackBar extends StatelessWidget {
  const _FeedbackBar({
    required this.message,
    required this.isError,
    required this.onClose,
  });

  final String message;
  final bool isError;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isError ? AppColors.tintRed : AppColors.tintGreen,
        borderRadius: AppBorders.controlRadius,
        border: Border.all(
          color: isError ? AppColors.googleRed : AppColors.googleGreen,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: isError ? AppColors.onTintRed : AppColors.onTintGreen,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySm(
                color: isError ? AppColors.onTintRed : AppColors.onTintGreen,
              ),
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: Icon(
              Icons.close,
              size: 16,
              color: isError ? AppColors.onTintRed : AppColors.onTintGreen,
            ),
          ),
        ],
      ),
    );
  }
}
