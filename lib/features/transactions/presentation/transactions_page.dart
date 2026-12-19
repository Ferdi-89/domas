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
import '../../budgets/application/budgets_providers.dart';
import '../../budgets/domain/budget.dart';
import '../application/transactions_providers.dart';
import '../domain/ledger_transaction.dart';
import 'widgets/category_manager_dialog.dart';
import 'widgets/transaction_drawer.dart';

/// Halaman Transaksi DOMAS mengikuti Google Stitch (`transaksi.html`).
class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  bool _filterExpanded = false;
  DateTime? _selectedDateFilter;
  final _minAmountController = TextEditingController();
  final _maxAmountController = TextEditingController();

  @override
  void dispose() {
    _minAmountController.dispose();
    _maxAmountController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(LedgerTransaction tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus Transaksi?', style: AppTypography.headlineSm()),
        content: Text(
          'Menghapus transaksi ${CurrencyFormatter.formatIdr(tx.amount)} juga akan merekonsiliasi saldo akun terkait.',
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

  void _showTransactionActions(
    LedgerTransaction tx,
    TransactionCategory? category,
    CashAccount? account,
    Budget? budget,
    Map<int, TransactionCategory> categoriesById,
  ) {
    final isIncome = tx.type == TransactionType.income;
    final signedAmount = isIncome ? tx.amount : -tx.amount;
    final title = (tx.description ?? '').trim().isNotEmpty
        ? tx.description!
        : (category?.name ?? 'Transaksi');
    final budgetSuffix = budget != null
        ? ' · Anggaran ${budget.displayName(categoriesById)}'
        : '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: AppColors.border),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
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
                            '${DateFormatter.formatShort(tx.transactionDate)} · ${category?.name ?? 'Kategori'} · ${account?.name ?? 'Manual'}$budgetSuffix',
                            style: AppTypography.bodySm(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          CurrencyFormatter.formatIdr(
                            signedAmount,
                            showSign: true,
                          ),
                          style: AppTypography.titleMd(
                            color: isIncome
                                ? AppColors.onTintGreen
                                : AppColors.onTintRed,
                          ),
                        ),
                      ),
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
                    _confirmDelete(tx);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _resetAllFilters() {
    setState(() {
      _selectedDateFilter = null;
      _minAmountController.clear();
      _maxAmountController.clear();
    });
    ref.read(transactionsControllerProvider.notifier).clearFilters();
  }

  @override
  Widget build(BuildContext context) {
    final txState = ref.watch(transactionsControllerProvider);
    final accountsState = ref.watch(accountsControllerProvider);
    final budgetsState = ref.watch(budgetsControllerProvider);
    final accountsById = {
      for (final acc in accountsState.accounts) acc.id: acc,
    };
    final budgetsById = {
      for (final b in budgetsState.budgets) b.id: b,
    };
    final categoriesById = txState.categoriesById;
    final summary = txState.periodSummary;

    final minAmount = double.tryParse(_minAmountController.text.trim());
    final maxAmount = double.tryParse(_maxAmountController.text.trim());

    final baseFiltered = txState.filteredTransactions(accountsById);
    final filtered = baseFiltered.where((tx) {
      if (_selectedDateFilter != null) {
        final d = tx.transactionDate;
        final f = _selectedDateFilter!;
        if (d.year != f.year || d.month != f.month || d.day != f.day) {
          return false;
        }
      }
      if (minAmount != null && tx.amount < minAmount) return false;
      if (maxAmount != null && tx.amount > maxAmount) return false;
      return true;
    }).toList(growable: false);

    // Kumpulkan tanggal unik dalam periode untuk filter tanggal
    final distinctDatesMap = <String, DateTime>{};
    for (final tx in txState.transactions) {
      final d = DateTime(
        tx.transactionDate.year,
        tx.transactionDate.month,
        tx.transactionDate.day,
      );
      distinctDatesMap['${d.year}-${d.month}-${d.day}'] = d;
    }
    final distinctDates = distinctDatesMap.values.toList()
      ..sort((a, b) => b.compareTo(a));

    if (_selectedDateFilter != null &&
        !distinctDates.any(
          (d) =>
              d.year == _selectedDateFilter!.year &&
              d.month == _selectedDateFilter!.month &&
              d.day == _selectedDateFilter!.day,
        )) {
      _selectedDateFilter = null;
    }

    // Kelompokkan transaksi yang sudah difilter per tanggal (terbaru di atas)
    final grouped = <DateTime, List<LedgerTransaction>>{};
    for (final tx in filtered) {
      final dayKey = DateTime(
        tx.transactionDate.year,
        tx.transactionDate.month,
        tx.transactionDate.day,
      );
      grouped.putIfAbsent(dayKey, () => []).add(tx);
    }
    final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    final effectiveCategoryId = txState.categoryFilterId != null &&
            txState.categories.any((c) => c.id == txState.categoryFilterId)
        ? txState.categoryFilterId
        : null;
    final effectiveAccountId = txState.accountFilterId != null &&
            accountsState.accounts.any((a) => a.id == txState.accountFilterId)
        ? txState.accountFilterId
        : null;
    final effectiveBudgetId = txState.budgetFilterId != null &&
            budgetsState.budgets.any((b) => b.id == txState.budgetFilterId)
        ? txState.budgetFilterId
        : null;

    final hasActiveFilter = txState.typeFilter != null ||
        effectiveCategoryId != null ||
        effectiveAccountId != null ||
        effectiveBudgetId != null ||
        _selectedDateFilter != null ||
        minAmount != null ||
        maxAmount != null;

    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;
    final isTabletOrDesktop = width >= AppSpacing.tabletBreakpoint;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isTabletOrDesktop ? 24 : 16,
        isTabletOrDesktop ? 24 : 16,
        isTabletOrDesktop ? 24 : 16,
        isDesktop ? 96 : 112,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 896),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (txState.errorMessage != null) ...[
                _FeedbackBanner(
                  message: txState.errorMessage!,
                  isError: true,
                  onDismiss: () => ref
                      .read(transactionsControllerProvider.notifier)
                      .clearMessages(),
                ),
                const SizedBox(height: 16),
              ] else if (txState.infoMessage != null) ...[
                _FeedbackBanner(
                  message: txState.infoMessage!,
                  isError: false,
                  onDismiss: () => ref
                      .read(transactionsControllerProvider.notifier)
                      .clearMessages(),
                ),
                const SizedBox(height: 16),
              ],

              // 2 Kartu Ringkasan Atas: Masuk & Keluar
              _SummaryPairRow(
                totalIncome: summary.totalIncome,
                totalExpense: summary.totalExpense,
              ),
              const SizedBox(height: 20),

              // Filter Chips Horizontal
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterTypeChip(
                      label: 'Semua',
                      selected: txState.typeFilter == null,
                      activeBg: AppColors.tintBlue,
                      activeFg: AppColors.onTintBlue,
                      idleBorder: AppColors.border,
                      idleFg: AppColors.onSurfaceVariant,
                      onTap: () => ref
                          .read(transactionsControllerProvider.notifier)
                          .setTypeFilter(null),
                    ),
                    const SizedBox(width: 8),
                    _FilterTypeChip(
                      label: 'Pengeluaran',
                      icon: Icons.arrow_upward,
                      selected: txState.typeFilter == TransactionType.expense,
                      activeBg: AppColors.tintRed,
                      activeFg: AppColors.onTintRed,
                      activeBorder: AppColors.googleRed,
                      idleBorder: AppColors.googleRed,
                      idleFg: AppColors.onTintRed,
                      onTap: () => ref
                          .read(transactionsControllerProvider.notifier)
                          .setTypeFilter(TransactionType.expense),
                    ),
                    const SizedBox(width: 8),
                    _FilterTypeChip(
                      label: 'Pemasukan',
                      icon: Icons.arrow_downward,
                      selected: txState.typeFilter == TransactionType.income,
                      activeBg: AppColors.tintGreen,
                      activeFg: AppColors.onTintGreen,
                      activeBorder: AppColors.googleGreen,
                      idleBorder: AppColors.googleGreen,
                      idleFg: AppColors.onTintGreen,
                      onTap: () => ref
                          .read(transactionsControllerProvider.notifier)
                          .setTypeFilter(TransactionType.income),
                    ),
                    const SizedBox(width: 8),
                    _FilterToggleChip(
                      expanded: _filterExpanded,
                      onTap: () =>
                          setState(() => _filterExpanded = !_filterExpanded),
                    ),
                  ],
                ),
              ),

              if (_filterExpanded) ...[
                const SizedBox(height: 12),
                _SubFilterPanel(
                  categories: txState.categories,
                  accounts: accountsState.accounts,
                  budgets: budgetsState.budgets,
                  categoriesById: categoriesById,
                  distinctDates: distinctDates,
                  selectedCategoryId: effectiveCategoryId,
                  selectedAccountId: effectiveAccountId,
                  selectedBudgetId: effectiveBudgetId,
                  selectedDate: _selectedDateFilter,
                  minController: _minAmountController,
                  maxController: _maxAmountController,
                  hasActiveFilter: hasActiveFilter,
                  onCategoryChanged: (val) => ref
                      .read(transactionsControllerProvider.notifier)
                      .setCategoryFilter(val),
                  onAccountChanged: (val) => ref
                      .read(transactionsControllerProvider.notifier)
                      .setAccountFilter(val),
                  onBudgetChanged: (val) => ref
                      .read(transactionsControllerProvider.notifier)
                      .setBudgetFilter(val),
                  onDateChanged: (val) =>
                      setState(() => _selectedDateFilter = val),
                  onAmountChanged: () => setState(() {}),
                  onReset: _resetAllFilters,
                  onManageCategories: () => showDialog<void>(
                    context: context,
                    builder: (_) => const CategoryManagerDialog(),
                  ),
                ),
              ],
              const SizedBox(height: 20),

              // Daftar Transaksi Dikelompokkan Per Tanggal
              if (txState.isLoading && txState.transactions.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filtered.isEmpty)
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
                          Icons.receipt_long_outlined,
                          size: 26,
                          color: AppColors.onTintBlue,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        txState.transactions.isEmpty
                            ? 'Belum ada transaksi di periode ini'
                            : 'Tidak ada transaksi yang cocok dengan filter',
                        style: AppTypography.headlineSm(),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Catat pemasukan atau pengeluaran baru untuk mulai melacak arus kas Anda.',
                        style: AppTypography.bodyMd(
                          color: AppColors.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          if (hasActiveFilter)
                            OutlinedButton(
                              onPressed: _resetAllFilters,
                              child: const Text('Reset Filter'),
                            ),
                          FilledButton.icon(
                            onPressed: () => showTransactionDrawer(context),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Catat Transaksi'),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var gIdx = 0; gIdx < sortedDays.length; gIdx++) ...[
                      _DateGroupSection(
                        date: sortedDays[gIdx],
                        transactions: grouped[sortedDays[gIdx]]!,
                        categoriesById: categoriesById,
                        accountsById: accountsById,
                        budgetsById: budgetsById,
                        onTapTransaction: (tx) => _showTransactionActions(
                          tx,
                          categoriesById[tx.categoryId],
                          tx.accountId != null
                              ? accountsById[tx.accountId!]
                              : null,
                          tx.budgetId != null ? budgetsById[tx.budgetId!] : null,
                          categoriesById,
                        ),
                      ),
                      if (gIdx != sortedDays.length - 1)
                        const SizedBox(height: 20),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryPairRow extends StatelessWidget {
  const _SummaryPairRow({
    required this.totalIncome,
    required this.totalExpense,
  });

  final double totalIncome;
  final double totalExpense;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isCompactMobile = width < 640;

    final incomeCard = _SummaryMetricCard(
      label: 'Masuk',
      amountText: CurrencyFormatter.formatIdr(totalIncome, showSign: true),
      icon: Icons.arrow_downward_rounded,
      tintColor: AppColors.tintGreen,
      borderColor: AppColors.googleGreen,
      onTintColor: AppColors.onTintGreen,
      compactMobile: isCompactMobile,
    );

    final expenseCard = _SummaryMetricCard(
      label: 'Keluar',
      amountText: CurrencyFormatter.formatIdr(-totalExpense),
      icon: Icons.arrow_upward_rounded,
      tintColor: AppColors.tintRed,
      borderColor: AppColors.googleRed,
      onTintColor: AppColors.onTintRed,
      compactMobile: isCompactMobile,
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: incomeCard),
          SizedBox(width: isCompactMobile ? 12 : 16),
          Expanded(child: expenseCard),
        ],
      ),
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  const _SummaryMetricCard({
    required this.label,
    required this.amountText,
    required this.icon,
    required this.tintColor,
    required this.borderColor,
    required this.onTintColor,
    this.compactMobile = false,
  });

  final String label;
  final String amountText;
  final IconData icon;
  final Color tintColor;
  final Color borderColor;
  final Color onTintColor;
  final bool compactMobile;

  @override
  Widget build(BuildContext context) {
    if (compactMobile) {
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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSm(color: onTintColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(amountText, style: AppTypography.titleLg()),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tintColor,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              borderRadius: AppBorders.controlRadius,
            ),
            child: Icon(icon, color: onTintColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label, style: AppTypography.labelMd(color: onTintColor)),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(amountText, style: AppTypography.headlineSm()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterTypeChip extends StatelessWidget {
  const _FilterTypeChip({
    required this.label,
    this.icon,
    required this.selected,
    required this.activeBg,
    required this.activeFg,
    this.activeBorder,
    required this.idleBorder,
    required this.idleFg,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final Color activeBg;
  final Color activeFg;
  final Color? activeBorder;
  final Color idleBorder;
  final Color idleFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? activeBg : AppColors.surfaceLowest;
    final fg = selected ? activeFg : idleFg;
    final border = selected ? activeBorder : idleBorder;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(9999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9999),
            border: border != null ? Border.all(color: border) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 4),
              ],
              Text(label, style: AppTypography.labelMd(color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterToggleChip extends StatelessWidget {
  const _FilterToggleChip({
    required this.expanded,
    required this.onTap,
  });

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = expanded ? AppColors.tintBlue : AppColors.surfaceLowest;
    final fg = expanded ? AppColors.onTintBlue : AppColors.onSurfaceVariant;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(9999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9999),
            border: expanded ? null : Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.tune, size: 16, color: fg),
              const SizedBox(width: 6),
              Text('Filter', style: AppTypography.labelMd(color: fg)),
              const SizedBox(width: 4),
              Icon(
                expanded ? Icons.expand_more : Icons.chevron_right,
                size: 16,
                color: fg,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubFilterPanel extends StatelessWidget {
  const _SubFilterPanel({
    required this.categories,
    required this.accounts,
    required this.budgets,
    required this.categoriesById,
    required this.distinctDates,
    required this.selectedCategoryId,
    required this.selectedAccountId,
    required this.selectedBudgetId,
    required this.selectedDate,
    required this.minController,
    required this.maxController,
    required this.hasActiveFilter,
    required this.onCategoryChanged,
    required this.onAccountChanged,
    required this.onBudgetChanged,
    required this.onDateChanged,
    required this.onAmountChanged,
    required this.onReset,
    required this.onManageCategories,
  });

  final List<TransactionCategory> categories;
  final List<CashAccount> accounts;
  final List<Budget> budgets;
  final Map<int, TransactionCategory> categoriesById;
  final List<DateTime> distinctDates;
  final int? selectedCategoryId;
  final int? selectedAccountId;
  final int? selectedBudgetId;
  final DateTime? selectedDate;
  final TextEditingController minController;
  final TextEditingController maxController;
  final bool hasActiveFilter;
  final ValueChanged<int?> onCategoryChanged;
  final ValueChanged<int?> onAccountChanged;
  final ValueChanged<int?> onBudgetChanged;
  final ValueChanged<DateTime?> onDateChanged;
  final VoidCallback onAmountChanged;
  final VoidCallback onReset;
  final VoidCallback onManageCategories;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Kategori Pill
          _FilterPillDropdown<int?>(
            icon: Icons.category_outlined,
            label: 'Kategori:',
            value: selectedCategoryId,
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('Semua'),
              ),
              for (final c in categories)
                DropdownMenuItem<int?>(
                  value: c.id,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
            onChanged: onCategoryChanged,
          ),

          // Saldo Pill
          _FilterPillDropdown<int?>(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Saldo:',
            value: selectedAccountId,
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('Semua'),
              ),
              for (final a in accounts)
                DropdownMenuItem<int?>(
                  value: a.id,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: Text(
                      a.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
            onChanged: onAccountChanged,
          ),

          if (budgets.isNotEmpty)
            _FilterPillDropdown<int?>(
              icon: Icons.pie_chart_outline,
              label: 'Anggaran:',
              value: selectedBudgetId,
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Semua'),
                ),
                for (final b in budgets)
                  DropdownMenuItem<int?>(
                    value: b.id,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 110),
                      child: Text(
                        b.displayName(categoriesById),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
              onChanged: onBudgetChanged,
            ),

          // Tanggal Pill
          _FilterPillDropdown<DateTime?>(
            icon: Icons.calendar_today_outlined,
            label: 'Tanggal:',
            value: selectedDate,
            items: [
              const DropdownMenuItem<DateTime?>(
                value: null,
                child: Text('Semua'),
              ),
              for (final d in distinctDates)
                DropdownMenuItem<DateTime?>(
                  value: d,
                  child: Text(DateFormatter.formatShort(d)),
                ),
            ],
            onChanged: onDateChanged,
          ),

          // Jumlah Min - Maks Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(9999),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.payments_outlined,
                  size: 16,
                  color: AppColors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text('Jumlah:', style: AppTypography.labelMd()),
                const SizedBox(width: 6),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 72),
                    child: TextField(
                      controller: minController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (_) => onAmountChanged(),
                      style: AppTypography.labelMd(color: AppColors.onSurface),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        hintText: 'Min Rp',
                        hintStyle: AppTypography.labelMd(
                          color: AppColors.onSurfaceVariant,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ),
                Text('–', style: AppTypography.labelMd()),
                const SizedBox(width: 6),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 72),
                    child: TextField(
                      controller: maxController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (_) => onAmountChanged(),
                      style: AppTypography.labelMd(color: AppColors.onSurface),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        hintText: 'Maks Rp',
                        hintStyle: AppTypography.labelMd(
                          color: AppColors.onSurfaceVariant,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Kelola Kategori Button Pill
          Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(9999),
            child: InkWell(
              onTap: onManageCategories,
              borderRadius: BorderRadius.circular(9999),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.label_outline,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Kelola Kategori',
                      style: AppTypography.labelMd(color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (hasActiveFilter)
            Material(
              color: AppColors.tintRed,
              borderRadius: BorderRadius.circular(9999),
              child: InkWell(
                onTap: onReset,
                borderRadius: BorderRadius.circular(9999),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Text(
                    'Reset',
                    style: AppTypography.labelMd(color: AppColors.onTintRed),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterPillDropdown<T> extends StatelessWidget {
  const _FilterPillDropdown({
    required this.icon,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(label, style: AppTypography.labelMd()),
          const SizedBox(width: 4),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: DropdownButtonHideUnderline(
                child: DropdownButton<T>(
                  value: value,
                  isDense: true,
                  icon: const Icon(
                    Icons.expand_more,
                    size: 16,
                    color: AppColors.onSurfaceVariant,
                  ),
                  style: AppTypography.labelMd(color: AppColors.onSurface),
                  dropdownColor: AppColors.surfaceLowest,
                  borderRadius: AppBorders.controlRadius,
                  items: items,
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateGroupSection extends StatelessWidget {
  const _DateGroupSection({
    required this.date,
    required this.transactions,
    required this.categoriesById,
    required this.accountsById,
    required this.budgetsById,
    required this.onTapTransaction,
  });

  final DateTime date;
  final List<LedgerTransaction> transactions;
  final Map<int, TransactionCategory> categoriesById;
  final Map<int, CashAccount> accountsById;
  final Map<int, Budget> budgetsById;
  final ValueChanged<LedgerTransaction> onTapTransaction;

  String _formatGroupTitle(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final formatted = DateFormatter.formatShort(date);

    if (date == today) return 'Hari Ini · $formatted';
    if (date == yesterday) return 'Kemarin · $formatted';
    return formatted;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _formatGroupTitle(date),
          style: AppTypography.titleSm(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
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
                _TransactionRowTile(
                  transaction: transactions[i],
                  category: categoriesById[transactions[i].categoryId],
                  account: transactions[i].accountId != null
                      ? accountsById[transactions[i].accountId!]
                      : null,
                  budgetLabel: transactions[i].budgetId != null
                      ? budgetsById[transactions[i].budgetId!]
                          ?.displayName(categoriesById)
                      : null,
                  indexHint: i,
                  onTap: () => onTapTransaction(transactions[i]),
                ),
                if (i != transactions.length - 1)
                  const Divider(height: 1, thickness: 1, color: AppColors.border),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TransactionRowTile extends StatelessWidget {
  const _TransactionRowTile({
    required this.transaction,
    required this.category,
    required this.account,
    this.budgetLabel,
    required this.indexHint,
    required this.onTap,
  });

  final LedgerTransaction transaction;
  final TransactionCategory? category;
  final CashAccount? account;
  final String? budgetLabel;
  final int indexHint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final signedAmount = isIncome ? transaction.amount : -transaction.amount;
    final catName = category?.name ?? 'Kategori';
    final catVisual = LedgerVisuals.forCategoryName(
      catName,
      type: transaction.type,
      fallbackIndex: indexHint,
    );
    final title = (transaction.description ?? '').trim().isNotEmpty
        ? transaction.description!
        : catName;

    final isCashAccount = account?.type == AccountType.cash;
    final accountPillBg =
        isCashAccount ? AppColors.tintGreen : AppColors.tintBlue;
    final accountPillFg =
        isCashAccount ? AppColors.onTintGreen : AppColors.onTintBlue;
    final accountIcon = account == null
        ? Icons.payments_outlined
        : LedgerVisuals.forAccount(account!).icon;

    final isCompact = MediaQuery.sizeOf(context).width < 480;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.all(isCompact ? 14 : 20),
        child: LayoutBuilder(
          builder: (context, rowConstraints) {
            final amountWidget = Text(
              CurrencyFormatter.formatIdr(signedAmount, showSign: true),
              style: AppTypography.titleSm(
                color:
                    isIncome ? AppColors.onTintGreen : AppColors.onTintRed,
              ),
            );
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: isCompact ? 38 : 44,
                  height: isCompact ? 38 : 44,
                  decoration: BoxDecoration(
                    color: catVisual.tint,
                    borderRadius: AppBorders.controlRadius,
                  ),
                  child: Icon(catVisual.icon, size: 20, color: catVisual.onTint),
                ),
                SizedBox(width: isCompact ? 10 : 12),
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accountPillBg,
                              borderRadius: BorderRadius.circular(9999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  accountIcon,
                                  size: 13,
                                  color: accountPillFg,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    account?.name ?? 'Manual',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelSm(
                                      color: accountPillFg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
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
                          if (budgetLabel != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.tintYellow,
                                borderRadius: BorderRadius.circular(9999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.pie_chart_outline,
                                    size: 12,
                                    color: AppColors.onTintYellow,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      budgetLabel!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.labelSm(
                                        color: AppColors.onTintYellow,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (transaction.source != TransactionSource.manual)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.tintYellow,
                                borderRadius: BorderRadius.circular(9999),
                              ),
                              child: Text(
                                transaction.source.badgeLabel,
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
                const SizedBox(width: 12),
                if (isCompact)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: rowConstraints.maxWidth * 0.38,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: amountWidget,
                    ),
                  )
                else
                  amountWidget,
              ],
            );
          },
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
    final bg = isError ? AppColors.tintRed : AppColors.tintGreen;
    final border = isError ? AppColors.googleRed : AppColors.googleGreen;
    final fg = isError ? AppColors.onTintRed : AppColors.onTintGreen;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppBorders.controlRadius,
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodyMd(color: fg),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close, size: 16, color: fg),
          ),
        ],
      ),
    );
  }
}
