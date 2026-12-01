import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/brutalist_button.dart';
import '../../../../core/widgets/brutalist_input.dart';
import '../../../../core/widgets/mascot_widget.dart';
import '../../../accounts/application/accounts_providers.dart';
import '../../../budgets/application/budgets_providers.dart';
import '../../../budgets/domain/budget.dart';
import '../../../budgets/domain/budget_alert_evaluator.dart';
import '../../application/transactions_providers.dart';
import '../../domain/ledger_transaction.dart';

/// Membuka Slide-Over Drawer (desktop) atau Bottom Sheet (mobile) untuk mencatat
/// atau mengubah transaksi (`UC-05`, `UC-06`, `UC-07`).
Future<bool?> showTransactionDrawer(
  BuildContext context, {
  LedgerTransaction? existing,
}) {
  final width = MediaQuery.sizeOf(context).width;
  if (width >= AppSpacing.tabletBreakpoint) {
    return showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup Form Transaksi',
      barrierColor: AppColors.primary.withValues(alpha: 0.25),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, _, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: AppColors.surfaceLowest,
            shape: const RoundedRectangleBorder(
              borderRadius: AppBorders.zeroRadius,
              side: BorderSide(color: AppColors.primary, width: 1),
            ),
            child: SizedBox(
              width: 440,
              height: MediaQuery.sizeOf(dialogContext).height,
              child: SafeArea(
                child: _TransactionDrawerBody(existing: existing),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, _, child) {
        final offsetAnimation = Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut));
        return SlideTransition(position: offsetAnimation, child: child);
      },
    );
  }

  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return FractionallySizedBox(
        heightFactor: 0.92,
        child: _TransactionDrawerBody(existing: existing),
      );
    },
  );
}

class _TransactionDrawerBody extends ConsumerStatefulWidget {
  const _TransactionDrawerBody({this.existing});

  final LedgerTransaction? existing;

  @override
  ConsumerState<_TransactionDrawerBody> createState() =>
      _TransactionDrawerBodyState();
}

