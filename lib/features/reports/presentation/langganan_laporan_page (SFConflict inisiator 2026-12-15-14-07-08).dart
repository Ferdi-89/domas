import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_badge.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_card.dart';
import '../../../core/widgets/mascot_widget.dart';
import '../../accounts/application/accounts_providers.dart';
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
  combined('TAMPILAN GABUNGAN'),
  subscriptions('LANGGANAN BERKALA'),
  reports('LAPORAN & ANALITIK');

  const LanggananLaporanTab(this.label);
  final String label;
}

/// Halaman Langganan Berkala (H-3) & Laporan Keuangan (`05_langganan_laporan`, `UC-28` - `UC-35`).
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

  static const List<Color> _stackedPalette = <Color>[
    AppColors.primary,
    Color(0xFF5D5E66),
    AppColors.outline,
    AppColors.outlineVariant,
    AppColors.surfaceDim,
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
    final fileName = 'inisiator_laporan_$startTag.csv';
    final result = await exportCsvFile(fileName: fileName, csvContent: csv);

    if (!mounted) return;
    if (result.downloadedOnWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Berkas $fileName berhasil diunduh.')),
      );
      return;
    }

    Clipboard.setData(ClipboardData(text: csv)).ignore();
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 540),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'EKSPOR CSV LAPORAN',
                  style: AppTypography.headlineSm(),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  result.savedFilePath != null
                      ? 'CSV disimpan ke: ${result.savedFilePath} (juga disalin ke clipboard).'
                      : 'CSV disalin ke clipboard.',
                  style: AppTypography.bodySm(color: AppColors.safeGreen),
                ),
                const SizedBox(height: AppSpacing.md),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      border: Border.all(color: AppColors.border, width: 1),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        csv,
                        style: AppTypography.labelSm(color: AppColors.primary),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    BrutalistButton(
                      label: 'TUTUP',
                      compact: true,
                      onPressed: () => Navigator.of(ctx).pop(),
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

  Future<void> _confirmDeleteSub(Subscription sub) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('HAPUS LANGGANAN?', style: AppTypography.headlineSm()),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Layanan "${sub.serviceName}" akan dihapus dari pengingat berkala.',
                  style: AppTypography.bodySm(),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    BrutalistButton(
                      label: 'BATAL',
                      variant: BrutalistButtonVariant.secondary,
                      compact: true,
                      onPressed: () => Navigator.of(ctx).pop(false),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    BrutalistButton(
                      label: 'HAPUS',
                      variant: BrutalistButtonVariant.danger,
                      compact: true,
                      onPressed: () => Navigator.of(ctx).pop(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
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
    final range = ref.watch(reportDateRangeProvider);
    final reportAsync = ref.watch(financialReportDataProvider);
    final width = MediaQuery.sizeOf(context).width;

    final showSubs = _activeTab == LanggananLaporanTab.combined ||
        _activeTab == LanggananLaporanTab.subscriptions;
    final showReports = _activeTab == LanggananLaporanTab.combined ||
        _activeTab == LanggananLaporanTab.reports;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (subsState.errorMessage != null)
            _FeedbackBar(
              message: subsState.errorMessage!,
              color: AppColors.dangerRed,
              bgColor: AppColors.dangerRedTint,
              onClose: () => ref
                  .read(subscriptionsControllerProvider.notifier)
                  .clearFeedback(),
            ),
          if (subsState.infoMessage != null)
            _FeedbackBar(
              message: subsState.infoMessage!,
              color: AppColors.safeGreen,
              bgColor: AppColors.safeGreenTint,
              onClose: () => ref
                  .read(subscriptionsControllerProvider.notifier)
                  .clearFeedback(),
            ),

          // Top Segmented Master Tab Bar (Stitch 05_langganan_laporan)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            decoration: const BoxDecoration(
              color: AppColors.surfaceLowest,
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLow,
                    border: Border.all(color: AppColors.primary, width: 1),
                  ),
                  child: Wrap(
                    spacing: 2,
                    runSpacing: 2,
                    children: LanggananLaporanTab.values.map((tab) {
                      final isSelected = _activeTab == tab;
                      return InkWell(
                        onTap: () => setState(() => _activeTab = tab),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 10,
                          ),
                          color: isSelected
                              ? AppColors.primary
                              : Colors.transparent,
                          child: Text(
                            tab.label,
                            style: AppTypography.labelSm(
                              color: isSelected
                                  ? AppColors.onPrimary
                                  : AppColors.onSurface,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      );
                    }).toList(growable: false),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      color: AppColors.safeGreen,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        'MODUL KEUANGAN // LANGGANAN & NERACA',
                        style: AppTypography.labelSm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showSubs) ...[
                  _buildSubscriptionsSection(
                    subsState: subsState,
                    categoriesById: categoriesById,
                    width: width,
                  ),
                  if (showReports) const SizedBox(height: AppSpacing.xl),
                ],
                if (showReports)
                  _buildAnalyticsSection(
                    range: range,
                    reportAsync: reportAsync,
                    width: width,
                  ),
              ],
            ),
          ),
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
    final isWide = width >= 860;
    final firstAlert = summary.alertEvaluations.firstOrNull;
    final paidSample = subsState.subscriptions
        .where((s) => SubscriptionStatusEvaluator.isPaidInMonth(s))
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.primary, width: 1),
            ),
          ),
          child: Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MODUL 01 // KOMITMEN RUTIN',
                    style: AppTypography.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    'LANGGANAN BERKALA (RECURRING)',
                    style: AppTypography.headlineLg(),
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'STATUS: ${summary.activeCount} LAYANAN AKTIF',
                    style: AppTypography.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  BrutalistButton(
                    label: '+ Tambah Langganan',
                    compact: true,
                    onPressed: () => showSubscriptionFormDialog(context, ref),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 3 Metrics Cards
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceLowest,
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _SubMetricCard(
                        title: 'TOTAL BIAYA / BULAN',
                        value: CurrencyFormatter.formatIdr(
                          summary.monthlyNormalizedTotal,
                        ),
                        footerLeft: 'Komitmen rutin bulanan',
                        footerRight: '${summary.activeCount} Aktif',
                        trailing: const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 16,
                          color: AppColors.onSurfaceVariant,
                        ),
                        borderRight: true,
                      ),
                    ),
                    Expanded(
                      child: _SubMetricCard(
                        title: 'SUDAH DIBAYAR BULAN INI',
                        value: '${summary.paidThisMonthCount} Layanan',
                        footerLeft: paidSample?.serviceName ?? 'Belum ada bulan ini',
                        footerRight: summary.paidThisMonthTotal > 0
                            ? 'LUNAS ${CurrencyFormatter.formatIdr(summary.paidThisMonthTotal)}'
                            : '-',
                        footerRightColor: AppColors.safeGreen,
                        trailing: const MascotWidget(
                          mascot: InisiatorMascot.tidur,
                          width: 44,
                          height: 28,
                        ),
                        borderRight: true,
                      ),
                    ),
                    Expanded(
                      child: _SubMetricCard(
                        title: 'MENDEKATI JATUH TEMPO',
                        value: '${summary.dueAlertCount} Layanan',
                        valueColor: summary.dueAlertCount > 0
                            ? AppColors.dangerRed
                            : AppColors.primary,
                        badge: summary.dueAlertCount > 0 ? 'H-3' : null,
                        footerLeft: firstAlert?.subscription.serviceName ??
                            'Semua aman',
                        footerRight: firstAlert != null
                            ? CurrencyFormatter.formatIdr(
                                firstAlert.subscription.amount,
                              )
                            : '-',
                        backgroundColor: AppColors.surfaceLow,
                        trailing: const MascotWidget(
                          mascot: InisiatorMascot.peeking,
                          width: 40,
                          height: 26,
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SubMetricCard(
                      title: 'TOTAL BIAYA / BULAN',
                      value: CurrencyFormatter.formatIdr(
                        summary.monthlyNormalizedTotal,
                      ),
                      footerLeft: 'Komitmen rutin bulanan',
                      footerRight: '${summary.activeCount} Aktif',
                      borderBottom: true,
                    ),
                    _SubMetricCard(
                      title: 'SUDAH DIBAYAR BULAN INI',
                      value: '${summary.paidThisMonthCount} Layanan',
                      footerLeft: paidSample?.serviceName ?? 'Belum ada bulan ini',
                      footerRight: summary.paidThisMonthTotal > 0
                          ? 'LUNAS ${CurrencyFormatter.formatIdr(summary.paidThisMonthTotal)}'
                          : '-',
                      footerRightColor: AppColors.safeGreen,
                      trailing: const MascotWidget(
                        mascot: InisiatorMascot.tidur,
                        width: 44,
                        height: 28,
                      ),
                      borderBottom: true,
                    ),
                    _SubMetricCard(
                      title: 'MENDEKATI JATUH TEMPO',
                      value: '${summary.dueAlertCount} Layanan',
                      valueColor: summary.dueAlertCount > 0
                          ? AppColors.dangerRed
                          : AppColors.primary,
                      badge: summary.dueAlertCount > 0 ? 'H-3' : null,
                      footerLeft:
                          firstAlert?.subscription.serviceName ?? 'Semua aman',
                      footerRight: firstAlert != null
                          ? CurrencyFormatter.formatIdr(
                              firstAlert.subscription.amount,
                            )
                          : '-',
                      backgroundColor: AppColors.surfaceLow,
                    ),
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Subscriptions List / Table
        if (subsState.isLoading && subsState.subscriptions.isEmpty)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (subsState.subscriptions.isEmpty)
          BrutalistCard(
            backgroundColor: AppColors.surfaceLowest,
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: [
                const MascotWidget(
                  mascot: InisiatorMascot.tidur,
                  width: 84,
                  height: 48,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Belum Ada Langganan Berkala',
                  style: AppTypography.headlineSm(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Catat tagihan rutin seperti WiFi kos, listrik, atau Spotify untuk menerima pengingat otomatis H-3.',
                  style: AppTypography.bodySm(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                BrutalistButton(
                  label: '+ Tambah Langganan Pertama',
                  compact: true,
                  onPressed: () => showSubscriptionFormDialog(context, ref),
                ),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: subsState.subscriptions.asMap().entries.map((entry) {
                final idx = entry.key;
                final sub = entry.value;
                final eval = SubscriptionStatusEvaluator.evaluate(sub);
                final catName = categoriesById[sub.categoryId]?.name ??
                    'Kategori #${sub.categoryId}';

                final BrutalistBadgeTone statusTone;
                final String statusLabel;
                if (!sub.isActive) {
                  statusTone = BrutalistBadgeTone.neutral;
                  statusLabel = 'NONAKTIF';
                } else if (eval.alertLevel == SubscriptionAlertLevel.overdue) {
                  statusTone = BrutalistBadgeTone.danger;
                  statusLabel = 'TERLAMBAT ${eval.daysUntilDue.abs()} HARI';
                } else if (eval.alertLevel == SubscriptionAlertLevel.dueSoon) {
                  statusTone = BrutalistBadgeTone.warning;
                  statusLabel = eval.daysUntilDue == 0
                      ? 'H-0 JATUH TEMPO'
                      : 'H-${eval.daysUntilDue} JATUH TEMPO';
                } else {
                  statusTone = BrutalistBadgeTone.neutral;
                  statusLabel = '${eval.daysUntilDue} HARI LAGI';
                }

                return Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: eval.needsAttention
                        ? AppColors.surfaceLow
                        : AppColors.surfaceLowest,
                    border: Border(
                      left: BorderSide(
                        color: !sub.isActive
                            ? AppColors.border
                            : (eval.alertLevel == SubscriptionAlertLevel.overdue
                                ? AppColors.dangerRed
                                : (eval.alertLevel ==
                                        SubscriptionAlertLevel.dueSoon
                                    ? AppColors.warningAmber
                                    : Colors.transparent)),
                        width: 3,
                      ),
                      bottom: idx < subsState.subscriptions.length - 1
                          ? const BorderSide(color: AppColors.border, width: 1)
                          : BorderSide.none,
                    ),
                  ),
                  child: Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 320),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sub.serviceName,
                              style: AppTypography.labelLg(),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                BrutalistBadge(
                                  label: catName.toUpperCase(),
                                  tone: BrutalistBadgeTone.neutral,
                                  compact: true,
                                ),
                                Text(
                                  '• ${sub.billingCycle.label.toUpperCase()}',
                                  style: AppTypography.labelSm(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  '• Tempo ${DateFormatter.formatShort(sub.nextDueDate)}',
                                  style: AppTypography.labelSm(
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            CurrencyFormatter.formatIdr(sub.amount),
                            style: AppTypography.headlineSm(),
                          ),
                          BrutalistBadge(
                            label: statusLabel,
                            tone: statusTone,
                            compact: true,
                          ),
                          IconButton(
                            onPressed: () => showSubscriptionFormDialog(
                              context,
                              ref,
                              existing: sub,
                            ),
                            tooltip: 'Ubah langganan',
                            icon: const Icon(Icons.edit_outlined, size: 17),
                          ),
                          IconButton(
                            onPressed: () => _confirmDeleteSub(sub),
                            tooltip: 'Hapus langganan',
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 17,
                              color: AppColors.dangerRed,
                            ),
                          ),
                          if (sub.isActive)
                            BrutalistButton(
                              label: eval.needsAttention
                                  ? 'Bayar Sekarang'
                                  : 'Tandai Bayar',
                              variant: eval.needsAttention
                                  ? BrutalistButtonVariant.primary
                                  : BrutalistButtonVariant.secondary,
                              compact: true,
                              onPressed: subsState.isSubmitting
                                  ? null
                                  : () => showPaySubscriptionDialog(
                                        context,
                                        ref,
                                        subscription: sub,
                                      ),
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

  Widget _buildAnalyticsSection({
    required ReportDateRange range,
    required AsyncValue<FinancialReportData> reportAsync,
    required double width,
  }) {
    final isDesktop = width >= 1024;
    final rangeLabel =
        '${DateFormatter.formatShort(range.startDate).toUpperCase()} — ${DateFormatter.formatShort(range.endDate).toUpperCase()}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.primary, width: 1),
            ),
          ),
          child: Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MODUL 02 // VISUALISASI NERACA',
                    style: AppTypography.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    'LAPORAN KEUANGAN & ANALITIK',
                    style: AppTypography.headlineLg(),
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLowest,
                      border: Border.all(color: AppColors.border, width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => ref
                              .read(reportDateRangeProvider.notifier)
                              .shiftMonth(-1),
                          child: const SizedBox(
                            width: 34,
                            height: 36,
                            child: Icon(Icons.chevron_left, size: 18),
                          ),
                        ),
                        Flexible(
                          child: InkWell(
                            onTap: () => _pickCustomRange(range),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 8,
                              ),
                              decoration: const BoxDecoration(
                                border: Border.symmetric(
                                  vertical: BorderSide(
                                    color: AppColors.border,
                                    width: 1,
                                  ),
                                ),
                              ),
                              child: Text(
                                rangeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSm(
                                  color: AppColors.primary,
                                ).copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => ref
                              .read(reportDateRangeProvider.notifier)
                              .shiftMonth(1),
                          child: const SizedBox(
                            width: 34,
                            height: 36,
                            child: Icon(Icons.chevron_right, size: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                  BrutalistButton(
                    label: 'Ekspor CSV',
                    icon: Icons.download,
                    compact: true,
                    onPressed: reportAsync.value != null
                        ? () => _exportCsv(reportAsync.value!)
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        reportAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => BrutalistCard(
            backgroundColor: AppColors.dangerRedTint,
            borderColor: AppColors.dangerRed,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              'Gagal memuat laporan: $err',
              style: AppTypography.bodySm(color: AppColors.dangerRed),
            ),
          ),
          data: (report) {
            final chart1 = _buildWeeklyCashflowCard(report);
            final chart2 = _buildCategoryDistributionCard(report);

            if (isDesktop) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: chart1),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(child: chart2),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                chart1,
                const SizedBox(height: AppSpacing.lg),
                chart2,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildWeeklyCashflowCard(FinancialReportData report) {
    final maxBucketValue = report.weeklyBuckets.fold<double>(
      0.0,
      (m, b) => math.max(m, math.max(b.income, b.expense)),
    );
    final maxY = maxBucketValue > 0 ? maxBucketValue * 1.15 : 100000.0;
    final savingsPct = (report.savingsRatio * 100).toStringAsFixed(1);

    return BrutalistCard(
      backgroundColor: AppColors.surfaceLowest,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CHART 01 // NERACA MINGGUAN',
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    Text('ARUS KAS MINGGUAN', style: AppTypography.headlineSm()),
                  ],
                ),
                const Wrap(
                  spacing: AppSpacing.md,
                  children: [
                    _LegendItem(
                      color: AppColors.safeGreen,
                      label: 'PEMASUKAN',
                    ),
                    _LegendItem(
                      color: AppColors.dangerRed,
                      label: 'PENGELUARAN',
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _CashflowMiniStat(
                    label: 'TOTAL MASUK',
                    value: CurrencyFormatter.formatIdr(report.totalIncome),
                    color: AppColors.safeGreen,
                    borderRight: true,
                  ),
                ),
                Expanded(
                  child: _CashflowMiniStat(
                    label: 'TOTAL KELUAR',
                    value: CurrencyFormatter.formatIdr(report.totalExpense),
                    color: AppColors.dangerRed,
                    borderRight: true,
                  ),
                ),
                Expanded(
                  child: _CashflowMiniStat(
                    label: 'SURPLUS BERSIH',
                    value: CurrencyFormatter.formatIdr(
                      report.netSurplus,
                      showSign: true,
                    ),
                    color: report.netSurplus >= 0
                        ? AppColors.primary
                        : AppColors.dangerRed,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: 210,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                minY: 0,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 3,
                  getDrawingHorizontalLine: (_) => const FlLine(
                    color: AppColors.border,
                    strokeWidth: 1,
                    dashArray: [4, 4],
                  ),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: const Border(
                    bottom: BorderSide(color: AppColors.primary, width: 1),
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
                      reservedSize: 70,
                      interval: maxY / 3,
                      getTitlesWidget: (value, _) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text(
                          CurrencyFormatter.formatCompactIdr(value),
                          style: AppTypography.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, _) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= report.weeklyBuckets.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            report.weeklyBuckets[idx].label,
                            style: AppTypography.labelSm(
                              color: AppColors.primary,
                            ).copyWith(fontWeight: FontWeight.w700),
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
                        color: AppColors.safeGreen,
                        width: 18,
                        borderRadius: BorderRadius.zero,
                      ),
                      BarChartRodData(
                        toY: b.expense,
                        color: AppColors.dangerRed,
                        width: 18,
                        borderRadius: BorderRadius.zero,
                      ),
                    ],
                  );
                }).toList(growable: false),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  'RATA-RATA KELUAR / MINGGU: ${CurrencyFormatter.formatIdr(report.averageWeeklyExpense)}',
                  style: AppTypography.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                Text(
                  '${report.netSurplus >= 0 ? '+' : ''}$savingsPct% RASIO TABUNGAN',
                  style: AppTypography.labelSm(
                    color: report.savingsRatio >= 0
                        ? AppColors.safeGreen
                        : AppColors.dangerRed,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryDistributionCard(FinancialReportData report) {
    final rows = report.categoryBreakdowns;

    return BrutalistCard(
      backgroundColor: AppColors.surfaceLowest,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CHART 02 // DISTRIBUSI BEBAN',
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      'PORSI PENGELUARAN PER KATEGORI',
                      style: AppTypography.headlineSm(),
                    ),
                  ],
                ),
                BrutalistBadge(
                  label:
                      'TOTAL: ${CurrencyFormatter.formatIdr(report.totalExpense)}',
                  tone: BrutalistBadgeTone.neutral,
                  compact: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Column(
                children: [
                  const MascotWidget(
                    mascot: InisiatorMascot.tidur,
                    width: 72,
                    height: 44,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Belum ada transaksi pengeluaran pada periode ini.',
                    style: AppTypography.bodySm(),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else ...[
            // Stacked horizontal proportional bar
            Container(
              height: 32,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: AppColors.surfaceLow,
                border: Border.all(color: AppColors.primary, width: 1),
              ),
              child: Row(
                children: rows.asMap().entries.map((entry) {
                  final i = entry.key;
                  final row = entry.value;
                  final flexVal = math.max(1, (row.percentage * 1000).round());
                  final bg = _stackedPalette[i % _stackedPalette.length];
                  final textColor = i <= 2
                      ? AppColors.onPrimary
                      : AppColors.onSurface;
                  return Expanded(
                    flex: flexVal,
                    child: Container(
                      margin: EdgeInsets.only(
                        right: i < rows.length - 1 ? 2 : 0,
                      ),
                      color: bg,
                      alignment: Alignment.center,
                      child: row.percentageRounded >= 8
                          ? Text(
                              '${row.percentageRounded}%',
                              style: AppTypography.labelSm(color: textColor)
                                  .copyWith(fontWeight: FontWeight.w700),
                            )
                          : null,
                    ),
                  );
                }).toList(growable: false),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: ['0%', '25%', '50%', '75%', '100%']
                  .map(
                    (tick) => Text(
                      tick,
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
            const SizedBox(height: AppSpacing.md),

            // Ranked table
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rows.asMap().entries.map((entry) {
                  final i = entry.key;
                  final row = entry.value;
                  final swatch = _stackedPalette[i % _stackedPalette.length];

                  final String deltaLabel;
                  final Color deltaColor;
                  if (row.deltaPercent == null) {
                    deltaLabel = 'Baru';
                    deltaColor = AppColors.onSurfaceVariant;
                  } else if (row.deltaPercent!.abs() < 0.5) {
                    deltaLabel = '0% (Stabil)';
                    deltaColor = AppColors.onSurfaceVariant;
                  } else if (row.deltaPercent! < 0) {
                    deltaLabel =
                        '${row.deltaPercent!.round()}% (Hemat)';
                    deltaColor = AppColors.safeGreen;
                  } else {
                    deltaLabel =
                        '+${row.deltaPercent!.round()}% (Naik)';
                    deltaColor = AppColors.dangerRed;
                  }

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      border: i < rows.length - 1
                          ? const Border(
                              bottom: BorderSide(
                                color: AppColors.border,
                                width: 1,
                              ),
                            )
                          : null,
                    ),
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 210),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '#${row.rank}',
                                style: AppTypography.labelLg(),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Container(width: 8, height: 8, color: swatch),
                              const SizedBox(width: AppSpacing.xs),
                              Flexible(
                                child: Text(
                                  row.categoryName,
                                  style: AppTypography.bodySm(
                                    color: AppColors.primary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Wrap(
                          spacing: AppSpacing.md,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${row.percentageRounded}%',
                              style: AppTypography.labelLg(),
                            ),
                            Text(
                              CurrencyFormatter.formatIdr(row.amount),
                              style: AppTypography.bodySm(
                                color: AppColors.primary,
                              ),
                            ),
                            Text(
                              deltaLabel,
                              style: AppTypography.labelSm(color: deltaColor)
                                  .copyWith(fontWeight: FontWeight.w700),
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
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  'STATUS EFISIENSI: ${report.netSurplus >= 0 ? 'OPTIMAL' : 'DEFISIT'}',
                  style: AppTypography.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                Text(
                  '${report.transactionsInRange.length} TRANSAKSI PERIODE',
                  style: AppTypography.labelSm(color: AppColors.primary)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SubMetricCard extends StatelessWidget {
  const _SubMetricCard({
    required this.title,
    required this.value,
    this.valueColor = AppColors.primary,
    required this.footerLeft,
    required this.footerRight,
    this.footerRightColor = AppColors.primary,
    this.badge,
    this.trailing,
    this.backgroundColor = AppColors.surfaceLowest,
    this.borderRight = false,
    this.borderBottom = false,
  });

  final String title;
  final String value;
  final Color valueColor;
  final String footerLeft;
  final String footerRight;
  final Color footerRightColor;
  final String? badge;
  final Widget? trailing;
  final Color backgroundColor;
  final bool borderRight;
  final bool borderBottom;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(
          right: borderRight
              ? const BorderSide(color: AppColors.border, width: 1)
              : BorderSide.none,
          bottom: borderBottom
              ? const BorderSide(color: AppColors.border, width: 1)
              : BorderSide.none,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.xs),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(value, style: AppTypography.headlineMd(color: valueColor)),
              if (badge != null)
                BrutalistBadge(
                  label: badge!,
                  tone: BrutalistBadgeTone.danger,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  footerLeft,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySm(),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                footerRight,
                style: AppTypography.labelSm(color: footerRightColor)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTypography.labelSm(color: AppColors.onSurface)
              .copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _CashflowMiniStat extends StatelessWidget {
  const _CashflowMiniStat({
    required this.label,
    required this.value,
    required this.color,
    this.borderRight = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool borderRight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      decoration: BoxDecoration(
        border: borderRight
            ? const Border(
                right: BorderSide(color: AppColors.border, width: 1),
              )
            : null,
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.labelLg(color: color),
          ),
        ],
      ),
    );
  }
}

class _FeedbackBar extends StatelessWidget {
  const _FeedbackBar({
    required this.message,
    required this.color,
    required this.bgColor,
    required this.onClose,
  });

  final String message;
  final Color color;
  final Color bgColor;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(bottom: BorderSide(color: color, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(message, style: AppTypography.bodySm(color: color)),
          ),
          IconButton(
            onPressed: onClose,
            icon: Icon(Icons.close, size: 16, color: color),
          ),
        ],
      ),
    );
  }
}
