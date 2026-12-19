import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/ledger_visuals.dart';
import '../../application/transactions_providers.dart';
import '../../domain/ledger_transaction.dart';

/// Dialog manajemen kategori transaksi (`UC-04` - `UC-08`) bergaya Minimalis Modern DOMAS.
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
      backgroundColor: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.cardRadius,
        side: const BorderSide(color: AppColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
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
                      Icons.category_outlined,
                      size: 18,
                      color: AppColors.onTintBlue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Kelola Kategori Transaksi',
                      style: AppTypography.headlineSm(),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      ref
                          .read(transactionsControllerProvider.notifier)
                          .clearMessages();
                      Navigator.of(context).pop();
                    },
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
              if (state.errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.tintRed,
                    borderRadius: AppBorders.controlRadius,
                    border: Border.all(color: AppColors.googleRed),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 16,
                        color: AppColors.onTintRed,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.errorMessage!,
                          style: AppTypography.bodySm(
                            color: AppColors.onTintRed,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (_editingId == null) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _TypePillChip(
                      label: 'Pengeluaran',
                      selected: _newType == TransactionType.expense,
                      activeBg: AppColors.tintRed,
                      activeBorder: AppColors.googleRed,
                      activeFg: AppColors.onTintRed,
                      onTap: () =>
                          setState(() => _newType = TransactionType.expense),
                    ),
                    _TypePillChip(
                      label: 'Pemasukan',
                      selected: _newType == TransactionType.income,
                      activeBg: AppColors.tintGreen,
                      activeBorder: AppColors.googleGreen,
                      activeFg: AppColors.onTintGreen,
                      onTap: () =>
                          setState(() => _newType = TransactionType.income),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              Text(
                _editingId == null
                    ? 'Tambah Kategori Kustom'
                    : 'Ubah Nama Kategori',
                style: AppTypography.labelMd(),
              ),
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, constraints) {
                  final stackActions =
                      _editingId != null && constraints.maxWidth < 360;
                  final nameField = TextField(
                    controller: _nameController,
                    style: AppTypography.bodyMd(),
                    decoration: const InputDecoration(
                      hintText: 'Contoh: Praktikum Lab',
                    ),
                    onSubmitted: (_) {
                      if (!state.isSubmitting) _submitCategory();
                    },
                  );
                  final submitBtn = FilledButton(
                    onPressed: state.isSubmitting ? null : _submitCategory,
                    child: Text(_editingId == null ? 'Tambah' : 'Simpan'),
                  );
                  final cancelBtn = _editingId != null
                      ? OutlinedButton(
                          onPressed: () {
                            ref
                                .read(transactionsControllerProvider.notifier)
                                .clearMessages();
                            setState(() {
                              _editingId = null;
                              _nameController.clear();
                            });
                          },
                          child: const Text('Batal'),
                        )
                      : null;

                  if (stackActions) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        nameField,
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            ?cancelBtn,
                            if (cancelBtn != null) const SizedBox(width: 8),
                            submitBtn,
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: nameField),
                      const SizedBox(width: 8),
                      submitBtn,
                      if (cancelBtn != null) ...[
                        const SizedBox(width: 6),
                        cancelBtn,
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppBorders.controlRadius,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: state.categories.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (context, index) {
                      final cat = state.categories[index];
                      final visual = LedgerVisuals.forCategoryName(
                        cat.name,
                        type: cat.type,
                        fallbackIndex: index,
                      );
                      final isIncome = cat.type == TransactionType.income;

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: visual.tint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                visual.icon,
                                size: 17,
                                color: visual.onTint,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(cat.name, style: AppTypography.titleSm()),
                                  const SizedBox(height: 2),
                                  Text(
                                    cat.type.label,
                                    style: AppTypography.labelSm(
                                      color: isIncome
                                          ? AppColors.onTintGreen
                                          : AppColors.onTintRed,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (cat.isSystem)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                child: Text(
                                  'Sistem',
                                  style: AppTypography.labelSm(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              )
                            else ...[
                              IconButton(
                                onPressed: () => setState(() {
                                  _editingId = cat.id;
                                  _newType = cat.type;
                                  _nameController.text = cat.name;
                                }),
                                tooltip: 'Ubah kategori',
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppColors.onSurfaceVariant,
                                ),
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
                                  color: AppColors.onTintRed,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypePillChip extends StatelessWidget {
  const _TypePillChip({
    required this.label,
    required this.selected,
    required this.activeBg,
    required this.activeBorder,
    required this.activeFg,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeBg;
  final Color activeBorder;
  final Color activeFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? activeBg : AppColors.surfaceLowest,
      borderRadius: BorderRadius.circular(9999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(
              color: selected ? activeBorder : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.labelMd(
              color: selected ? activeFg : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