class _TransactionDrawerBodyState
    extends ConsumerState<_TransactionDrawerBody> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _descriptionController;

  late TransactionType _type;
  int? _selectedCategoryId;
  int? _selectedAccountId;
  late DateTime _selectedDate;
  String? _localError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _type = existing?.type ?? TransactionType.expense;
    _selectedCategoryId = existing?.categoryId;
    _selectedAccountId = existing?.accountId;
    _selectedDate = existing?.transactionDate ?? DateTime.now();
    _amountController = TextEditingController(
      text: existing != null ? existing.amount.round().toString() : '',
    );
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _addQuickAmount(int delta) {
    final current = int.tryParse(_amountController.text.trim()) ?? 0;
    final next = current + delta;
    setState(() {
      _amountController.text = next.toString();
      _localError = null;
    });
  }

  void _clearAmount() {
    setState(() {
      _amountController.clear();
      _localError = null;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit(List<TransactionCategory> categoriesForType) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    if (amount <= 0) {
      setState(() => _localError = 'Nominal transaksi harus lebih dari Rp 0.');
      return;
    }

    final categoryId = _selectedCategoryId ??
        (categoriesForType.isNotEmpty ? categoriesForType.first.id : null);
    if (categoryId == null) {
      setState(() => _localError = 'Kategori belum tersedia.');
      return;
    }

    setState(() => _localError = null);

    if (_type == TransactionType.expense) {
      final budgets = ref.read(budgetsControllerProvider).budgets;
      final transactions = ref.read(transactionsControllerProvider).transactions;
      final impact = BudgetAlertEvaluator.previewExpenseImpact(
        budgets: budgets,
        transactions: transactions,
        categoryId: categoryId,
        newAmount: amount,
        transactionDate: _selectedDate,
        editingExisting: widget.existing,
      );

      if (impact != null && impact.triggersOverbudgetWarning) {
        final categoryName = categoriesForType
                .where((c) => c.id == categoryId)
                .firstOrNull
                ?.name ??
            'Kategori';
        final proceed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              'PERINGATAN OVERBUDGET',
              style: AppTypography.headlineSm(color: AppColors.dangerRed),
            ),
            content: Text(
              'Transaksi ini membuat pengeluaran "$categoryName" mencapai '
              '${impact.after.percentageRounded}% '
              '(${CurrencyFormatter.formatIdr(impact.after.spentAmount)} / '
              '${CurrencyFormatter.formatIdr(impact.after.budget.limitAmount)}). '
              'Tetap simpan transaksi?',
              style: AppTypography.bodyMd(color: AppColors.onSurface),
            ),
            actions: [
              BrutalistButton(
                label: 'BATAL',
                variant: BrutalistButtonVariant.secondary,
                compact: true,
                onPressed: () => Navigator.of(dialogContext).pop(false),
              ),
              BrutalistButton(
                label: 'TETAP SIMPAN',
                variant: BrutalistButtonVariant.danger,
                compact: true,
                onPressed: () => Navigator.of(dialogContext).pop(true),
              ),
            ],
          ),
        );
        if (proceed != true || !mounted) return;
      }
    }

    final ok =
        await ref.read(transactionsControllerProvider.notifier).saveTransaction(
              editingId: widget.existing?.id,
              categoryId: categoryId,
              type: _type,
              amount: amount,
              transactionDate: _selectedDate,
              description: _descriptionController.text,
              accountId: _selectedAccountId,
            );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      final err = ref.read(transactionsControllerProvider).errorMessage;
      if (err != null) {
        setState(() => _localError = err);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final txState = ref.watch(transactionsControllerProvider);
    final accountsState = ref.watch(accountsControllerProvider);
    final categoriesForType = txState.categoriesForType(_type);
    final activeAccounts = accountsState.accounts
        .where((a) => a.isActive)
        .toList(growable: false);

    if (categoriesForType.isNotEmpty &&
        (_selectedCategoryId == null ||
            !categoriesForType.any((c) => c.id == _selectedCategoryId))) {
      _selectedCategoryId = categoriesForType.first.id;
    }
    if (_selectedAccountId != null &&
        !activeAccounts.any((a) => a.id == _selectedAccountId)) {
      _selectedAccountId = null;
    }

    final isEdit = widget.existing != null;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).pop(false);
        },
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(
              color: AppColors.surfaceLowest,
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          isEdit ? 'UBAH TRANSAKSI' : 'CATAT TRANSAKSI',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.headlineMd(),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        color: AppColors.surface,
                        child: Text(
                          '[ESC]',
                          style: AppTypography.labelSm(
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.of(context).pop(false),
                  child: Container(
                    width: 36,
                    height: 36,
                    color: AppColors.surface,
                    alignment: Alignment.center,
                    child: const Icon(Icons.close, size: 18),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      color: AppColors.surface,
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ModeTabButton(
                              label: 'PENGELUARAN',
                              icon: Icons.arrow_downward,
                              isSelected: _type == TransactionType.expense,
                              onTap: () => setState(() {
                                _type = TransactionType.expense;
                                _selectedCategoryId = null;
                              }),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: _ModeTabButton(
                              label: 'PEMASUKAN',
                              icon: Icons.arrow_upward,
                              isSelected: _type == TransactionType.income,
                              onTap: () => setState(() {
                                _type = TransactionType.income;
                                _selectedCategoryId = null;
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      color: AppColors.surface,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'NOMINAL (IDR)',
                                style: AppTypography.labelSm(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                'Mata Uang: IDR',
                                style: AppTypography.labelSm(
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          BrutalistInput(
                            controller: _amountController,
                            hintText: '45000',
                            prefixText: 'Rp',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            validator: (value) {
                              final parsed =
                                  double.tryParse((value ?? '').trim()) ?? 0;
                              if (parsed <= 0) {
                                return 'Nominal harus lebih dari Rp 0.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              Expanded(
                                child: _QuickAddChip(
                                  label: '+10RB',
                                  onTap: () => _addQuickAmount(10000),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: _QuickAddChip(
                                  label: '+50RB',
                                  onTap: () => _addQuickAmount(50000),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: _QuickAddChip(
                                  label: '+100RB',
                                  onTap: () => _addQuickAmount(100000),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              _QuickAddChip(
                                label: 'C',
                                isDanger: true,
                                onTap: _clearAmount,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'KATEGORI TRANSAKSI',
                          style: AppTypography.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          'Wajib',
                          style:
                              AppTypography.labelSm(color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (categoriesForType.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        color: AppColors.surface,
                        child: Text(
                          'Belum ada kategori untuk tipe ini.',
                          style: AppTypography.bodySm(),
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final itemWidth =
                              (constraints.maxWidth - AppSpacing.xs) / 2;
                          return Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: categoriesForType.map((cat) {
                              final selected = _selectedCategoryId == cat.id;
                              return SizedBox(
                                width: itemWidth,
                                child: InkWell(
                                  onTap: () => setState(
                                    () => _selectedCategoryId = cat.id,
                                  ),
                                  borderRadius: AppBorders.zeroRadius,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.md,
                                      vertical: 10,
                                    ),
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.surface,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            cat.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.labelSm(
                                              color: selected
                                                  ? AppColors.onPrimary
                                                  : AppColors.primary,
                                            ).copyWith(
                                              fontWeight: selected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                        if (selected) ...[
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.check,
                                            size: 14,
                                            color: AppColors.onPrimary,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(growable: false),
                          );
                        },
                      ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'TANGGAL TRANSAKSI',
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    InkWell(
                      onTap: _pickDate,
                      child: Container(
                        height: AppSpacing.inputMinHeight,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          border: Border.all(color: AppColors.border, width: 1),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 16,
                              color: AppColors.onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                DateFormatter.formatShort(_selectedDate),
                                style: AppTypography.bodyMd(
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.expand_more,
                              size: 18,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'SUMBER DANA / DOMPET',
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    DropdownButtonFormField<int?>(
                      initialValue: _selectedAccountId,
                      isExpanded: true,
                      decoration: const InputDecoration(),
                      items: [
                        DropdownMenuItem<int?>(
                          value: null,
                          child: Text(
                            'Tanpa akun kas (manual tunai umum)',
                            style: AppTypography.bodySm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        ...activeAccounts.map(
                          (acc) => DropdownMenuItem<int?>(
                            value: acc.id,
                            child: Text(
                              '${acc.name} (${CurrencyFormatter.formatIdr(acc.balance)})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySm(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _selectedAccountId = value),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    BrutalistInput(
                      controller: _descriptionController,
                      label: 'Catatan Tambahan (Opsional)',
                      hintText: 'Contoh: Warteg Bahari - Makan Siang',
                      maxLines: 2,
                    ),
                    if (_type == TransactionType.expense &&
                        _selectedCategoryId != null)
                      _BudgetImpactBox(
                        impact: BudgetAlertEvaluator.previewExpenseImpact(
                          budgets:
                              ref.watch(budgetsControllerProvider).budgets,
                          transactions: txState.transactions,
                          categoryId: _selectedCategoryId!,
                          newAmount:
                              double.tryParse(_amountController.text.trim()) ??
                                  0,
                          transactionDate: _selectedDate,
                          editingExisting: widget.existing,
                        ),
                        categoryName: categoriesForType
                                .where((c) => c.id == _selectedCategoryId)
                                .firstOrNull
                                ?.name ??
                            'Kategori',
                      ),
                    if (_localError != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.dangerRedTint,
                          border: Border.all(
                            color: AppColors.dangerRed,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          _localError!,
                          style: AppTypography.bodySm(
                            color: AppColors.dangerRed,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.md,
            ),
            decoration: const BoxDecoration(
              color: AppColors.surfaceLowest,
              border: Border(
                top: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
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
                BrutalistButton(
                  label: isEdit ? 'PERBARUI TRANSAKSI' : 'SIMPAN TRANSAKSI',
                  trailingTag: '[ENTER]',
                  expand: true,
                  isLoading: txState.isSubmitting,
                  onPressed: () => _submit(categoriesForType),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'ESC untuk batal',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelSm(color: AppColors.inkMuted),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        'Tersinkronisasi ke Saldo Akun',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: AppTypography.labelSm(color: AppColors.inkMuted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        color: isSelected ? AppColors.primary : AppColors.surfaceLowest,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? AppColors.onPrimary : AppColors.primary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: AppTypography.labelLg(
                color: isSelected ? AppColors.onPrimary : AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddChip extends StatelessWidget {
  const _QuickAddChip({
    required this.label,
    required this.onTap,
    this.isDanger = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceLowest,
          border: Border.all(color: AppColors.border, width: 1),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: AppTypography.labelSm(
            color: isDanger ? AppColors.dangerRed : AppColors.primary,
          ).copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _BudgetImpactBox extends StatelessWidget {
  const _BudgetImpactBox({
    required this.impact,
    required this.categoryName,
  });

  final BudgetImpactPreview? impact;
  final String categoryName;

  @override
  Widget build(BuildContext context) {
    final preview = impact;
    if (preview == null) return const SizedBox.shrink();

    final isOver = preview.after.status == BudgetStatus.overbudget;
    final isWarn = preview.after.status == BudgetStatus.warning;
    final borderColor = isOver
        ? AppColors.dangerRed
        : (isWarn ? AppColors.warningAmber : AppColors.border);
    final accentColor = isOver
        ? AppColors.dangerRed
        : (isWarn ? AppColors.warningAmber : AppColors.primary);

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isOver ? AppColors.dangerRedTint : AppColors.surface,
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Terhubung Budget $categoryName (${preview.after.status.label} • ${preview.after.percentageRounded}%)',
              style: AppTypography.labelLg(color: accentColor),
            ),
            const SizedBox(height: 4),
            Text(
              'Sisa alokasi: ${CurrencyFormatter.formatIdr(preview.before.remainingAmount)} -> ${CurrencyFormatter.formatIdr(preview.after.remainingAmount)}',
              style: AppTypography.bodySm(color: AppColors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
