import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_input.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/budget.dart';

class BudgetFormData {
  const BudgetFormData({
    required this.categoryId,
    required this.limitAmount,
  });

  final int categoryId;
  final double limitAmount;
}

/// Dialog tambah/ubah pagu anggaran bulanan kategori pengeluaran (`UC-10`, `UC-11`).
class BudgetFormDialog extends StatefulWidget {
  const BudgetFormDialog({
    super.key,
    required this.expenseCategories,
    this.existing,
    this.alreadyBudgetedCategoryIds = const <int>{},
  });

  final List<TransactionCategory> expenseCategories;
  final Budget? existing;
  final Set<int> alreadyBudgetedCategoryIds;

  @override
  State<BudgetFormDialog> createState() => _BudgetFormDialogState();
}

class _BudgetFormDialogState extends State<BudgetFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _limitController;
  int? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _limitController = TextEditingController(
      text: existing != null ? existing.limitAmount.round().toString() : '',
    );
    if (existing != null) {
      _selectedCategoryId = existing.categoryId;
    } else {
      final available = widget.expenseCategories.where(
        (c) => !widget.alreadyBudgetedCategoryIds.contains(c.id),
      );
      _selectedCategoryId = available.firstOrNull?.id ??
          widget.expenseCategories.firstOrNull?.id;
    }
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedCategoryId == null) return;
    final limit = double.tryParse(_limitController.text.trim()) ?? 0;
    Navigator.of(context).pop(
      BudgetFormData(
        categoryId: _selectedCategoryId!,
        limitAmount: limit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final categories = isEdit
        ? widget.expenseCategories
            .where((c) => c.id == widget.existing!.categoryId)
            .toList(growable: false)
        : widget.expenseCategories;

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
                        isEdit ? 'UBAH PLAFON BUDGET' : 'BUAT BUDGET BARU',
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
                  'KATEGORI PENGELUARAN',
                  style:
                      AppTypography.labelSm(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.xs),
                DropdownButtonFormField<int>(
                  initialValue: _selectedCategoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(),
                  items: categories
                      .map(
                        (cat) => DropdownMenuItem<int>(
                          value: cat.id,
                          child: Text(
                            cat.name +
                                (!isEdit &&
                                        widget.alreadyBudgetedCategoryIds
                                            .contains(cat.id)
                                    ? ' (Sudah ada)'
                                    : ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyMd(color: AppColors.primary),
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: isEdit
                      ? null
                      : (value) => setState(() => _selectedCategoryId = value),
                ),
                const SizedBox(height: AppSpacing.md),
                BrutalistInput(
                  controller: _limitController,
                  label: 'Batas Maksimum Bulanan',
                  hintText: '1000000',
                  prefixText: 'Rp',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) {
                    final parsed = double.tryParse((value ?? '').trim()) ?? 0;
                    if (parsed <= 0) {
                      return 'Plafon budget harus lebih dari Rp 0.';
                    }
                    return null;
                  },
                ),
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
                      label: isEdit ? 'SIMPAN' : 'BUAT BUDGET',
                      compact: true,
                      onPressed: _selectedCategoryId == null ? null : _submit,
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
