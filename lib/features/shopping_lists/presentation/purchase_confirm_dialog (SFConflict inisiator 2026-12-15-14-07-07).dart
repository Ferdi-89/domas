import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_input.dart';
import '../../accounts/domain/cash_account.dart';
import '../../budgets/domain/budget.dart';
import '../../budgets/domain/budget_alert_evaluator.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/shopping_list.dart';

class PurchaseConfirmData {
  const PurchaseConfirmData({
    required this.actualPrice,
    this.accountId,
  });

  final double actualPrice;
  final int? accountId;
}

/// Dialog konfirmasi pembelian item belanja (`UC-19`, `UC-20`) untuk mengisi
/// harga aktual (default estimasi) dan akun kas sebelum memotong budget.
class PurchaseConfirmDialog extends StatefulWidget {
  const PurchaseConfirmDialog({
    super.key,
    required this.item,
    required this.list,
    required this.categoryName,
    required this.activeAccounts,
    required this.budgets,
    required this.transactions,
  });

  final ShoppingItem item;
  final ShoppingList list;
  final String categoryName;
  final List<CashAccount> activeAccounts;
  final List<Budget> budgets;
  final List<LedgerTransaction> transactions;

  @override
  State<PurchaseConfirmDialog> createState() => _PurchaseConfirmDialogState();
}

class _PurchaseConfirmDialogState extends State<PurchaseConfirmDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _priceController;
  int? _selectedAccountId;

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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentAmount = double.tryParse(_priceController.text.trim()) ?? 0;
    final impact = BudgetAlertEvaluator.previewExpenseImpact(
      budgets: widget.budgets,
      transactions: widget.transactions,
      categoryId: widget.list.categoryId,
      newAmount: currentAmount,
      transactionDate: DateTime.now(),
    );

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'KONFIRMASI PEMBELIAN',
                        style: AppTypography.headlineSm(),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: AppSpacing.md),
                Text(
                  widget.item.name,
                  style: AppTypography.headlineSm(),
                ),
                Text(
                  'Kategori: ${widget.categoryName} • Estimasi: ${CurrencyFormatter.formatIdr(widget.item.estimatedPrice)}',
                  style: AppTypography.bodySm(),
                ),
                const SizedBox(height: AppSpacing.md),
                BrutalistInput(
                  controller: _priceController,
                  label: 'Harga Beli Aktual',
                  hintText: '35000',
                  prefixText: 'Rp',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  validator: (value) {
                    final parsed = double.tryParse((value ?? '').trim()) ?? 0;
                    if (parsed <= 0) {
                      return 'Harga pembelian harus lebih dari Rp 0.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'POTONG DARI SUMBER DANA (OPSIONAL)',
                  style:
                      AppTypography.labelSm(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.xs),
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
                if (impact != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: impact.after.status == BudgetStatus.overbudget
                          ? AppColors.dangerRedTint
                          : AppColors.surface,
                      border: Border.all(
                        color: impact.after.status == BudgetStatus.overbudget
                            ? AppColors.dangerRed
                            : (impact.after.status == BudgetStatus.warning
                                ? AppColors.warningAmber
                                : AppColors.border),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      'Dampak Budget ${widget.categoryName}: Sisa ${CurrencyFormatter.formatIdr(impact.before.remainingAmount)} -> ${CurrencyFormatter.formatIdr(impact.after.remainingAmount)} (${impact.after.status.label} ${impact.after.percentageRounded}%)',
                      style: AppTypography.bodySm(
                        color: impact.after.status == BudgetStatus.overbudget
                            ? AppColors.dangerRed
                            : AppColors.onSurface,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    BrutalistButton(
                      label: 'BATAL',
                      variant: BrutalistButtonVariant.secondary,
                      compact: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    BrutalistButton(
                      label: 'CATAT PEMBELIAN',
                      compact: true,
                      onPressed: _submit,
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
