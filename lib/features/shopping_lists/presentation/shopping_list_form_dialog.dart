import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../accounts/domain/cash_account.dart';
import '../../budgets/application/budgets_providers.dart';
import '../../budgets/domain/budget.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../application/shopping_lists_providers.dart';
import '../domain/shopping_list.dart';

class ShoppingListFormData {
  const ShoppingListFormData({
    required this.title,
    required this.categoryId,
    this.accountId,
    this.budgetId,
  });

  final String title;
  final int categoryId;
  final int? accountId;
  final int? budgetId;
}

Future<bool> showShoppingListFormDialog(
  BuildContext context,
  WidgetRef ref, {
  ShoppingList? existing,
}) async {
  final txState = ref.read(transactionsControllerProvider);
  final expenseCategories = txState.categoriesForType(TransactionType.expense);
  final activeAccounts = ref
      .read(accountsControllerProvider)
      .accounts
      .where((a) => a.isActive)
      .toList(growable: false);
  final budgets = ref.read(budgetsControllerProvider).budgets;

  if (expenseCategories.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Belum ada kategori pengeluaran yang tersedia.'),
      ),
    );
    return false;
  }

  final result = await showDialog<ShoppingListFormData>(
    context: context,
    builder: (_) => ShoppingListFormDialog(
      expenseCategories: expenseCategories,
      activeAccounts: activeAccounts,
      budgets: budgets,
      categoriesById: txState.categoriesById,
      existing: existing,
    ),
  );
  if (result == null) return false;

  return ref.read(shoppingListsControllerProvider.notifier).saveList(
        editingId: existing?.id,
        title: result.title,
        categoryId: result.categoryId,
        accountId: result.accountId,
        budgetId: result.budgetId,
      );
}

/// Dialog buat/ubah Daftar Belanja (`UC-15`) bergaya Minimalis Modern DOMAS.
class ShoppingListFormDialog extends StatefulWidget {
  const ShoppingListFormDialog({
    super.key,
    required this.expenseCategories,
    required this.activeAccounts,
    this.budgets = const <Budget>[],
    this.categoriesById = const <int, TransactionCategory>{},
    this.existing,
  });

  final List<TransactionCategory> expenseCategories;
  final List<CashAccount> activeAccounts;
  final List<Budget> budgets;
  final Map<int, TransactionCategory> categoriesById;
  final ShoppingList? existing;

  @override
  State<ShoppingListFormDialog> createState() => _ShoppingListFormDialogState();
}

class _ShoppingListFormDialogState extends State<ShoppingListFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  int? _selectedCategoryId;
  int? _selectedAccountId;
  int? _selectedBudgetId;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _selectedCategoryId =
        existing?.categoryId ?? widget.expenseCategories.firstOrNull?.id;
    _selectedAccountId = existing?.accountId;
    if (_selectedAccountId != null &&
        !widget.activeAccounts.any((a) => a.id == _selectedAccountId)) {
      _selectedAccountId = null;
    }
    _selectedBudgetId = existing?.budgetId;
    if (_selectedBudgetId != null &&
        !widget.budgets.any((b) => b.id == _selectedBudgetId)) {
      _selectedBudgetId = null;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedCategoryId == null) return;
    Navigator.of(context).pop(
      ShoppingListFormData(
        title: _titleController.text.trim(),
        categoryId: _selectedCategoryId!,
        accountId: _selectedAccountId,
        budgetId: _selectedBudgetId,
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
                        color: AppColors.tintBlue,
                        borderRadius: AppBorders.controlRadius,
                      ),
                      child: const Icon(
                        Icons.shopping_bag_outlined,
                        size: 18,
                        color: AppColors.onTintBlue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isEdit
                            ? 'Ubah Daftar Belanja'
                            : 'Tambah Daftar Belanja',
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
                Text('Nama Daftar Belanja', style: AppTypography.labelMd()),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _titleController,
                  style: AppTypography.bodyMd(),
                  decoration: const InputDecoration(
                    hintText: 'Contoh: Belanja Mingguan Kos',
                  ),
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Judul daftar belanja wajib diisi.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  'Terhubung ke Kategori Anggaran',
                  style: AppTypography.labelMd(),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<int>(
                  initialValue: _selectedCategoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(),
                  items: widget.expenseCategories
                      .map(
                        (c) => DropdownMenuItem<int>(
                          value: c.id,
                          child: Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) =>
                      setState(() => _selectedCategoryId = value),
                ),
                const SizedBox(height: 16),
                Text(
                  'Sumber Dana Default (Opsional)',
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
                      child: Text('Tanpa akun kas default'),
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
                if (widget.budgets.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Hubungkan ke Anggaran (Opsional)',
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
                        child: Text('Tidak dihubungkan ke anggaran'),
                      ),
                      ...widget.budgets.map(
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
                      child: Text(isEdit ? 'Simpan' : 'Buat Daftar'),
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
