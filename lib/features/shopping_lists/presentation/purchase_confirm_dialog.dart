import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/domain/cash_account.dart';
import '../../budgets/domain/budget.dart';
import '../../budgets/domain/budget_alert_evaluator.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/shopping_list.dart';

class PurchaseConfirmData {
  const PurchaseConfirmData({
    required this.actualPrice,
    this.accountId,
    this.budgetId,
  });

  final double actualPrice;
  final int? accountId;
  final int? budgetId;
}

/// Dialog konfirmasi pembelian item belanja (`UC-19`, `UC-20`) bergaya Minimalis Modern DOMAS.
class PurchaseConfirmDialog extends StatefulWidget {
  const PurchaseConfirmDialog({
    super.key,
    required this.item,
    required this.list,
    required this.categoryName,
    required this.activeAccounts,
    required this.budgets,
    required this.transactions,
    this.categoriesById = const <int, TransactionCategory>{},
  });

  final ShoppingItem item;
  final ShoppingList list;
  final String categoryName;
  final List<CashAccount> activeAccounts;
  final List<Budget> budgets;
  final List<LedgerTransaction> transactions;
  final Map<int, TransactionCategory> categoriesById;

  @override
  State<PurchaseConfirmDialog> createState() => _PurchaseConfirmDialogState();
}

class _PurchaseConfirmDialogState extends State<PurchaseConfirmDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _priceController;
  int? _selectedAccountId;
  int? _selectedBudgetId;

  @override
  void initState() {
    super.initState();
    final initialPrice = widget.item.estimatedPrice > 0
        ? widget.item.estimatedPrice.round().toString()
        : '';
    _priceController = TextEditingController(text: initialPrice);
    _selectedAccountId = widget.list.accountId;
    if (_selectedAccountId != null &&
        !widget.activeAccounts.any((a) => a.id == _selectedAccountId)) {
      _selectedAccountId = null;
    }
    _selectedBudgetId = widget.list.budgetId;
    if (_selectedBudgetId != null &&
        !widget.budgets.any((b) => b.id == _selectedBudgetId)) {
      _selectedBudgetId = null;
    }
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final price = double.tryParse(_priceController.text.trim()) ?? 0;
    Navigator.of(context).pop(
      PurchaseConfirmData(
        actualPrice: price,
        accountId: _selectedAccountId,
        budgetId: _selectedBudgetId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentAmount = double.tryParse(_priceController.text.trim()) ?? 0;
    final now = DateTime.now();
    final periodBudgets = widget.budgets
        .where((b) => b.year == now.year && b.month == now.month)
        .toList(growable: false);
    final selectedBudget = _selectedBudgetId == null
        ? null
        : periodBudgets.where((b) => b.id == _selectedBudgetId).firstOrNull;
    final impact = BudgetAlertEvaluator.previewExpenseImpact(
      budgets: periodBudgets,
      transactions: widget.transactions,
      budgetId: _selectedBudgetId,
      newAmount: currentAmount,
      transactionDate: now,
    );

    return Dialog(
      backgroundColor: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.cardRadius,
        side: const BorderSide(color: AppColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.tintGreen,
                        borderRadius: AppBorders.controlRadius,
                      ),
                      child: const Icon(
                        Icons.shopping_cart_checkout_outlined,
                        size: 18,
                        color: AppColors.onTintGreen,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Konfirmasi Pembelian',
                        style: AppTypography.headlineSm(),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close,
                        size: 20,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppBorders.controlRadius,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.item.name, style: AppTypography.titleMd()),
                      const SizedBox(height: 4),
                      Text(
                        'Kategori: ${widget.categoryName} · Estimasi: ${CurrencyFormatter.formatIdr(widget.item.estimatedPrice)}',
                        style: AppTypography.bodySm(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text('Harga Beli Aktual', style: AppTypography.labelMd()),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTypography.bodyMd(),
                  decoration: const InputDecoration(
                    prefixText: 'Rp ',
                    hintText: '35000',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (value) {
                    final parsed = double.tryParse((value ?? '').trim()) ?? 0;
                    if (parsed <= 0) {
                      return 'Harga pembelian harus lebih dari Rp 0.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  'Potong dari Sumber Dana (Opsional)',
                  style: AppTypography.labelMd(),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<int?>(
                  initialValue: _selectedAccountId,
                  isExpanded: true,
                  decoration: const InputDecoration(),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Tanpa akun kas (catat pengeluaran saja)'),
                    ),
                    ...widget.activeAccounts.map(
                      (acc) => DropdownMenuItem<int?>(
                        value: acc.id,
                        child: Text(
                          '${acc.name} (${CurrencyFormatter.formatIdr(acc.balance)})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => _selectedAccountId = value),
                ),
                if (periodBudgets.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Hitung ke Anggaran (Opsional)',
                    style: AppTypography.labelMd(),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<int?>(
                    initialValue: _selectedBudgetId,
                    isExpanded: true,
                    decoration: const InputDecoration(),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Tanpa anggaran'),
                      ),
                      ...periodBudgets.map(
                        (b) => DropdownMenuItem<int?>(
                          value: b.id,
                          child: Text(
                            b.displayName(widget.categoriesById),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (value) =>
                        setState(() => _selectedBudgetId = value),
                  ),
                ],
                if (impact != null) ...[
                  const SizedBox(height: 16),
                  Builder(
                    builder: (context) {
                      final status = impact.after.status;
                      final bg = switch (status) {
                        BudgetStatus.overbudget => AppColors.tintRed,
                        BudgetStatus.warning => AppColors.tintYellow,
                        BudgetStatus.safe => AppColors.tintGreen,
                      };
                      final border = switch (status) {
                        BudgetStatus.overbudget => AppColors.googleRed,
                        BudgetStatus.warning => AppColors.googleYellow,
                        BudgetStatus.safe => AppColors.googleGreen,
                      };
                      final fg = switch (status) {
                        BudgetStatus.overbudget => AppColors.onTintRed,
                        BudgetStatus.warning => AppColors.onTintYellow,
                        BudgetStatus.safe => AppColors.onTintGreen,
                      };
                      final statusText = switch (status) {
                        BudgetStatus.overbudget => 'Over Budget',
                        BudgetStatus.warning => 'Hampir Habis',
                        BudgetStatus.safe => 'Aman',
                      };
                      final budgetLabel = selectedBudget?.displayName(
                            widget.categoriesById,
                          ) ??
                          widget.categoryName;
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: AppBorders.controlRadius,
                          border: Border.all(color: border),
                        ),
                        child: Text(
                          'Dampak Anggaran $budgetLabel: Sisa ${CurrencyFormatter.formatIdr(impact.before.remainingAmount)} → ${CurrencyFormatter.formatIdr(impact.after.remainingAmount)} ($statusText ${impact.after.percentageRounded}%)',
                          style: AppTypography.bodySm(color: fg),
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: _submit,
                      child: const Text('Catat Pembelian'),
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
}
