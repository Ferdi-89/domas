import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/period_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/ledger_visuals.dart';
import '../../../core/utils/formatters.dart';
import '../../shopping_lists/presentation/shopping_list_form_dialog.dart';
import '../../shopping_lists/presentation/shopping_list_panel.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../application/budgets_providers.dart';
import '../domain/budget.dart';
import 'budget_detail_drawer.dart';
import 'budget_form_dialog.dart';

/// Halaman Anggaran & Daftar Belanja DOMAS mengikuti Google Stitch (`anggaran.html`).
class AnggaranBelanjaPage extends ConsumerWidget {
  const AnggaranBelanjaPage({
    super.key,
    this.shoppingListPanel,
    this.onAddShoppingList,
  });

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

    final existingIds = budgetsState.budgets
        .where((b) => b.categoryId != null)
        .map((b) => b.categoryId!)
        .toSet();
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
          name: result.name,
          categoryId: result.categoryId,
          limitAmount: result.limitAmount,
        );
  }

  Future<bool> _confirmDeleteBudget(
    BuildContext context,
    WidgetRef ref,
    BudgetEvaluation evaluation,
    String budgetName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus Anggaran?', style: AppTypography.headlineSm()),
        content: Text(
          'Hapus plafon anggaran "$budgetName" (${CurrencyFormatter.formatIdr(evaluation.budget.limitAmount)})? Transaksi yang sudah tercatat tidak akan ikut terhapus.',
          style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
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
      return ref
          .read(budgetsControllerProvider.notifier)
          .deleteBudget(evaluation.budget.id);
    }
    return false;
  }

  void _openBudgetDetail(
    BuildContext context,
    WidgetRef ref,
    BudgetEvaluation evaluation,
  ) {
    showBudgetDetailDrawer(
      context,
      budgetId: evaluation.budget.id,
      onEditBudget: (existing) => _openBudgetDialog(
        context,
        ref,
        existing: existing,
      ),
      onDeleteBudget: (eval, name) => _confirmDeleteBudget(
        context,
        ref,
        eval,
        name,
      ),
    );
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
    final isTabletOrDesktop = width >= AppSpacing.tabletBreakpoint;

    final budgetedCategoryIds = budgetsState.budgets
        .where((b) => b.categoryId != null)
        .map((b) => b.categoryId!)
        .toSet();
    final effectiveCategoryFilterId =
        budgetedCategoryIds.contains(budgetsState.categoryFilterId)
            ? budgetsState.categoryFilterId
            : null;

    final filteredEvals = effectiveCategoryFilterId == null
        ? summary.evaluations
        : summary.evaluations
            .where((e) => e.budget.categoryId == effectiveCategoryFilterId)
            .toList(growable: false);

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
              if (budgetsState.errorMessage != null) ...[
                _FeedbackBanner(
                  message: budgetsState.errorMessage!,
                  isError: true,
                  onDismiss: () => ref
                      .read(budgetsControllerProvider.notifier)
                      .clearMessages(),
                ),
                const SizedBox(height: 16),
              ] else if (budgetsState.infoMessage != null) ...[
                _FeedbackBanner(
                  message: budgetsState.infoMessage!,
                  isError: false,
                  onDismiss: () => ref
                      .read(budgetsControllerProvider.notifier)
                      .clearMessages(),
                ),
                const SizedBox(height: 16),
              ],

              // 1. Kartu Ringkasan Anggaran Bulanan
              _BudgetSummaryCard(
                period: period,
                summary: summary,
                isMobileText: !isDesktop,
                onAddBudget: () => _openBudgetDialog(context, ref),
                onAddShoppingList: onAddShoppingList ??
                    () => showShoppingListFormDialog(context, ref),
              ),
              const SizedBox(height: 24),

              // 2. Konten Utama: Anggaran per Kategori + Daftar Belanja
              if (isDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 7,
                      child: _buildCategoryBudgetsSection(
                        context: context,
                        ref: ref,
                        state: budgetsState,
                        evaluations: filteredEvals,
                        categoriesById: categoriesById,
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      flex: 5,
                      child: shoppingListPanel ?? const ShoppingListPanel(),
                    ),
                  ],
                )
              else ...[
                _buildCategoryBudgetsSection(
                  context: context,
                  ref: ref,
                  state: budgetsState,
                  evaluations: filteredEvals,
                  categoriesById: categoriesById,
                ),
                const SizedBox(height: 24),
                shoppingListPanel ?? const ShoppingListPanel(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryBudgetsSection({
    required BuildContext context,
    required WidgetRef ref,
    required BudgetsState state,
    required List<BudgetEvaluation> evaluations,
    required Map<int, TransactionCategory> categoriesById,
  }) {
    final budgetedCategoryIds = state.budgets
        .where((b) => b.categoryId != null)
        .map((b) => b.categoryId!)
        .toSet()
        .toList();
    final effectiveCategoryFilterId =
        budgetedCategoryIds.contains(state.categoryFilterId)
            ? state.categoryFilterId
            : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Anggaran per Kategori', style: AppTypography.titleMd()),
            if (budgetedCategoryIds.isNotEmpty)
              SizedBox(
                width: 196,
                child: DropdownButtonFormField<int?>(
                  key: ValueKey<int?>(effectiveCategoryFilterId),
                  initialValue: effectiveCategoryFilterId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    isDense: true,
                    fillColor: AppColors.surfaceLowest,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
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
        const SizedBox(height: 16),
        if (state.isLoading && evaluations.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (evaluations.isEmpty)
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
                    color: AppColors.tintYellow,
                    borderRadius: AppBorders.cardRadius,
                  ),
                  child: const Icon(
                    Icons.pie_chart_outline,
                    size: 26,
                    color: AppColors.onTintYellow,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Belum ada anggaran untuk periode ini',
                  style: AppTypography.headlineSm(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Tetapkan batas anggaran per kategori agar sistem memberi pengingat saat mencapai 80% dan 100%.',
                  style: AppTypography.bodyMd(
                    color: AppColors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => _openBudgetDialog(context, ref),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Buat Anggaran Pertama'),
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 560;
              final isCompactMobile =
                  MediaQuery.sizeOf(context).width < AppSpacing.tabletBreakpoint;
              if (!twoCols) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < evaluations.length; i++) ...[
                      () {
                        final eval = evaluations[i];
                        final budgetName =
                            eval.budget.displayName(categoriesById);
                        final catName = eval.budget.categoryId != null
                            ? categoriesById[eval.budget.categoryId!]?.name
                            : null;
                        return _BudgetCategoryCard(
                          evaluation: eval,
                          budgetName: budgetName,
                          categoryName: catName,
                          fallbackIndex: i,
                          isCompactMobile: isCompactMobile,
                          onTap: () => _openBudgetDetail(context, ref, eval),
                          onEdit: () => _openBudgetDialog(
                            context,
                            ref,
                            existing: eval.budget,
                          ),
                          onDelete: () => _confirmDeleteBudget(
                            context,
                            ref,
                            eval,
                            budgetName,
                          ),
                        );
                      }(),
                      if (i != evaluations.length - 1)
                        SizedBox(height: isCompactMobile ? 12 : 16),
                    ],
                  ],
                );
              }

              final itemWidth = (constraints.maxWidth - 16) / 2;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (var i = 0; i < evaluations.length; i++)
                    () {
                      final eval = evaluations[i];
                      final budgetName =
                          eval.budget.displayName(categoriesById);
                      final catName = eval.budget.categoryId != null
                          ? categoriesById[eval.budget.categoryId!]?.name
                          : null;
                      return SizedBox(
                        width: itemWidth,
                        child: _BudgetCategoryCard(
                          evaluation: eval,
                          budgetName: budgetName,
                          categoryName: catName,
                          fallbackIndex: i,
                          onTap: () => _openBudgetDetail(context, ref, eval),
                          onEdit: () => _openBudgetDialog(
                            context,
                            ref,
                            existing: eval.budget,
                          ),
                          onDelete: () => _confirmDeleteBudget(
                            context,
                            ref,
                            eval,
                            budgetName,
                          ),
                        ),
                      );
                    }(),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _BudgetSummaryCard extends StatelessWidget {
  const _BudgetSummaryCard({
    required this.period,
    required this.summary,
    required this.isMobileText,
    required this.onAddBudget,
    required this.onAddShoppingList,
  });

  final LedgerPeriod period;
  final BudgetsPeriodSummary summary;
  final bool isMobileText;
  final VoidCallback onAddBudget;
  final VoidCallback onAddShoppingList;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final stackActions = width < 680;
    final isCompactMobile = width < AppSpacing.tabletBreakpoint;
    final ratio = summary.overallRatio.clamp(0.0, 1.0);
    final pct = (summary.overallRatio * 100).round();
    final progressColor = summary.overallRatio >= 1.0
        ? AppColors.googleRed
        : (summary.overallRatio >= 0.8
            ? AppColors.googleYellow
            : AppColors.googleGreen);

    final periodLabel = DateFormatter.formatMonthYearShort(
      period.year,
      period.month,
    );

    final statsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Ringkasan Anggaran $periodLabel',
              style: AppTypography.labelLg(color: AppColors.onTintBlue),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: BorderRadius.circular(9999),
              ),
              child: Text(
                '${summary.evaluations.length} Anggaran',
                style: AppTypography.labelMd(color: AppColors.onTintBlue),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            CurrencyFormatter.formatIdr(summary.totalLimit),
            style: isMobileText
                ? AppTypography.displayLgMobile()
                : AppTypography.displayLg(),
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(9999),
          child: Container(
            height: 8,
            width: double.infinity,
            color: AppColors.surfaceLowest,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: ratio,
                child: Container(
                  decoration: BoxDecoration(
                    color: progressColor,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            Text(
              'Terpakai ${CurrencyFormatter.formatIdr(summary.totalSpent)} ($pct%)',
              style: AppTypography.bodySm(color: AppColors.onSurface),
            ),
            Text(
              summary.totalRemaining >= 0
                  ? 'Sisa ${CurrencyFormatter.formatIdr(summary.totalRemaining)}'
                  : 'Lebih ${CurrencyFormatter.formatIdr(summary.totalRemaining.abs())}',
              style: AppTypography.labelMd(
                color: summary.totalRemaining >= 0
                    ? AppColors.onTintGreen
                    : AppColors.onTintRed,
              ),
            ),
          ],
        ),
      ],
    );

    final listBtn = OutlinedButton.icon(
      onPressed: onAddShoppingList,
      icon: const Icon(Icons.playlist_add, size: 18),
      label: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('Daftar Belanja', maxLines: 1, softWrap: false),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.surfaceLowest,
        minimumSize: Size(0, isCompactMobile ? 42 : AppSpacing.buttonMinHeight),
        padding: EdgeInsets.symmetric(
          horizontal: isCompactMobile ? 10 : 16,
          vertical: isCompactMobile ? 10 : 12,
        ),
      ),
    );

    final addBudgetBtn = FilledButton.icon(
      onPressed: onAddBudget,
      icon: const Icon(Icons.add, size: 18),
      label: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('Buat Anggaran', maxLines: 1, softWrap: false),
      ),
      style: FilledButton.styleFrom(
        minimumSize: Size(0, isCompactMobile ? 42 : AppSpacing.buttonMinHeight),
        padding: EdgeInsets.symmetric(
          horizontal: isCompactMobile ? 10 : 16,
          vertical: isCompactMobile ? 10 : 12,
        ),
      ),
    );

    return Container(
      padding: EdgeInsets.all(isCompactMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: AppColors.tintBlue,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.googleBlue),
      ),
      child: stackActions
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                statsSection,
                SizedBox(height: isCompactMobile ? 16 : 20),
                Row(
                  children: [
                    Expanded(child: listBtn),
                    const SizedBox(width: 8),
                    Expanded(child: addBudgetBtn),
                  ],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: statsSection),
                const SizedBox(width: 24),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [listBtn, addBudgetBtn],
                ),
              ],
            ),
    );
  }
}

