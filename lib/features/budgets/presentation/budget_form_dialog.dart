import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/budget.dart';

class BudgetFormData {
  const BudgetFormData({
    required this.name,
    this.categoryId,
    required this.limitAmount,
  });

  final String name;
  final int? categoryId;
  final double limitAmount;
}

/// Dialog tambah/ubah pagu anggaran bulanan (`UC-10`, `UC-11`).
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
  late final TextEditingController _nameController;
  late final TextEditingController _limitController;
  int? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final categoryMap = {for (final c in widget.expenseCategories) c.id: c};
    final initialName = existing == null
        ? ''
        : existing.displayName(categoryMap);
    _nameController = TextEditingController(text: initialName);
    _limitController = TextEditingController(
      text: existing != null ? existing.limitAmount.round().toString() : '',
    );
    _selectedCategoryId = existing?.categoryId;
    if (_selectedCategoryId != null &&
        !widget.expenseCategories.any((c) => c.id == _selectedCategoryId)) {
      _selectedCategoryId = null;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _limitController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final limit = double.tryParse(_limitController.text.trim()) ?? 0;
    Navigator.of(context).pop(
      BudgetFormData(
        name: _nameController.text.trim(),
        categoryId: _selectedCategoryId,
        limitAmount: limit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;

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
                        color: AppColors.tintYellow,
                        borderRadius: AppBorders.controlRadius,
                      ),
                      child: const Icon(
                        Icons.pie_chart_outline,
                        size: 18,
                        color: AppColors.onTintYellow,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isEdit ? 'Ubah Anggaran' : 'Buat Anggaran Baru',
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
                Text('Nama Anggaran', style: AppTypography.labelMd()),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  autofocus: !isEdit,
                  textInputAction: TextInputAction.next,
                  style: AppTypography.bodyMd(),
                  decoration: const InputDecoration(
                    hintText: 'Contoh: Makan Harian, Dana KKN, Liburan',
                  ),
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Nama anggaran wajib diisi.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Text('Batas Maksimum Bulanan', style: AppTypography.labelMd()),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _limitController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTypography.bodyMd(),
                  decoration: const InputDecoration(
                    prefixText: 'Rp ',
                    hintText: '1000000',
                  ),
                  validator: (value) {
                    final parsed = double.tryParse((value ?? '').trim()) ?? 0;
                    if (parsed <= 0) {
                      return 'Plafon anggaran harus lebih dari Rp 0.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  'Kategori Terkait (Opsional)',
                  style: AppTypography.labelMd(),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<int?>(
                  initialValue: _selectedCategoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(),
                  items: [
                    DropdownMenuItem<int?>(
                      value: null,
                      child: Text(
                        'Tanpa kategori khusus',
                        style: AppTypography.bodyMd(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    ...widget.expenseCategories.map(
                      (cat) => DropdownMenuItem<int?>(
                        value: cat.id,
                        child: Text(
                          cat.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMd(),
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() => _selectedCategoryId = value);
                    if (value != null && _nameController.text.trim().isEmpty) {
                      final cat = widget.expenseCategories
                          .where((c) => c.id == value)
                          .firstOrNull;
                      if (cat != null) {
                        _nameController.text = cat.name;
                      }
                    }
                  },
                ),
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
                      child: Text(isEdit ? 'Simpan' : 'Buat Anggaran'),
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
