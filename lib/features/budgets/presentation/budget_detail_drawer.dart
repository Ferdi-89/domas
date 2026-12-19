import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/period_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/ledger_visuals.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../accounts/domain/cash_account.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../../transactions/presentation/widgets/transaction_drawer.dart';
import '../application/budgets_providers.dart';
import '../domain/budget.dart';
import '../domain/budget_alert_evaluator.dart';

/// Membuka Floating Right-Side Drawer (desktop/tablet) atau Bottom Sheet (mobile)
/// untuk menampilkan detail anggaran sekarang ini beserta daftar transaksi yang terjadi
/// di anggaran tersebut.
Future<void> showBudgetDetailDrawer(
  BuildContext context, {
  required int budgetId,
  required Future<void> Function(Budget existing) onEditBudget,
  required Future<bool> Function(BudgetEvaluation evaluation, String budgetName)
      onDeleteBudget,
}) {
  final width = MediaQuery.sizeOf(context).width;
  if (width >= AppSpacing.tabletBreakpoint) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup detail anggaran',
      barrierColor: AppColors.onSurface.withValues(alpha: 0.30),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, _, _) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 480,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(dialogContext).height - 32,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.onSurface.withValues(alpha: 0.14),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  color: AppColors.surfaceLowest,
                  child: _BudgetDetailBody(
                    budgetId: budgetId,
                    onEditBudget: onEditBudget,
                    onDeleteBudget: onDeleteBudget,
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, _, child) {
        final offsetAnimation = Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(
            parent: animation,
            curve: const Cubic(0.2, 0, 0, 1),
          ),
        );
        return SlideTransition(position: offsetAnimation, child: child);
      },
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: AppColors.border),
    ),
    builder: (sheetContext) {
      return FractionallySizedBox(
        heightFactor: 0.92,
        child: _BudgetDetailBody(
          budgetId: budgetId,
          onEditBudget: onEditBudget,
          onDeleteBudget: onDeleteBudget,
        ),
      );
    },
  );
}

class _BudgetDetailBody extends ConsumerWidget {
  const _BudgetDetailBody({
    required this.budgetId,
    required this.onEditBudget,
    required this.onDeleteBudget,
  });

  final int budgetId;
  final Future<void> Function(Budget existing) onEditBudget;
  final Future<bool> Function(BudgetEvaluation evaluation, String budgetName)
      onDeleteBudget;

  Future<void> _confirmDeleteTx(
    BuildContext context,
    WidgetRef ref,
    LedgerTransaction tx,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus Transaksi?', style: AppTypography.headlineSm()),
        content: Text(
          'Menghapus transaksi ${CurrencyFormatter.formatIdr(tx.amount)} juga akan memperbarui pemakaian anggaran dan saldo akun terkait.',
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
      await ref
          .read(transactionsControllerProvider.notifier)
          .deleteTransaction(tx.id);
    }
  }

