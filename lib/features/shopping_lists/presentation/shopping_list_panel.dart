import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../budgets/application/budgets_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../application/shopping_lists_providers.dart';
import '../domain/shopping_list.dart';
import 'purchase_confirm_dialog.dart';
import 'shopping_list_form_dialog.dart';

/// Panel Daftar Belanja Terhubung pada halaman Anggaran & Belanja (`UC-15` - `UC-20`)
/// bergaya Minimalis Modern DOMAS.
class ShoppingListPanel extends ConsumerStatefulWidget {
  const ShoppingListPanel({super.key});

  @override
  ConsumerState<ShoppingListPanel> createState() => _ShoppingListPanelState();
}

class _ShoppingListPanelState extends ConsumerState<ShoppingListPanel> {
  final _newItemNameController = TextEditingController();
  final _newItemPriceController = TextEditingController();

  @override
  void dispose() {
    _newItemNameController.dispose();
    _newItemPriceController.dispose();
    super.dispose();
  }

  Future<void> _submitQuickAdd(ShoppingList activeList) async {
    final name = _newItemNameController.text.trim();
    if (name.isEmpty) return;
    final estimated = double.tryParse(_newItemPriceController.text.trim()) ?? 0;

    final ok = await ref.read(shoppingListsControllerProvider.notifier).addItem(
          shoppingListId: activeList.id,
          name: name,
          estimatedPrice: estimated,
        );
    if (ok) {
      _newItemNameController.clear();
      _newItemPriceController.clear();
    }
  }

