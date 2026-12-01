import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../../shopping_lists/presentation/shopping_list_form_dialog.dart';
import '../../shopping_lists/presentation/shopping_list_panel.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../application/budgets_providers.dart';
import '../domain/budget.dart';
import 'budget_form_dialog.dart';

/// Halaman Anggaran & Daftar Belanja (`03_anggaran_belanja`, `UC-09` - `UC-20`).
class AnggaranBelanjaPage extends ConsumerWidget {
  const AnggaranBelanjaPage({
    super.key,
    this.shoppingListPanel,
    this.onAddShoppingList,
  });

  /// Slot panel Daftar Belanja di sisi kanan (diisi penuh pada Bagian 5).
  final Widget? shoppingListPanel;
  final VoidCallback? onAddShoppingList;

  Future<void> _openBudgetDialog(
    BuildContext context,
    WidgetRef ref, {
    Budget? existing,
  }) async {
    final txState = ref.read(transactionsControllerProvider);
    final budgetsState = ref.read(budgetsControllerProvider);
    final expenseCategories = txState.categoriesForType(TransactionType.expense);

    if (expenseCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum ada kategori pengeluaran yang tersedia.'),
        ),
      );
      return;
    }

    final existingIds = budgetsState.budgets.map((b) => b.categoryId).toSet();
    final result = await showDialog<BudgetFormData>(
      context: context,
      builder: (_) => BudgetFormDialog(
        expenseCategories: expenseCategories,
        existing: existing,
        alreadyBudgetedCategoryIds: existingIds,
      ),
    );

    if (result == null) return;
    await ref.read(budgetsControllerProvider.notifier).saveBudget(
          editingId: existing?.id,
          categoryId: result.categoryId,
          limitAmount: result.limitAmount,
        );
  }

  Future<void> _confirmDeleteBudget(
    BuildContext context,
    WidgetRef ref,
    BudgetEvaluation evaluation,
    String categoryName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('HAPUS BUDGET?', style: AppTypography.headlineSm()),
        content: Text(
          'Hapus plafon anggaran "$categoryName" (${CurrencyFormatter.formatIdr(evaluation.budget.limitAmount)})?',
          style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
        ),
        actions: [
          BrutalistButton(
            label: 'BATAL',
            variant: BrutalistButtonVariant.secondary,
            compact: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          BrutalistButton(
            label: 'HAPUS',
            variant: BrutalistButtonVariant.danger,
            compact: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(budgetsControllerProvider.notifier)
          .deleteBudget(evaluation.budget.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgetsState = ref.watch(budgetsControllerProvider);
    final summary = ref.watch(budgetsPeriodSummaryProvider);
    final categoriesById = ref.watch(
      transactionsControllerProvider.select((s) => s.categoriesById),
    );
    final period = ref.watch(ledgerPeriodProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;

    final filteredEvals = budgetsState.categoryFilterId == null
        ? summary.evaluations
        : summary.evaluations
            .where((e) => e.budget.categoryId == budgetsState.categoryFilterId)
            .toList(growable: false);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSubHeader(context, ref, period, summary, width),
          if (budgetsState.errorMessage != null)
            _BannerMessage(
              message: budgetsState.errorMessage!,
              color: AppColors.dangerRed,
              bgColor: AppColors.dangerRedTint,
            ),
          if (budgetsState.infoMessage != null)
            _BannerMessage(
              message: budgetsState.infoMessage!,
              color: AppColors.safeGreen,
              bgColor: AppColors.safeGreenTint,
            ),
          if (isDesktop)
            Stack(
              children: [
                const Positioned.fill(
                  child: Center(
                    child: SizedBox(
                      width: 1,
                      height: double.infinity,
                      child: ColoredBox(color: AppColors.border),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildBudgetColumn(
                        context,
                        ref,
                        budgetsState,
                        filteredEvals,
                        categoriesById,
                      ),
                    ),
                    Expanded(
                      child: shoppingListPanel ?? const ShoppingListPanel(),
                    ),
                  ],
                ),
              ],
            )
          else ...[
            _buildBudgetColumn(
              context,
              ref,
              budgetsState,
              filteredEvals,
              categoriesById,
            ),
            const Divider(),
            shoppingListPanel ?? const ShoppingListPanel(),
          ],
        ],
      ),
    );
  }

  Widget _buildSubHeader(
    BuildContext context,
    WidgetRef ref,
    LedgerPeriod period,
    BudgetsPeriodSummary summary,
    double width,
  ) {
    final usedPct = (summary.overallRatio * 100).clamp(0.0, 999.0);
    final remainingPct =
        summary.totalLimit > 0 ? ((1 - summary.overallRatio) * 100) : 0.0;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          'MODUL // KONTROL ANGGARAN & INVENTARIS (${DateFormatter.formatMonthYearUpper(period.year, period.month)})',
                          style: AppTypography.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'ANGGARAN & DAFTAR BELANJA',
                    style: AppTypography.headlineLg(),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Sinkronisasi otomatis antara rencana belanja dan batas pengeluaran bulanan mahasiswa.',
                    style: AppTypography.bodySm(),
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  BrutalistButton(
                    label: '+ Tambah Daftar Belanja',
                    variant: BrutalistButtonVariant.secondary,
                    compact: true,
                    onPressed: onAddShoppingList ??
                        () => showShoppingListFormDialog(context, ref),
                  ),
                  BrutalistButton(
                    label: '+ Buat Budget Baru',
                    compact: true,
                    onPressed: () => _openBudgetDialog(context, ref),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          _buildSummaryMetricsGrid(
            summary: summary,
            usedPct: usedPct,
            remainingPct: remainingPct,
            period: period,
            width: width,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryMetricsGrid({
    required BudgetsPeriodSummary summary,
    required double usedPct,
    required double remainingPct,
    required LedgerPeriod period,
    required double width,
  }) {
    final usedColor = summary.overallRatio >= 1.0
        ? AppColors.dangerRed
        : (summary.overallRatio >= 0.8
            ? AppColors.warningAmber
            : AppColors.primary);

    final tiles = [
      _BudgetMetricCell(
        label: 'TOTAL BUDGET BULAN INI',
        tag: '${summary.evaluations.length} KATEGORI',
        value: CurrencyFormatter.formatIdr(summary.totalLimit),
        subtitle:
            'Plafon alokasi ${summary.evaluations.length} kategori aktif',
      ),
      _BudgetMetricCell(
        label: 'TOTAL TERPAKAI',
        tag: '${usedPct.toStringAsFixed(1)}%',
        tagColor: usedColor,
        value: CurrencyFormatter.formatIdr(summary.totalSpent),
        valueColor: usedColor,
        subtitle: 'Terpakai dari total batas maksimum',
      ),
      _BudgetMetricCell(
        label: summary.totalRemaining >= 0
            ? 'SISA BUDGET TERSEDIA'
            : 'DEFISIT ANGGARAN',
        tag: '${remainingPct.toStringAsFixed(1)}%',
        tagColor: summary.totalRemaining >= 0
            ? AppColors.safeGreen
            : AppColors.dangerRed,
        value: CurrencyFormatter.formatIdr(summary.totalRemaining),
        valueColor: summary.totalRemaining >= 0
            ? AppColors.primary
            : AppColors.dangerRed,
        subtitle:
            'Periode ${DateFormatter.formatMonthRangeUpper(period.year, period.month)}',
        trailingMascot: const MascotWidget(
          mascot: InisiatorMascot.tidur,
          width: 48,
          height: 28,
        ),
      ),
    ];

    if (width < AppSpacing.tabletBreakpoint) {
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border, width: 1),
        ),
        child: Column(
          children: [
            tiles[0],
            const Divider(height: 1),
            tiles[1],
            const Divider(height: 1),
            tiles[2],
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border, width: 1),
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
          ],
        ),
      ),
    );
  }

  Widget _buildBudgetColumn(
    BuildContext context,
    WidgetRef ref,
    BudgetsState state,
    List<BudgetEvaluation> evaluations,
    Map<int, TransactionCategory> categoriesById,
  ) {
    final budgetedCategoryIds = state.budgets.map((b) => b.categoryId).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 1),
            ),
          ),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.pie_chart_outline,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      'STATUS ANGGARAN AKTIF',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headlineSm(),
                    ),
                  ),
                ],
              ),
              SizedBox(
                width: 190,
                child: DropdownButtonFormField<int?>(
                  initialValue: state.categoryFilterId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Semua Kategori'),
                    ),
                    ...budgetedCategoryIds.map((catId) {
                      final name =
                          categoriesById[catId]?.name ?? 'Kategori #$catId';
                      return DropdownMenuItem<int?>(
                        value: catId,
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: (value) => ref
                      .read(budgetsControllerProvider.notifier)
                      .setCategoryFilter(value),
                ),
              ),
            ],
          ),
        ),
        if (state.isLoading && evaluations.isEmpty)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (evaluations.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: BrutalistCard(
              backgroundColor: AppColors.surface,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  const MascotWidget(
                    mascot: InisiatorMascot.pegangKoin,
                    width: 56,
                    height: 56,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Belum ada budget untuk periode ini',
                    style: AppTypography.headlineSm(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Tetapkan batas anggaran per kategori agar sistem memberi peringatan saat mencapai 80% dan 100%.',
                    style: AppTypography.bodySm(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BrutalistButton(
                    label: '+ Buat Budget Pertama',
                    compact: true,
                    onPressed: () => _openBudgetDialog(context, ref),
                  ),
                ],
              ),
            ),
          )
        else
          ...evaluations.map((evaluation) {
            final categoryName =
                categoriesById[evaluation.budget.categoryId]?.name ??
                    'Kategori #${evaluation.budget.categoryId}';

            final BrutalistBadgeTone tone;
            final Color highlightColor;
            final Color rowBackground;

            switch (evaluation.status) {
              case BudgetStatus.safe:
                tone = BrutalistBadgeTone.safe;
                highlightColor = AppColors.safeGreen;
                rowBackground = AppColors.surfaceLowest;
              case BudgetStatus.warning:
                tone = BrutalistBadgeTone.warning;
                highlightColor = AppColors.warningAmber;
                rowBackground = AppColors.surfaceLowest;
              case BudgetStatus.overbudget:
                tone = BrutalistBadgeTone.danger;
                highlightColor = AppColors.dangerRed;
                rowBackground = AppColors.dangerRedTint;
            }

            return Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: rowBackground,
                border: const Border(
                  bottom: BorderSide(color: AppColors.border, width: 1),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          categoryName,
                          style: AppTypography.headlineSm(),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      BrutalistBadge(
                        label: evaluation.status.label,
                        tone: tone,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        '${CurrencyFormatter.formatIdr(evaluation.spentAmount)} / ${CurrencyFormatter.formatIdr(evaluation.budget.limitAmount)} (${evaluation.percentageRounded}% terpakai)',
                        style: AppTypography.labelSm(color: highlightColor)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        evaluation.remainingAmount >= 0
                            ? 'Sisa ${CurrencyFormatter.formatIdr(evaluation.remainingAmount)}'
                            : 'Defisit ${CurrencyFormatter.formatIdr(evaluation.remainingAmount)}',
                        style: AppTypography.labelSm(
                          color: evaluation.remainingAmount >= 0
                              ? AppColors.onSurfaceVariant
                              : AppColors.dangerRed,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  BrutalistProgressBar(ratio: evaluation.ratio),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      InkWell(
                        onTap: () => _openBudgetDialog(
                          context,
                          ref,
                          existing: evaluation.budget,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Text(
                            'UBAH',
                            style: AppTypography.labelSm(
                              color: AppColors.primary,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _confirmDeleteBudget(
                          context,
                          ref,
                          evaluation,
                          categoryName,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Text(
                            'HAPUS',
                            style: AppTypography.labelSm(
                              color: AppColors.dangerRed,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _BudgetMetricCell extends StatelessWidget {
  const _BudgetMetricCell({
    required this.label,
    required this.tag,
    required this.value,
    required this.subtitle,
    this.tagColor = AppColors.onSurfaceVariant,
    this.valueColor = AppColors.primary,
    this.trailingMascot,
  });

  final String label;
  final String tag;
  final String value;
  final String subtitle;
  final Color tagColor;
  final Color valueColor;
  final Widget? trailingMascot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                tag,
                style: AppTypography.labelSm(color: tagColor)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: AppTypography.headlineLg(color: valueColor)
                .copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySm(),
                ),
              ),
              if (trailingMascot != null) ...[
                const SizedBox(width: AppSpacing.xs),
                trailingMascot!,
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _BannerMessage extends StatelessWidget {
  const _BannerMessage({
    required this.message,
    required this.color,
    required this.bgColor,
  });

  final String message;
  final Color color;
  final Color bgColor;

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
      child: Text(message, style: AppTypography.bodySm(color: color)),
    );
  }
}