class _BudgetCategoryCard extends StatelessWidget {
  const _BudgetCategoryCard({
    required this.evaluation,
    required this.budgetName,
    this.categoryName,
    required this.fallbackIndex,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    this.isCompactMobile = false,
  });

  final BudgetEvaluation evaluation;
  final String budgetName;
  final String? categoryName;
  final int fallbackIndex;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool isCompactMobile;

  @override
  Widget build(BuildContext context) {
    final pct = evaluation.percentageRounded;
    final clampedRatio = evaluation.ratio.clamp(0.0, 1.0);
    final visual = LedgerVisuals.forCategoryName(
      categoryName ?? budgetName,
      type: TransactionType.expense,
      fallbackIndex: fallbackIndex,
    );

    final Color cardBg;
    final Color borderColor;
    final Color accentColor;
    final Color tintColor;
    final Color onTintColor;
    final Color badgeBg;
    final String statusText;

    switch (evaluation.status) {
      case BudgetStatus.safe:
        cardBg = AppColors.surfaceLowest;
        borderColor = AppColors.googleGreen;
        accentColor = AppColors.googleGreen;
        tintColor = AppColors.tintGreen;
        onTintColor = AppColors.onTintGreen;
        badgeBg = AppColors.tintGreen;
        statusText = 'Aman';
      case BudgetStatus.warning:
        cardBg = AppColors.surfaceLowest;
        borderColor = AppColors.googleYellow;
        accentColor = AppColors.googleYellow;
        tintColor = AppColors.tintYellow;
        onTintColor = AppColors.onTintYellow;
        badgeBg = AppColors.tintYellow;
        statusText = 'Hampir Habis';
      case BudgetStatus.overbudget:
        final isStrictlyOver = evaluation.ratio > 1.0;
        cardBg = isStrictlyOver ? AppColors.tintRed : AppColors.surfaceLowest;
        borderColor = AppColors.googleRed;
        accentColor = AppColors.googleRed;
        tintColor =
            isStrictlyOver ? AppColors.surfaceLowest : AppColors.tintRed;
        onTintColor = AppColors.onTintRed;
        badgeBg =
            isStrictlyOver ? AppColors.surfaceLowest : AppColors.tintRed;
        statusText = 'Over Budget';
    }

    final remainingLabel = evaluation.remainingAmount >= 0
        ? 'Sisa ${CurrencyFormatter.formatIdr(evaluation.remainingAmount)}'
        : 'Lebih ${CurrencyFormatter.formatIdr(evaluation.remainingAmount.abs())}';

    return Material(
      color: cardBg,
      borderRadius: AppBorders.cardRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppBorders.cardRadius,
        child: Container(
          padding: EdgeInsets.all(isCompactMobile ? 16 : 20),
          decoration: BoxDecoration(
            borderRadius: AppBorders.cardRadius,
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: tintColor,
                      borderRadius: AppBorders.controlRadius,
                    ),
                    child: Icon(visual.icon, size: 20, color: onTintColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          budgetName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleMd(),
                        ),
                        if (categoryName != null &&
                            categoryName!.toLowerCase() !=
                                budgetName.toLowerCase()) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Kategori: $categoryName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: 2),
                        Text(
                          '${CurrencyFormatter.formatIdr(evaluation.spentAmount)} / ${CurrencyFormatter.formatIdr(evaluation.budget.limitAmount)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySm(),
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
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(9999),
                    ),
                    child: Text(
                      '$pct%',
                      style: AppTypography.labelMd(color: onTintColor),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Aksi anggaran',
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 28, minHeight: 28),
                    color: AppColors.surfaceLowest,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppBorders.controlRadius,
                      side: const BorderSide(color: AppColors.border),
                    ),
                    icon: const Icon(
                      Icons.more_vert,
                      size: 18,
                      color: AppColors.onSurfaceVariant,
                    ),
                    onSelected: (val) {
                      if (val == 'detail') onTap();
                      if (val == 'edit') onEdit();
                      if (val == 'delete') onDelete();
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem<String>(
                        value: 'detail',
                        child: Row(
                          children: [
                            const Icon(Icons.receipt_long_outlined, size: 18),
                            const SizedBox(width: 8),
                            Text('Lihat Transaksi', style: AppTypography.bodyMd()),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'edit',
                        child: Row(
                          children: [
                            const Icon(Icons.edit_outlined, size: 18),
                            const SizedBox(width: 8),
                            Text('Ubah Anggaran', style: AppTypography.bodyMd()),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Row(
                          children: [
                            const Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.onTintRed,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Hapus',
                              style: AppTypography.bodyMd(
                                color: AppColors.onTintRed,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(9999),
                child: Container(
                  height: 10,
                  color: evaluation.ratio > 1.0
                      ? AppColors.surfaceLowest
                      : AppColors.surfaceSubtle,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: clampedRatio,
                      child: Container(
                        decoration: BoxDecoration(
                          color: accentColor,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Text(
                          statusText,
                          style: AppTypography.labelMd(color: onTintColor),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${evaluation.transactionCount} trx',
                        style: AppTypography.bodySm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  Flexible(
                    child: Text(
                      remainingLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm(
                        color: evaluation.remainingAmount >= 0
                            ? AppColors.onSurfaceVariant
                            : AppColors.onTintRed,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final VoidCallback onDismiss;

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
            onPressed: onDismiss,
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