  Future<void> _handlePurchaseItem(
    ShoppingItem item,
    ShoppingList activeList,
    String categoryName,
  ) async {
    if (item.isPurchased) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${item.name} sudah tercatat di transaksi.'),
        ),
      );
      return;
    }

    final activeAccounts = ref
        .read(accountsControllerProvider)
        .accounts
        .where((a) => a.isActive)
        .toList(growable: false);
    final budgets = ref.read(budgetsControllerProvider).budgets;
    final txState = ref.read(transactionsControllerProvider);

    final confirmData = await showDialog<PurchaseConfirmData>(
      context: context,
      builder: (_) => PurchaseConfirmDialog(
        item: item,
        list: activeList,
        categoryName: categoryName,
        activeAccounts: activeAccounts,
        budgets: budgets,
        transactions: txState.transactions,
        categoriesById: txState.categoriesById,
      ),
    );
    if (confirmData == null) return;

    final selectedBudget = confirmData.budgetId == null
        ? null
        : budgets.where((b) => b.id == confirmData.budgetId).firstOrNull;

    await ref.read(shoppingListsControllerProvider.notifier).markPurchased(
          item: item,
          actualPrice: confirmData.actualPrice,
          accountId: confirmData.accountId,
          budgetId: confirmData.budgetId,
          overrideAccount: true,
          overrideBudget: true,
          categoryName: categoryName,
          budgetName: selectedBudget?.displayName(txState.categoriesById),
        );
  }

  Future<void> _confirmDeleteList(ShoppingList list) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus Daftar Belanja?', style: AppTypography.headlineSm()),
        content: Text(
          'Hapus "${list.title}" beserta seluruh item di dalamnya?',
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
          .read(shoppingListsControllerProvider.notifier)
          .deleteList(list.id);
    }
  }

  Future<void> _openEditItemDialog(ShoppingItem item) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: item.name);
    final priceController = TextEditingController(
      text: item.estimatedPrice.round().toString(),
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Ubah Item Belanja', style: AppTypography.headlineSm()),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Nama Barang', style: AppTypography.labelMd()),
              const SizedBox(height: 6),
              TextFormField(
                controller: nameController,
                decoration: const InputDecoration(hintText: 'Nama barang'),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return 'Nama item belanja wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              Text('Estimasi Harga (Rp)', style: AppTypography.labelMd()),
              const SizedBox(height: 6),
              TextFormField(
                controller: priceController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  prefixText: 'Rp ',
                  hintText: '25000',
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final est = double.tryParse(priceController.text.trim()) ?? 0;
      await ref.read(shoppingListsControllerProvider.notifier).updateItem(
            itemId: item.id,
            name: nameController.text,
            estimatedPrice: est,
          );
    }

    nameController.dispose();
    priceController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingListsControllerProvider);
    final categoriesById = ref.watch(
      transactionsControllerProvider.select((s) => s.categoriesById),
    );
    final budgets = ref.watch(
      budgetsControllerProvider.select((s) => s.budgets),
    );
    final activeList = state.activeList;
    final activeItems = state.activeItems;
    final summary = state.activeSummary;

    final categoryName = activeList != null
        ? (categoriesById[activeList.categoryId]?.name ??
            'Kategori #${activeList.categoryId}')
        : '-';
    final linkedBudget = activeList?.budgetId != null
        ? budgets.where((b) => b.id == activeList!.budgetId).firstOrNull
        : null;
    final linkedBudgetName = linkedBudget?.displayName(categoriesById);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                        Icons.shopping_cart_checkout_outlined,
                        size: 18,
                        color: AppColors.onTintBlue,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: activeList != null && state.lists.length > 1
                          ? DropdownButton<int>(
                              value: activeList.id,
                              isExpanded: true,
                              underline: const SizedBox.shrink(),
                              style: AppTypography.titleMd(),
                              selectedItemBuilder: (_) => state.lists
                                  .map(
                                    (list) => Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        list.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.titleMd(),
                                      ),
                                    ),
                                  )
                                  .toList(growable: false),
                              items: state.lists
                                  .map(
                                    (list) => DropdownMenuItem<int>(
                                      value: list.id,
                                      child: Text(
                                        list.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(growable: false),
                              onChanged: (id) {
                                if (id != null) {
                                  ref
                                      .read(shoppingListsControllerProvider
                                          .notifier)
                                      .selectList(id);
                                }
                              },
                            )
                          : Text(
                              activeList?.title ?? 'Daftar Belanja',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.titleMd(),
                            ),
                    ),
                    if (activeList != null) ...[
                      IconButton(
                        onPressed: () => showShoppingListFormDialog(
                          context,
                          ref,
                          existing: activeList,
                        ),
                        tooltip: 'Ubah daftar belanja',
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      IconButton(
                        onPressed: () => _confirmDeleteList(activeList),
                        tooltip: 'Hapus daftar belanja',
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: AppColors.onTintRed,
                        ),
                      ),
                    ],
                  ],
                ),
                if (activeList != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.tintBlue,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Text(
                          'Terhubung: $categoryName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSm(
                            color: AppColors.onTintBlue,
                          ),
                        ),
                      ),
                      if (linkedBudgetName != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.tintYellow,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Text(
                            'Anggaran: $linkedBudgetName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSm(
                              color: AppColors.onTintYellow,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Hint strip
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppBorders.controlRadius,
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      linkedBudgetName != null
                          ? 'Centang item yang sudah dibeli untuk otomatis mencatat transaksi dan memotong sisa anggaran $linkedBudgetName.'
                          : 'Centang item yang sudah dibeli untuk otomatis mencatat transaksi pengeluaran (Anda dapat memilih anggaran saat konfirmasi pembelian).',
                      style: AppTypography.bodySm(),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.tintRed,
                  borderRadius: AppBorders.controlRadius,
                  border: Border.all(color: AppColors.googleRed),
                ),
                child: Text(
                  state.errorMessage!,
                  style: AppTypography.bodySm(color: AppColors.onTintRed),
                ),
              ),
            ),

          if (state.isLoading && state.lists.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (activeList == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: AppBorders.cardRadius,
                    ),
                    child: const Icon(
                      Icons.playlist_add_outlined,
                      size: 24,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Belum ada daftar belanja',
                    style: AppTypography.titleMd(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Buat daftar belanja mingguan/bulanan dan hubungkan ke kategori pengeluaran agar anggaran terpotong otomatis.',
                    style: AppTypography.bodySm(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => showShoppingListFormDialog(context, ref),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Buat Daftar Belanja'),
                  ),
                ],
              ),
            )
          else ...[
            const Divider(height: 1, color: AppColors.border),
            if (activeItems.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Belum ada item di "${activeList.title}". Tambahkan item di bawah ini.',
                  style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              )
            else
              ...activeItems.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: item.isPurchased
                        ? AppColors.surface
                        : AppColors.surfaceLowest,
                    border: Border(
                      bottom: BorderSide(
                        color: idx == activeItems.length - 1
                            ? AppColors.border
                            : AppColors.border,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      _ModernCheckToggle(
                        checked: item.isPurchased,
                        onTap: state.isSubmitting
                            ? null
                            : () => _handlePurchaseItem(
                                  item,
                                  activeList,
                                  categoryName,
                                ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.titleSm(
                                color: item.isPurchased
                                    ? AppColors.inkMuted
                                    : AppColors.onSurface,
                              ).copyWith(
                                decoration: item.isPurchased
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            Text(
                              CurrencyFormatter.formatIdr(item.effectivePrice),
                              style: AppTypography.bodySm(
                                color: item.isPurchased
                                    ? AppColors.inkMuted
                                    : AppColors.onSurfaceVariant,
                              ).copyWith(
                                decoration: item.isPurchased
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (item.isPurchased)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.tintGreen,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Text(
                            'Tercatat',
                            style: AppTypography.labelSm(
                              color: AppColors.onTintGreen,
                            ),
                          ),
                        )
                      else ...[
                        IconButton(
                          onPressed: () => _openEditItemDialog(item),
                          tooltip: 'Ubah item',
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        IconButton(
                          onPressed: () => ref
                              .read(shoppingListsControllerProvider.notifier)
                              .deleteItem(item.id),
                          tooltip: 'Hapus item',
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.close,
                            size: 16,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),

            // Quick-add row
            Padding(
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 420;
                  if (isCompact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _newItemNameController,
                          style: AppTypography.bodyMd(),
                          decoration: InputDecoration(
                            isDense: true,
                            fillColor: AppColors.surface,
                            hintText: '+ Ketik item belanja baru...',
                          ),
                          onSubmitted: (_) => _submitQuickAdd(activeList),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _newItemPriceController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: AppTypography.bodyMd(),
                                decoration: InputDecoration(
                                  isDense: true,
                                  fillColor: AppColors.surface,
                                  hintText: 'Rp Estimasi',
                                ),
                                onSubmitted: (_) => _submitQuickAdd(activeList),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: state.isSubmitting
                                  ? null
                                  : () => _submitQuickAdd(activeList),
                              child: const Text('Tambah'),
                            ),
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _newItemNameController,
                          style: AppTypography.bodyMd(),
                          decoration: InputDecoration(
                            isDense: true,
                            fillColor: AppColors.surface,
                            hintText: '+ Ketik item belanja baru...',
                          ),
                          onSubmitted: (_) => _submitQuickAdd(activeList),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 120,
                        child: TextField(
                          controller: _newItemPriceController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: AppTypography.bodyMd(),
                          decoration: InputDecoration(
                            isDense: true,
                            fillColor: AppColors.surface,
                            hintText: 'Rp Estimasi',
                          ),
                          onSubmitted: (_) => _submitQuickAdd(activeList),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: state.isSubmitting
                            ? null
                            : () => _submitQuickAdd(activeList),
                        child: const Text('Tambah'),
                      ),
                    ],
                  );
                },
              ),
            ),

            // Footer summary
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(15),
                ),
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(
                    '${summary.purchasedItems}/${summary.totalItems} item dibeli',
                    style: AppTypography.labelMd(),
                  ),
                  Text(
                    'Estimasi ${CurrencyFormatter.formatIdr(summary.totalEstimated)} · Aktual ${CurrencyFormatter.formatIdr(summary.totalPurchasedActual)}',
                    style: AppTypography.labelMd(color: AppColors.primary),
                  ),
                ],
              ),
            ),
          ],

          if (state.purchaseToastMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.tintGreen,
                  borderRadius: AppBorders.controlRadius,
                  border: Border.all(color: AppColors.googleGreen),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: AppColors.onTintGreen,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.purchaseToastMessage!,
                        style: AppTypography.bodySm(
                          color: AppColors.onTintGreen,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => ref
                          .read(shoppingListsControllerProvider.notifier)
                          .dismissToast(),
                      child: const Text('Tutup'),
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

class _ModernCheckToggle extends StatelessWidget {
  const _ModernCheckToggle({
    required this.checked,
    required this.onTap,
  });

  final bool checked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: checked ? AppColors.googleGreen : AppColors.surfaceLowest,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: checked ? AppColors.googleGreen : AppColors.outline,
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: checked
            ? const Icon(Icons.check, size: 15, color: AppColors.onPrimary)
            : null,
      ),
    );
  }
}
