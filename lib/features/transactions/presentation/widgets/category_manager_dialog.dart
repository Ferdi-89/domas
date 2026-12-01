import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/brutalist_badge.dart';
import '../../../../core/widgets/brutalist_button.dart';
import '../../../../core/widgets/brutalist_input.dart';
import '../../application/transactions_providers.dart';
import '../../domain/ledger_transaction.dart';

/// Dialog manajemen kategori transaksi (`UC-04` - `UC-08`) dengan proteksi kategori sistem.
class CategoryManagerDialog extends ConsumerStatefulWidget {
  const CategoryManagerDialog({super.key});

  @override
  ConsumerState<CategoryManagerDialog> createState() =>
      _CategoryManagerDialogState();
}

class _CategoryManagerDialogState extends ConsumerState<CategoryManagerDialog> {
  final _nameController = TextEditingController();
  TransactionType _newType = TransactionType.expense;
  int? _editingId;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submitCategory() async {
    final ok = await ref
        .read(transactionsControllerProvider.notifier)
        .saveCustomCategory(
          editingId: _editingId,
          name: _nameController.text,
          type: _newType,
        );
    if (ok) {
      setState(() {
        _editingId = null;
        _nameController.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(transactionsControllerProvider);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'KELOLA KATEGORI TRANSAKSI',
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
              if (_editingId == null) ...[
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('PENGELUARAN'),
                      selected: _newType == TransactionType.expense,
                      onSelected: (_) =>
                          setState(() => _newType = TransactionType.expense),
                      shape: AppBorders.zeroShape,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    ChoiceChip(
                      label: const Text('PEMASUKAN'),
                      selected: _newType == TransactionType.income,
                      onSelected: (_) =>
                          setState(() => _newType = TransactionType.income),
                      shape: AppBorders.zeroShape,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: BrutalistInput(
                      controller: _nameController,
                      label: _editingId == null
                          ? 'Tambah Kategori Kustom'
                          : 'Ubah Nama Kategori',
                      hintText: 'Contoh: Praktikum Lab',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  BrutalistButton(
                    label: _editingId == null ? 'TAMBAH' : 'SIMPAN',
                    compact: true,
                    isLoading: state.isSubmitting,
                    onPressed: _submitCategory,
                  ),
                  if (_editingId != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    BrutalistButton(
                      label: 'BATAL',
                      variant: BrutalistButtonVariant.secondary,
                      compact: true,
                      onPressed: () => setState(() {
                        _editingId = null;
                        _nameController.clear();
                      }),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: ListView.separated(
                  itemCount: state.categories.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final cat = state.categories[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(cat.name, style: AppTypography.labelLg()),
                                Text(
                                  cat.type.upperLabel,
                                  style: AppTypography.labelSm(
                                    color: cat.type == TransactionType.income
                                        ? AppColors.safeGreen
                                        : AppColors.dangerRed,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (cat.isSystem)
                            const BrutalistBadge(
                              label: 'SISTEM',
                              tone: BrutalistBadgeTone.neutral,
                              compact: true,
                            )
                          else ...[
                            IconButton(
                              onPressed: () => setState(() {
                                _editingId = cat.id;
                                _newType = cat.type;
                                _nameController.text = cat.name;
                              }),
                              tooltip: 'Ubah kategori',
                              icon: const Icon(Icons.edit_outlined, size: 18),
                            ),
                            IconButton(
                              onPressed: state.isSubmitting
                                  ? null
                                  : () => ref
                                      .read(transactionsControllerProvider
                                          .notifier)
                                      .deleteCustomCategory(cat.id),
                              tooltip: 'Hapus kategori',
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: AppColors.dangerRed,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
