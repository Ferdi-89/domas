import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_badge.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_card.dart';
import '../../../core/widgets/brutalist_checkbox.dart';
import '../../../core/widgets/mascot_widget.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../budgets/application/budgets_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../application/shopping_lists_providers.dart';
import '../domain/shopping_list.dart';
import 'purchase_confirm_dialog.dart';
import 'shopping_list_form_dialog.dart';

/// Panel kanan Daftar Belanja Terhubung pada halaman Anggaran & Belanja (`03_anggaran_belanja`, `UC-15` - `UC-20`).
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
      // Idempoten: item yang sudah dibeli tidak boleh memicu transaksi ganda.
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
    final transactions = ref.read(transactionsControllerProvider).transactions;

    final confirmData = await showDialog<PurchaseConfirmData>(
      context: context,
      builder: (_) => PurchaseConfirmDialog(
        item: item,
        list: activeList,
        categoryName: categoryName,
        activeAccounts: activeAccounts,
        budgets: budgets,
        transactions: transactions,
      ),
    );
    if (confirmData == null) return;

    await ref.read(shoppingListsControllerProvider.notifier).markPurchased(
          item: item,
          actualPrice: confirmData.actualPrice,
          accountId: confirmData.accountId,
          categoryName: categoryName,
        );
  }

  Future<void> _confirmDeleteList(ShoppingList list) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('HAPUS DAFTAR BELANJA?', style: AppTypography.headlineSm()),
        content: Text(
          'Hapus "${list.title}" beserta seluruh item di dalamnya?',
          style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
        ),
        actions: [
          BrutalistButton(
            label: 'BATAL',
            variant: BrutalistButtonVariant.secondary,
            compact: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          BrutalistButton(
            label: 'HAPUS',
            variant: BrutalistButtonVariant.danger,
            compact: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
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
    final nameController = TextEditingController(text: item.name);
    final priceController = TextEditingController(
      text: item.estimatedPrice.round().toString(),
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('UBAH ITEM BELANJA', style: AppTypography.headlineSm()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Nama Barang'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: priceController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Estimasi Harga (Rp)',
              ),
            ),
          ],
        ),
        actions: [
          BrutalistButton(
            label: 'BATAL',
            variant: BrutalistButtonVariant.secondary,
            compact: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          BrutalistButton(
            label: 'SIMPAN',
            compact: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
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
    final activeList = state.activeList;
    final activeItems = state.activeItems;
    final summary = state.activeSummary;

    final categoryName = activeList != null
        ? (categoriesById[activeList.categoryId]?.name ??
            'Kategori #${activeList.categoryId}')
        : '-';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 1),
            ),
          ),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.shopping_cart_checkout_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: activeList != null && state.lists.length > 1
                        ? DropdownButton<int>(
                            value: activeList.id,
                            underline: const SizedBox.shrink(),
                            style: AppTypography.headlineSm(),
                            items: state.lists
                                .map(
                                  (list) => DropdownMenuItem<int>(
                                    value: list.id,
                                    child: Text(
                                      list.title.toUpperCase(),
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
                            activeList?.title.toUpperCase() ?? 'DAFTAR BELANJA',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.headlineSm(),
                          ),
                  ),
                ],
              ),
              if (activeList != null)
                Wrap(
                  spacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    BrutalistBadge(
                      label: 'TERHUBUNG: ${categoryName.toUpperCase()}',
                      tone: BrutalistBadgeTone.neutral,
                      compact: true,
                    ),
                    IconButton(
                      onPressed: () => showShoppingListFormDialog(
                        context,
                        ref,
                        existing: activeList,
                      ),
                      tooltip: 'Ubah daftar belanja',
                      icon: const Icon(Icons.edit_outlined, size: 17),
                    ),
                    IconButton(
                      onPressed: () => _confirmDeleteList(activeList),
                      tooltip: 'Hapus daftar belanja',
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 17,
                        color: AppColors.dangerRed,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 1),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline,
                size: 16,
                color: AppColors.onSurface,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Item yang dicentang akan otomatis dicatat ke transaksi dan memotong sisa budget kategori terkait secara langsung.',
                  style: AppTypography.bodySm(),
                ),
              ),
            ],
          ),
        ),
        if (state.errorMessage != null)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(
              color: AppColors.dangerRedTint,
              border: Border(
                bottom: BorderSide(color: AppColors.dangerRed, width: 1),
              ),
            ),
            child: Text(
              state.errorMessage!,
              style: AppTypography.bodySm(color: AppColors.dangerRed),
            ),
          ),
        if (state.isLoading && state.lists.isEmpty)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (activeList == null)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: BrutalistCard(
              backgroundColor: AppColors.surface,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  const MascotWidget(
                    mascot: InisiatorMascot.tidur,
                    width: 88,
                    height: 52,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Belum ada daftar belanja terhubung',
                    style: AppTypography.headlineSm(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Buat daftar belanja mingguan/bulanan dan hubungkan ke kategori pengeluaran agar budget terpotong otomatis.',
                    style: AppTypography.bodySm(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  BrutalistButton(
                    label: '+ Buat Daftar Belanja',
                    compact: true,
                    onPressed: () => showShoppingListFormDialog(context, ref),
                  ),
                ],
              ),
            ),
          )
        else ...[
          if (activeItems.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  const MascotWidget(
                    mascot: InisiatorMascot.tidur,
                    width: 72,
                    height: 44,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Belum ada item di "${activeList.title}"',
                    style: AppTypography.bodyMd(
                      color: AppColors.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            ...activeItems.map((item) {
              return Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: item.isPurchased
                      ? AppColors.surface
                      : AppColors.surfaceLowest,
                  border: const Border(
                    bottom: BorderSide(color: AppColors.border, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    BrutalistCheckbox(
                      value: item.isPurchased,
                      onChanged: state.isSubmitting
                          ? null
                          : (_) => _handlePurchaseItem(
                                item,
                                activeList,
                                categoryName,
                              ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyMd(
                              color: item.isPurchased
                                  ? AppColors.inkMuted
                                  : AppColors.primary,
                            ).copyWith(
                              fontWeight: item.isPurchased
                                  ? FontWeight.w400
                                  : FontWeight.w600,
                              decoration: item.isPurchased
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          Text(
                            categoryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      CurrencyFormatter.formatIdr(item.effectivePrice),
                      style: AppTypography.labelSm(
                        color: item.isPurchased
                            ? AppColors.inkMuted
                            : AppColors.primary,
                      ).copyWith(
                        fontWeight: FontWeight.w700,
                        decoration: item.isPurchased
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (item.isPurchased)
                      const BrutalistBadge(
                        label: 'TERCATAT DI TRANSAKSI',
                        tone: BrutalistBadgeTone.safe,
                        compact: true,
                      )
                    else ...[
                      InkWell(
                        onTap: () => _openEditItemDialog(item),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => ref
                            .read(shoppingListsControllerProvider.notifier)
                            .deleteItem(item.id),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.close,
                            size: 16,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Builder(
              builder: (context) {
                final isCompact = MediaQuery.sizeOf(context).width < 600;
                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _newItemNameController,
                        style: AppTypography.bodySm(color: AppColors.primary),
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: '+ Ketik item belanja baru...',
                        ),
                        onSubmitted: (_) => _submitQuickAdd(activeList),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _newItemPriceController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: AppTypography.bodySm(
                                color: AppColors.primary,
                              ),
                              decoration: const InputDecoration(
                                isDense: true,
                                hintText: 'Rp Estimasi',
                              ),
                              onSubmitted: (_) => _submitQuickAdd(activeList),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          BrutalistButton(
                            label: 'SIMPAN',
                            compact: true,
                            isLoading: state.isSubmitting,
                            onPressed: () => _submitQuickAdd(activeList),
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
                        style: AppTypography.bodySm(color: AppColors.primary),
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: '+ Ketik item belanja baru...',
                        ),
                        onSubmitted: (_) => _submitQuickAdd(activeList),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: _newItemPriceController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: AppTypography.bodySm(color: AppColors.primary),
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: 'Rp Estimasi',
                        ),
                        onSubmitted: (_) => _submitQuickAdd(activeList),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    BrutalistButton(
                      label: 'SIMPAN',
                      compact: true,
                      isLoading: state.isSubmitting,
                      onPressed: () => _submitQuickAdd(activeList),
                    ),
                  ],
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            color: AppColors.surface,
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  '${summary.purchasedItems}/${summary.totalItems} ITEM DIBELI',
                  style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
                ),
                Text(
                  'ESTIMASI: ${CurrencyFormatter.formatIdr(summary.totalEstimated)} • AKTUAL: ${CurrencyFormatter.formatIdr(summary.totalPurchasedActual)}',
                  style: AppTypography.labelSm(color: AppColors.primary)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
        if (state.purchaseToastMessage != null)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: Alignment.centerRight,
                  child: MascotWidget(
                    mascot: InisiatorMascot.peeking,
                    width: 44,
                    height: 26,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    border: Border.all(color: AppColors.primary, width: 1),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        color: AppColors.safeGreen,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          state.purchaseToastMessage!,
                          style: AppTypography.bodySm(
                            color: AppColors.onPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      InkWell(
                        onTap: () => ref
                            .read(shoppingListsControllerProvider.notifier)
                            .dismissToast(),
                        child: Text(
                          'TUTUP',
                          style: AppTypography.labelSm(
                            color: AppColors.onPrimary,
                          ).copyWith(
                            decoration: TextDecoration.underline,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