  void _showTxActions(
    BuildContext context,
    WidgetRef ref,
    LedgerTransaction tx,
    TransactionCategory? category,
    CashAccount? account,
  ) {
    final title = (tx.description ?? '').trim().isNotEmpty
        ? tx.description!
        : (category?.name ?? 'Transaksi');

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: AppColors.border),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: AppTypography.titleMd()),
                          const SizedBox(height: 2),
                          Text(
                            '${DateFormatter.formatShort(tx.transactionDate)} · ${category?.name ?? 'Kategori'} · ${account?.name ?? 'Manual'}',
                            style: AppTypography.bodySm(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      CurrencyFormatter.formatIdr(-tx.amount, showSign: true),
                      style: AppTypography.titleMd(color: AppColors.onTintRed),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 12),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: AppBorders.controlRadius,
                  ),
                  leading: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text('Ubah Transaksi', style: AppTypography.labelLg()),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    showTransactionDrawer(context, existing: tx);
                  },
                ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: AppBorders.controlRadius,
                  ),
                  leading: const Icon(
                    Icons.delete_outline,
                    color: AppColors.onTintRed,
                  ),
                  title: Text(
                    'Hapus Transaksi',
                    style: AppTypography.labelLg(color: AppColors.onTintRed),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _confirmDeleteTx(context, ref, tx);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(budgetsPeriodSummaryProvider);
    final budgetsState = ref.watch(budgetsControllerProvider);
    final txState = ref.watch(transactionsControllerProvider);
    final accountsState = ref.watch(accountsControllerProvider);
    final period = ref.watch(ledgerPeriodProvider);

    final categoriesById = txState.categoriesById;
    final accountsById = {
      for (final acc in accountsState.accounts) acc.id: acc,
    };

    final evaluation = summary.evaluations
        .where((e) => e.budget.id == budgetId)
        .firstOrNull;

    if (evaluation == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DrawerHeader(
            title: 'Detail Anggaran',
            subtitle: DateFormatter.formatMonthYearShort(
              period.year,
              period.month,
            ),
            icon: Icons.pie_chart_outline,
            tintColor: AppColors.tintYellow,
            onTintColor: AppColors.onTintYellow,
            onClose: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Anggaran tidak ditemukan atau sudah dihapus.',
                      style: AppTypography.bodyMd(
                        color: AppColors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Tutup'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    final budget = evaluation.budget;
    final budgetName = budget.displayName(categoriesById);
    final linkedCategory =
        budget.categoryId != null ? categoriesById[budget.categoryId!] : null;
    final visual = LedgerVisuals.forCategoryName(
      linkedCategory?.name ?? budgetName,
      type: TransactionType.expense,
    );
    final budgetTransactions = BudgetAlertEvaluator.transactionsForBudget(
      budget,
      txState.transactions,
    );

    final grouped = <DateTime, List<LedgerTransaction>>{};
    for (final tx in budgetTransactions) {
      final dayKey = DateTime(
        tx.transactionDate.year,
        tx.transactionDate.month,
        tx.transactionDate.day,
      );
      grouped.putIfAbsent(dayKey, () => []).add(tx);
    }
    final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    final Color statusBg;
    final Color statusBorder;
    final Color statusAccent;
    final Color statusFg;
    final String statusLabel;
    switch (evaluation.status) {
      case BudgetStatus.safe:
        statusBg = AppColors.tintGreen;
        statusBorder = AppColors.googleGreen;
        statusAccent = AppColors.googleGreen;
        statusFg = AppColors.onTintGreen;
        statusLabel = 'Aman';
      case BudgetStatus.warning:
        statusBg = AppColors.tintYellow;
        statusBorder = AppColors.googleYellow;
        statusAccent = AppColors.googleYellow;
        statusFg = AppColors.onTintYellow;
        statusLabel = 'Hampir Habis';
      case BudgetStatus.overbudget:
        statusBg = AppColors.tintRed;
        statusBorder = AppColors.googleRed;
        statusAccent = AppColors.googleRed;
        statusFg = AppColors.onTintRed;
        statusLabel = 'Over Budget';
    }

    final periodLabel =
        DateFormatter.formatMonthYearShort(budget.year, budget.month);
    final pct = evaluation.percentageRounded;
    final clampedRatio = evaluation.ratio.clamp(0.0, 1.0);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).pop();
        },
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DrawerHeader(
            title: budgetName,
            subtitle: linkedCategory != null &&
                    linkedCategory.name.toLowerCase() != budgetName.toLowerCase()
                ? '$periodLabel · ${linkedCategory.name}'
                : periodLabel,
            icon: visual.icon,
            tintColor: visual.tint,
            onTintColor: visual.onTint,
            onEdit: () => onEditBudget(budget),
            onDelete: () async {
              final deleted = await onDeleteBudget(evaluation, budgetName);
              if (deleted && context.mounted) {
                Navigator.of(context).pop();
              }
            },
            onClose: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (budgetsState.errorMessage != null ||
                      txState.errorMessage != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.tintRed,
                        borderRadius: AppBorders.controlRadius,
                        border: Border.all(color: AppColors.googleRed),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 16,
                            color: AppColors.onTintRed,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              budgetsState.errorMessage ?? txState.errorMessage!,
                              style: AppTypography.bodySm(
                                color: AppColors.onTintRed,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              ref
                                  .read(budgetsControllerProvider.notifier)
                                  .clearMessages();
                              ref
                                  .read(transactionsControllerProvider.notifier)
                                  .clearMessages();
                            },
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.close,
                              size: 16,
                              color: AppColors.onTintRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  // Kartu Detail Anggaran Saat Ini
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: AppBorders.cardRadius,
                      border: Border.all(color: statusBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLowest,
                                borderRadius: BorderRadius.circular(9999),
                              ),
                              child: Text(
                                statusLabel,
                                style: AppTypography.labelMd(color: statusFg),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLowest,
                                borderRadius: BorderRadius.circular(9999),
                              ),
                              child: Text(
                                '$pct%',
                                style: AppTypography.labelMd(color: statusFg),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Terpakai Saat Ini',
                          style: AppTypography.bodySm(color: statusFg),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            CurrencyFormatter.formatIdr(evaluation.spentAmount),
                            style: AppTypography.headlineLg(),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'dari batas ${CurrencyFormatter.formatIdr(budget.limitAmount)}',
                          style: AppTypography.bodySm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(9999),
                          child: Container(
                            height: 10,
                            color: AppColors.surfaceLowest,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: clampedRatio,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: statusAccent,
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            _DetailStatChip(
                              label: evaluation.remainingAmount >= 0
                                  ? 'Sisa Anggaran'
                                  : 'Melebihi Batas',
                              value: CurrencyFormatter.formatIdr(
                                evaluation.remainingAmount.abs(),
                              ),
                              valueColor: evaluation.remainingAmount >= 0
                                  ? AppColors.onTintGreen
                                  : AppColors.onTintRed,
                            ),
                            _DetailStatChip(
                              label: 'Total Transaksi',
                              value: '${budgetTransactions.length} transaksi',
                              valueColor: AppColors.onSurface,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Header Daftar Transaksi pada Anggaran
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Transaksi di Anggaran Ini (${budgetTransactions.length})',
                        style: AppTypography.titleMd(),
                      ),
                      FilledButton.icon(
                        onPressed: () {
                          final now = DateTime.now();
                          final inPeriod = now.year == budget.year &&
                              now.month == budget.month;
                          final lastDay =
                              DateTime(budget.year, budget.month + 1, 0).day;
                          final initialDate = inPeriod
                              ? now
                              : DateTime(
                                  budget.year,
                                  budget.month,
                                  now.day.clamp(1, lastDay),
                                );
                          showTransactionDrawer(
                            context,
                            initialBudgetId: budget.id,
                            initialCategoryId: budget.categoryId,
                            initialDate: initialDate,
                          );
                        },
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Catat'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (budgetTransactions.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppBorders.cardRadius,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.tintBlue,
                              borderRadius: AppBorders.controlRadius,
                            ),
                            child: const Icon(
                              Icons.receipt_long_outlined,
                              size: 22,
                              color: AppColors.onTintBlue,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Belum ada transaksi pada anggaran ini',
                            style: AppTypography.titleSm(),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pilih "$budgetName" saat mencatat pengeluaran agar otomatis dihitung ke anggaran ini.',
                            style: AppTypography.bodySm(
                              color: AppColors.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var gIdx = 0; gIdx < sortedDays.length; gIdx++) ...[
                          _BudgetDateGroupSection(
                            date: sortedDays[gIdx],
                            transactions: grouped[sortedDays[gIdx]]!,
                            categoriesById: categoriesById,
                            accountsById: accountsById,
                            onTapTransaction: (tx) => _showTxActions(
                              context,
                              ref,
                              tx,
                              categoriesById[tx.categoryId],
                              tx.accountId != null
                                  ? accountsById[tx.accountId!]
                                  : null,
                            ),
                          ),
                          if (gIdx != sortedDays.length - 1)
                            const SizedBox(height: 14),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerHeader extends StatelessWidget {
  const _DrawerHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tintColor,
    required this.onTintColor,
    this.onEdit,
    this.onDelete,
    required this.onClose,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color tintColor;
  final Color onTintColor;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tintColor,
              borderRadius: AppBorders.controlRadius,
            ),
            child: Icon(icon, size: 18, color: onTintColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleMd(),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySm(color: AppColors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
              onPressed: onEdit,
              tooltip: 'Ubah anggaran',
              icon: const Icon(
                Icons.edit_outlined,
                size: 18,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          if (onDelete != null)
            IconButton(
              onPressed: onDelete,
              tooltip: 'Hapus anggaran',
              icon: const Icon(
                Icons.delete_outline,
                size: 18,
                color: AppColors.onTintRed,
              ),
            ),
          Tooltip(
            message: 'Tutup detail anggaran',
            child: Material(
              color: AppColors.surfaceLowest,
              borderRadius: AppBorders.controlRadius,
              child: InkWell(
                onTap: onClose,
                borderRadius: AppBorders.controlRadius,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    borderRadius: AppBorders.controlRadius,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Icon(
                    Icons.close,
                    size: 18,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailStatChip extends StatelessWidget {
  const _DetailStatChip({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.controlRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTypography.titleSm(color: valueColor),
          ),
        ],
      ),
    );
  }
}

class _BudgetDateGroupSection extends StatelessWidget {
  const _BudgetDateGroupSection({
    required this.date,
    required this.transactions,
    required this.categoriesById,
    required this.accountsById,
    required this.onTapTransaction,
  });

  final DateTime date;
  final List<LedgerTransaction> transactions;
  final Map<int, TransactionCategory> categoriesById;
  final Map<int, CashAccount> accountsById;
  final ValueChanged<LedgerTransaction> onTapTransaction;

  String _headerLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final short = DateFormatter.formatShort(d);
    if (d == today) return 'Hari Ini · $short';
    if (d == yesterday) return 'Kemarin · $short';
    return short;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _headerLabel(date),
          style: AppTypography.titleSm(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceLowest,
            borderRadius: AppBorders.cardRadius,
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < transactions.length; i++) ...[
                _BudgetTransactionRow(
                  tx: transactions[i],
                  category: categoriesById[transactions[i].categoryId],
                  account: transactions[i].accountId != null
                      ? accountsById[transactions[i].accountId!]
                      : null,
                  fallbackIndex: i,
                  onTap: () => onTapTransaction(transactions[i]),
                ),
                if (i != transactions.length - 1)
                  const Divider(height: 1, color: AppColors.border),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _BudgetTransactionRow extends StatelessWidget {
  const _BudgetTransactionRow({
    required this.tx,
    required this.category,
    required this.account,
    required this.fallbackIndex,
    required this.onTap,
  });

  final LedgerTransaction tx;
  final TransactionCategory? category;
  final CashAccount? account;
  final int fallbackIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final catName = category?.name ?? 'Kategori';
    final title =
        (tx.description ?? '').trim().isNotEmpty ? tx.description! : catName;
    final visual = LedgerVisuals.forCategoryName(
      catName,
      type: tx.type,
      fallbackIndex: fallbackIndex,
    );

    return Material(
      color: AppColors.surfaceLowest,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: visual.tint,
                  borderRadius: AppBorders.controlRadius,
                ),
                child: Icon(visual.icon, size: 18, color: visual.onTint),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleSm(),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (account != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.tintBlue,
                              borderRadius: BorderRadius.circular(9999),
                            ),
                            child: Text(
                              account!.name,
                              style: AppTypography.labelSm(
                                color: AppColors.onTintBlue,
                              ),
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            catName,
                            style: AppTypography.labelSm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (tx.source != TransactionSource.manual)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.tintYellow,
                              borderRadius: BorderRadius.circular(9999),
                            ),
                            child: Text(
                              tx.source.badgeLabel,
                              style: AppTypography.labelSm(
                                color: AppColors.onTintYellow,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                CurrencyFormatter.formatIdr(-tx.amount, showSign: true),
                style: AppTypography.titleSm(color: AppColors.onTintRed),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
