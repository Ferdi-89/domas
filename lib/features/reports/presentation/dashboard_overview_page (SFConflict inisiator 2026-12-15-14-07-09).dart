import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/period_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_badge.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_card.dart';
import '../../../core/widgets/brutalist_progress_bar.dart';
import '../../../core/widgets/mascot_widget.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../budgets/application/budgets_providers.dart';
import '../../budgets/domain/budget.dart';
import '../../split_bills/application/split_bills_providers.dart';
import '../../subscriptions/application/subscriptions_providers.dart';
import '../../subscriptions/domain/subscription.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../../transactions/presentation/widgets/transaction_drawer.dart';

/// Halaman Beranda Overview (`01_beranda_overview`) yang merangkum saldo kas,
/// arus kas bulanan, peringatan sistem real-time, transaksi terbaru, dan ringkasan budget.
class DashboardOverviewPage extends ConsumerStatefulWidget {
  const DashboardOverviewPage({super.key});

  @override
  ConsumerState<DashboardOverviewPage> createState() =>
      _DashboardOverviewPageState();
}

class _DashboardOverviewPageState extends ConsumerState<DashboardOverviewPage> {
  bool _hideBalance = false;
  int? _quickCategoryFilterId;

  @override
  Widget build(BuildContext context) {
    final accountsState = ref.watch(accountsControllerProvider);
    final txState = ref.watch(transactionsControllerProvider);
    final budgetSummary = ref.watch(budgetsPeriodSummaryProvider);
    final splitState = ref.watch(splitBillsControllerProvider);
    final subsState = ref.watch(subscriptionsControllerProvider);
    final dueSubscriptions = ref.watch(dueSubscriptionsAlertsProvider);
    final period = ref.watch(ledgerPeriodProvider);

    final accountsById = {
      for (final acc in accountsState.accounts) acc.id: acc,
    };
    final categoriesById = txState.categoriesById;
    final txSummary = txState.periodSummary;
    final alertEvaluations = budgetSummary.alertEvaluations;
    final lowBalanceAccounts = accountsState.summary.lowBalanceAccounts;

    final filteredTx = _quickCategoryFilterId == null
        ? txState.transactions
        : txState.transactions
            .where((t) => t.categoryId == _quickCategoryFilterId)
            .toList(growable: false);
    final latestTx = filteredTx.take(6).toList(growable: false);
    final latestSummary = TransactionCalculator.summarize(latestTx);

    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (alertEvaluations.isNotEmpty ||
              lowBalanceAccounts.isNotEmpty ||
              dueSubscriptions.isNotEmpty)
            _buildSystemAlertStrip(
              context,
              alertEvaluations: alertEvaluations,
              lowBalanceCount: lowBalanceAccounts.length,
              dueSubscriptions: dueSubscriptions,
              categoriesById: categoriesById,
            ),
          _buildHeroMetricStrip(
            context,
            width: width,
            accountsCount: accountsState.summary.activeCount,
            totalLiquidity: accountsState.summary.totalLiquidity,
            lowBalanceCount: lowBalanceAccounts.length,
            txSummary: txSummary,
            budgetSummary: budgetSummary,
            splitState: splitState,
            period: period,
          ),
          if (isDesktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 8,
                  child: Container(
                    decoration: const BoxDecoration(
                      border: Border(
                        right: BorderSide(color: AppColors.border, width: 1),
                      ),
                    ),
                    child: _buildRecentTransactionsSection(
                      context,
                      txState: txState,
                      latestTx: latestTx,
                      latestSummary: latestSummary,
                      categoriesById: categoriesById,
                      accountsById: accountsById,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildBudgetSummaryModule(
                        context,
                        budgetSummary: budgetSummary,
                        categoriesById: categoriesById,
                      ),
                      const Divider(height: 1),
                      _buildRecurringBillsSummaryModule(
                        context,
                        subsState: subsState,
                      ),
                    ],
                  ),
                ),
              ],
            )
          else ...[
            _buildRecentTransactionsSection(
              context,
              txState: txState,
              latestTx: latestTx,
              latestSummary: latestSummary,
              categoriesById: categoriesById,
              accountsById: accountsById,
            ),
            const Divider(height: 1),
            _buildBudgetSummaryModule(
              context,
              budgetSummary: budgetSummary,
              categoriesById: categoriesById,
            ),
            const Divider(height: 1),
            _buildRecurringBillsSummaryModule(
              context,
              subsState: subsState,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSystemAlertStrip(
    BuildContext context, {
    required List<BudgetEvaluation> alertEvaluations,
    required int lowBalanceCount,
    required List<EvaluatedSubscription> dueSubscriptions,
    required Map<int, TransactionCategory> categoriesById,
  }) {
    final hasOverbudget =
        alertEvaluations.any((e) => e.status == BudgetStatus.overbudget);
    final hasOverdueSub = dueSubscriptions
        .any((s) => s.alertLevel == SubscriptionAlertLevel.overdue);
    final accentColor = (hasOverbudget || hasOverdueSub)
        ? AppColors.dangerRed
        : AppColors.warningAmber;

    final parts = <String>[];
    if (alertEvaluations.isNotEmpty) {
      final top = alertEvaluations.first;
      final catName = categoriesById[top.budget.categoryId]?.name ?? 'Kategori';
      if (top.status == BudgetStatus.overbudget) {
        parts.add(
          'Budget $catName melewati batas (${top.percentageRounded}% • ${CurrencyFormatter.formatIdr(top.spentAmount)} / ${CurrencyFormatter.formatIdr(top.budget.limitAmount)})',
        );
      } else {
        parts.add(
          'Budget $catName mencapai ${top.percentageRounded}% (${CurrencyFormatter.formatIdr(top.spentAmount)} / ${CurrencyFormatter.formatIdr(top.budget.limitAmount)})',
        );
      }
      if (alertEvaluations.length > 1) {
        parts.add('${alertEvaluations.length - 1} kategori budget lain perlu perhatian');
      }
    }
    if (dueSubscriptions.isNotEmpty) {
      final topSub = dueSubscriptions.first;
      final dayLabel = topSub.daysUntilDue < 0
          ? 'terlambat ${topSub.daysUntilDue.abs()} hari'
          : (topSub.daysUntilDue == 0
              ? 'jatuh tempo hari ini'
              : 'jatuh tempo H-${topSub.daysUntilDue}');
      parts.add(
        'Tagihan "${topSub.subscription.serviceName}" $dayLabel (${CurrencyFormatter.formatIdr(topSub.subscription.amount)})',
      );
    }
    if (lowBalanceCount > 0) {
      parts.add('$lowBalanceCount akun kas di bawah ambang minimum');
    }

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: accentColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.warning_amber_sharp,
                          size: 16,
                          color: accentColor,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          'PERINGATAN SISTEM:',
                          style: AppTypography.labelSm(color: accentColor)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    Text(
                      parts.join(' • '),
                      style: AppTypography.bodySm(color: AppColors.onSurface),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const MascotWidget(
                          mascot: InisiatorMascot.peeking,
                          width: 36,
                          height: 22,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        InkWell(
                          onTap: () => context.go('/anggaran'),
                          child: Text(
                            'LIHAT DETAIL ->',
                            style: AppTypography.labelSm(color: AppColors.primary)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroMetricStrip(
    BuildContext context, {
    required double width,
    required int accountsCount,
    required double totalLiquidity,
    required int lowBalanceCount,
    required TransactionSummary txSummary,
    required BudgetsPeriodSummary budgetSummary,
    required SplitBillsState splitState,
    required LedgerPeriod period,
  }) {
    final columns = width >= AppSpacing.desktopBreakpoint
        ? 4
        : (width >= AppSpacing.tabletBreakpoint ? 2 : 1);

    final budgetPctText = budgetSummary.totalLimit > 0
        ? '${(budgetSummary.overallRatio * 100).round()}% dari batas pagu bulanan'
        : 'Belum ada budget pada ${DateFormatter.formatMonthYearUpper(period.year, period.month)}';

    final tiles = [
      _HeroMetricCard(
        title: 'SALDO KAS (AKTIF)',
        trailing: InkWell(
          onTap: () => setState(() => _hideBalance = !_hideBalance),
          child: Icon(
            _hideBalance
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 18,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        value: _hideBalance
            ? 'Rp ••••••••'
            : CurrencyFormatter.formatIdr(totalLiquidity),
        valueColor: AppColors.primary,
        footerLeft: '$accountsCount Rekening Terkoneksi',
        footerRight: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              color: lowBalanceCount > 0
                  ? AppColors.warningAmber
                  : AppColors.safeGreen,
            ),
            const SizedBox(width: 4),
            Text(
              lowBalanceCount > 0 ? 'WASPADA' : 'NORMAL',
              style: AppTypography.labelSm(color: AppColors.primary)
                  .copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      _HeroMetricCard(
        title: 'PEMASUKAN BULAN INI',
        trailing: Text(
          DateFormatter.formatMonthYearUpper(period.year, period.month),
          style: AppTypography.labelSm(color: AppColors.safeGreen)
              .copyWith(fontWeight: FontWeight.w700),
        ),
        value: CurrencyFormatter.formatIdr(
          txSummary.totalIncome,
          showSign: true,
        ),
        valueColor: AppColors.safeGreen,
        footerLeft: 'Akumulasi mutasi masuk',
      ),
      _HeroMetricCard(
        title: 'PENGELUARAN BULAN INI',
        trailing: Text(
          '${txSummary.count} ENTRI',
          style: AppTypography.labelSm(color: AppColors.dangerRed)
              .copyWith(fontWeight: FontWeight.w700),
        ),
        value: CurrencyFormatter.formatIdr(-txSummary.totalExpense),
        valueColor: AppColors.dangerRed,
        footerLeft: budgetPctText,
      ),
      _HeroMetricCard(
        title: 'PIUTANG PATUNGAN',
        backgroundColor: AppColors.surface,
        trailing: BrutalistBadge(
          label: splitState.unpaidDebtorsCount > 0
              ? '${splitState.unpaidDebtorsCount} DEBTOR'
              : 'LUNAS',
          tone: splitState.unpaidDebtorsCount > 0
              ? BrutalistBadgeTone.danger
              : BrutalistBadgeTone.safe,
          compact: true,
        ),
        value: CurrencyFormatter.formatIdr(splitState.totalUnpaidReceivable),
        valueColor: splitState.totalUnpaidReceivable > 0
            ? AppColors.dangerRed
            : AppColors.primary,
        footerLeft: '${splitState.activeBillsCount} acara patungan aktif',
        footerRight: InkWell(
          onTap: () => context.go('/split-bill'),
          child: Text(
            'Tagih ->',
            style: AppTypography.labelLg(),
          ),
        ),
        cornerMascot: const MascotWidget(
          mascot: InisiatorMascot.pegangKoin,
          width: 48,
          height: 28,
        ),
      ),
    ];

    if (columns == 1) {
      return Column(
        children: tiles
            .map(
              (t) => Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: AppColors.border, width: 1),
                  ),
                ),
                child: t,
              ),
            )
            .toList(growable: false),
      );
    }

    if (columns == 2) {
      return Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tiles[0]),
                  const VerticalDivider(width: 1),
                  Expanded(child: tiles[1]),
                ],
              ),
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tiles[2]),
                  const VerticalDivider(width: 1),
                  Expanded(child: tiles[3]),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: tiles[0]),
            const VerticalDivider(width: 1),
            Expanded(child: tiles[1]),
            const VerticalDivider(width: 1),
            Expanded(child: tiles[2]),
            const VerticalDivider(width: 1),
            Expanded(child: tiles[3]),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentTransactionsSection(
    BuildContext context, {
    required TransactionsState txState,
    required List<LedgerTransaction> latestTx,
    required TransactionSummary latestSummary,
    required Map<int, TransactionCategory> categoriesById,
    required Map<int, dynamic> accountsById,
  }) {
    final quickCategories = txState.categories.take(4).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          decoration: const BoxDecoration(
            color: AppColors.surfaceLowest,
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
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('TRANSAKSI TERBARU', style: AppTypography.headlineSm()),
                  BrutalistBadge(
                    label: '${txState.transactions.length} TOTAL ENTRI',
                    compact: true,
                  ),
                ],
              ),
              InkWell(
                onTap: () => context.go('/transaksi'),
                child: Text(
                  'LIHAT SEMUA TRANSAKSI ->',
                  style: AppTypography.labelSm(color: AppColors.primary)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xs,
          ),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 1),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Text(
                  'FILTER KELOMPOK: ',
                  style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(width: AppSpacing.xs),
                _QuickChip(
                  label: 'SEMUA',
                  selected: _quickCategoryFilterId == null,
                  onTap: () => setState(() => _quickCategoryFilterId = null),
                ),
                ...quickCategories.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.xs),
                    child: _QuickChip(
                      label: cat.name.toUpperCase(),
                      selected: _quickCategoryFilterId == cat.id,
                      onTap: () => setState(
                        () => _quickCategoryFilterId = cat.id,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (latestTx.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: BrutalistCard(
              backgroundColor: AppColors.surface,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  const MascotWidget(
                    mascot: InisiatorMascot.tidur,
                    width: 72,
                    height: 44,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Belum ada transaksi pada periode ini',
                    style: AppTypography.headlineSm(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BrutalistButton(
                    label: '+ CATAT TRANSAKSI',
                    compact: true,
                    onPressed: () => showTransactionDrawer(context),
                  ),
                ],
              ),
            ),
          )
        else ...[
          ...latestTx.map((tx) {
            final category = categoriesById[tx.categoryId];
            final account =
                tx.accountId != null ? accountsById[tx.accountId!] : null;
            final isIncome = tx.type == TransactionType.income;
            final signedAmount = isIncome ? tx.amount : -tx.amount;

            return Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: 12,
              ),
              decoration: const BoxDecoration(
                color: AppColors.surfaceLowest,
                border: Border(
                  bottom: BorderSide(color: AppColors.border, width: 1),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(
                      DateFormatter.formatShort(tx.transactionDate),
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (tx.description ?? '').trim().isNotEmpty
                              ? tx.description!
                              : (category?.name ?? 'Transaksi'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMd(color: AppColors.primary),
                        ),
                        Text(
                          '${category?.name ?? '-'} • ${account?.name ?? 'Manual'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSm(
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    CurrencyFormatter.formatIdr(signedAmount, showSign: true),
                    style: AppTypography.labelLg(
                      color:
                          isIncome ? AppColors.safeGreen : AppColors.dangerRed,
                    ),
                  ),
                ],
              ),
            );
          }),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            color: AppColors.surface,
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [
                Text(
                  'MENAMPILKAN ${latestTx.length} DARI ${txState.transactions.length} BARIS',
                  style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
                ),
                Text(
                  'DEBIT: ${CurrencyFormatter.formatIdr(-latestSummary.totalExpense)}',
                  style: AppTypography.labelSm(color: AppColors.dangerRed)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  'KREDIT: ${CurrencyFormatter.formatIdr(latestSummary.totalIncome, showSign: true)}',
                  style: AppTypography.labelSm(color: AppColors.safeGreen)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBudgetSummaryModule(
    BuildContext context, {
    required BudgetsPeriodSummary budgetSummary,
    required Map<int, TransactionCategory> categoriesById,
  }) {
    final topBudgets = budgetSummary.evaluations.take(3).toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      color: AppColors.surfaceLowest,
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.pie_chart_outline,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          'RINGKASAN BUDGET',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.headlineSm(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                InkWell(
                  onTap: () => context.go('/anggaran'),
                  child: Text(
                    'Kelola ->',
                    style: AppTypography.labelSm(color: AppColors.primary)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (topBudgets.isEmpty)
            Text(
              'Belum ada alokasi budget di periode ini. Klik Kelola -> untuk membuat batas anggaran.',
              style: AppTypography.bodySm(),
            )
          else ...[
            ...topBudgets.map((eval) {
              final catName = categoriesById[eval.budget.categoryId]?.name ??
                  'Kategori #${eval.budget.categoryId}';
              final BrutalistBadgeTone tone;
              switch (eval.status) {
                case BudgetStatus.safe:
                  tone = BrutalistBadgeTone.safe;
                case BudgetStatus.warning:
                  tone = BrutalistBadgeTone.warning;
                case BudgetStatus.overbudget:
                  tone = BrutalistBadgeTone.danger;
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            catName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyMd(
                              color: AppColors.primary,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        BrutalistBadge(
                          label: '${eval.status.label} (${eval.percentageRounded}%)',
                          tone: tone,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '${CurrencyFormatter.formatIdr(eval.spentAmount)} / ${CurrencyFormatter.formatIdr(eval.budget.limitAmount)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          eval.remainingAmount >= 0
                              ? 'Sisa ${CurrencyFormatter.formatIdr(eval.remainingAmount)}'
                              : CurrencyFormatter.formatIdr(
                                  eval.remainingAmount,
                                ),
                          style: AppTypography.labelSm(
                            color: eval.remainingAmount >= 0
                                ? AppColors.onSurface
                                : AppColors.dangerRed,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    BrutalistProgressBar(ratio: eval.ratio),
                  ],
                ),
              );
            }),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'Pagu Keseluruhan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    '${CurrencyFormatter.formatIdr(budgetSummary.totalSpent)} / ${CurrencyFormatter.formatIdr(budgetSummary.totalLimit)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: AppTypography.labelSm(color: AppColors.primary)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecurringBillsSummaryModule(
    BuildContext context, {
    required SubscriptionsState subsState,
  }) {
    final activeSubs = subsState.subscriptions
        .where((s) => s.isActive)
        .take(3)
        .toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      color: AppColors.surfaceLowest,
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_repeat_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          'TAGIHAN BERKALA',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.headlineSm(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                InkWell(
                  onTap: () => context.go('/langganan'),
                  child: Text(
                    'Kelola ->',
                    style: AppTypography.labelSm(color: AppColors.primary)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (activeSubs.isEmpty)
            BrutalistCard(
              backgroundColor: AppColors.surface,
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  const MascotWidget(
                    mascot: InisiatorMascot.tidur,
                    width: 52,
                    height: 32,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Belum ada langganan rutin aktif. Tambahkan WiFi kos atau tagihan bulanan untuk pengingat H-3.',
                      style: AppTypography.bodySm(),
                    ),
                  ),
                ],
              ),
            )
          else
            ...activeSubs.map((sub) {
              final eval = SubscriptionStatusEvaluator.evaluate(sub);
              final isDue = eval.needsAttention;
              final badgeLabel = eval.alertLevel ==
                      SubscriptionAlertLevel.overdue
                  ? 'TERLAMBAT'
                  : (isDue
                      ? 'H-${eval.daysUntilDue}'
                      : '${eval.daysUntilDue}H');
              final badgeTone = eval.alertLevel == SubscriptionAlertLevel.overdue
                  ? BrutalistBadgeTone.danger
                  : (isDue
                      ? BrutalistBadgeTone.warning
                      : BrutalistBadgeTone.neutral);

              return Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: isDue ? AppColors.surfaceLow : AppColors.surfaceLowest,
                  border: Border.all(
                    color: isDue ? AppColors.warningAmber : AppColors.border,
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sub.serviceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelLg(),
                          ),
                          Text(
                            DateFormatter.formatShort(sub.nextDueDate),
                            style: AppTypography.labelSm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          CurrencyFormatter.formatIdr(sub.amount),
                          style: AppTypography.labelLg(),
                        ),
                        const SizedBox(height: 2),
                        BrutalistBadge(
                          label: badgeLabel,
                          tone: badgeTone,
                          compact: true,
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _HeroMetricCard extends StatelessWidget {
  const _HeroMetricCard({
    required this.title,
    required this.value,
    required this.valueColor,
    required this.footerLeft,
    this.trailing,
    this.footerRight,
    this.backgroundColor = AppColors.surfaceLowest,
    this.cornerMascot,
  });

  final String title;
  final String value;
  final Color valueColor;
  final String footerLeft;
  final Widget? trailing;
  final Widget? footerRight;
  final Color backgroundColor;
  final Widget? cornerMascot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      color: backgroundColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSm(color: AppColors.onSurfaceVariant)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.xs),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headlineLg(color: valueColor)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (cornerMascot != null) ...[
                const SizedBox(width: AppSpacing.xs),
                cornerMascot!,
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  footerLeft,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              if (footerRight != null) ...[
                const SizedBox(width: AppSpacing.xs),
                footerRight!,
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        color: selected ? AppColors.primary : AppColors.surfaceContainer,
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: AppTypography.labelSm(
            color: selected ? AppColors.onPrimary : AppColors.onSurface,
          ).copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
