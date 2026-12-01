import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_input.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../accounts/domain/cash_account.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../application/shopping_lists_providers.dart';
import '../domain/shopping_list.dart';

class ShoppingListFormData {
  const ShoppingListFormData({
    required this.title,
    required this.categoryId,
    this.accountId,
  });

  final String title;
  final int categoryId;
  final int? accountId;
}

Future<bool> showShoppingListFormDialog(
  BuildContext context,
  WidgetRef ref, {
  ShoppingList? existing,
}) async {
  final expenseCategories = ref
      .read(transactionsControllerProvider)
      .categoriesForType(TransactionType.expense);
  final activeAccounts = ref
      .read(accountsControllerProvider)
      .accounts
      .where((a) => a.isActive)
      .toList(growable: false);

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
      existing: existing,
    ),
  );
  if (result == null) return false;

  return ref.read(shoppingListsControllerProvider.notifier).saveList(
        editingId: existing?.id,
        title: result.title,
        categoryId: result.categoryId,
        accountId: result.accountId,
      );
}

/// Dialog buat/ubah Daftar Belanja (`UC-15`).
class ShoppingListFormDialog extends StatefulWidget {
  const ShoppingListFormDialog({
    super.key,
    required this.expenseCategories,
    required this.activeAccounts,
    this.existing,
  });

  final List<TransactionCategory> expenseCategories;
  final List<CashAccount> activeAccounts;
  final ShoppingList? existing;

  @override
  State<ShoppingListFormDialog> createState() => _ShoppingListFormDialogState();
}

class _ShoppingListFormDialogState extends State<ShoppingListFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  int? _selectedCategoryId;
  int? _selectedAccountId;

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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;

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
                        isEdit
                            ? 'UBAH DAFTAR BELANJA'
                            : 'TAMBAH DAFTAR BELANJA',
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
                BrutalistInput(
                  controller: _titleController,
                  label: 'Nama Daftar Belanja',
                  hintText: 'Contoh: Belanja Mingguan Kos',
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Judul daftar belanja wajib diisi.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'TERHUBUNG KE KATEGORI BUDGET',
                  style:
                      AppTypography.labelSm(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.xs),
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
                const SizedBox(height: AppSpacing.md),
                Text(
                  'SUMBER DANA DEFAULT (OPSIONAL)',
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
                      label: isEdit ? 'SIMPAN' : 'BUAT DAFTAR',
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
