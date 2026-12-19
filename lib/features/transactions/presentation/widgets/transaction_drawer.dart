import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers/period_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/ledger_visuals.dart';
import '../../../../core/utils/formatters.dart';
import '../../../accounts/application/accounts_providers.dart';
import '../../../accounts/domain/cash_account.dart';
import '../../../budgets/application/budgets_providers.dart';
import '../../../budgets/domain/budget.dart';
import '../../../budgets/domain/budget_alert_evaluator.dart';
import '../../application/transactions_providers.dart';
import '../../domain/ledger_transaction.dart';

/// Membuka Floating Right-Side Drawer (desktop/tablet) atau Bottom Sheet (mobile)
/// untuk menambah atau mengubah transaksi sesuai `tambah_transaksi.html`.
Future<bool?> showTransactionDrawer(
  BuildContext context, {
  LedgerTransaction? existing,
  int? initialBudgetId,
  int? initialCategoryId,
  DateTime? initialDate,
}) {
  final width = MediaQuery.sizeOf(context).width;
  if (width >= AppSpacing.tabletBreakpoint) {
    return showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup jendela tambah transaksi',
      barrierColor: AppColors.onSurface.withValues(alpha: 0.30),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, _, _) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 448,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(dialogContext).height - 32,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.onSurface.withValues(alpha: 0.14),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  color: AppColors.surfaceLowest,
                  child: _TransactionDrawerBody(
                    existing: existing,
                    initialBudgetId: initialBudgetId,
                    initialCategoryId: initialCategoryId,
                    initialDate: initialDate,
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, _, child) {
        final offsetAnimation = Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(
            parent: animation,
            curve: const Cubic(0.2, 0, 0, 1),
          ),
        );
        return SlideTransition(position: offsetAnimation, child: child);
      },
    );
  }

  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: AppColors.border),
    ),
    builder: (sheetContext) {
      return FractionallySizedBox(
        heightFactor: 0.92,
        child: _TransactionDrawerBody(
          existing: existing,
          initialBudgetId: initialBudgetId,
          initialCategoryId: initialCategoryId,
          initialDate: initialDate,
        ),
      );
    },
  );
}

class _TransactionDrawerBody extends ConsumerStatefulWidget {
  const _TransactionDrawerBody({
    this.existing,
    this.initialBudgetId,
    this.initialCategoryId,
    this.initialDate,
  });

  final LedgerTransaction? existing;
  final int? initialBudgetId;
  final int? initialCategoryId;
  final DateTime? initialDate;

  @override
  ConsumerState<_TransactionDrawerBody> createState() =>
      _TransactionDrawerBodyState();
}

class _TransactionDrawerBodyState
    extends ConsumerState<_TransactionDrawerBody> {
  static final NumberFormat _idrFormat = NumberFormat('#,##0', 'id_ID');

  final _formKey = GlobalKey<FormState>();
  final _amountFocusNode = FocusNode();
  late final TextEditingController _amountController;
  late final TextEditingController _descriptionController;

  late TransactionType _type;
  int? _selectedCategoryId;
  int? _selectedAccountId;
  int? _selectedBudgetId;
  bool _hasAutoSelectedAccount = false;
  late DateTime _selectedDate;
  String? _localError;
  bool _amountFocused = false;
  final Map<String, List<Budget>> _extraPeriodBudgets = <String, List<Budget>>{};
  final Map<String, List<LedgerTransaction>> _extraPeriodTransactions =
      <String, List<LedgerTransaction>>{};
  final Set<String> _loadingExtraPeriods = <String>{};
  final Set<String> _failedExtraPeriods = <String>{};

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _type = existing?.type ?? TransactionType.expense;
    _selectedCategoryId = existing?.categoryId ?? widget.initialCategoryId;
    _selectedAccountId = existing?.accountId;
    _selectedBudgetId = _type == TransactionType.expense
        ? (existing?.budgetId ?? widget.initialBudgetId)
        : null;
    _hasAutoSelectedAccount = existing != null;
    _selectedDate =
        existing?.transactionDate ?? widget.initialDate ?? DateTime.now();
    _amountController = TextEditingController(
      text: existing != null ? _idrFormat.format(existing.amount.round()) : '',
    );
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');

    _amountFocusNode.addListener(() {
      if (mounted) {
        setState(() => _amountFocused = _amountFocusNode.hasFocus);
      }
    });

    Future<void>.microtask(() => _ensurePeriodDataForDate(_selectedDate));
  }

  Future<void> _ensurePeriodDataForDate(DateTime date) async {
    final activePeriod = ref.read(ledgerPeriodProvider);
    if (date.year == activePeriod.year && date.month == activePeriod.month) {
      return;
    }
    final key = '${date.year}-${date.month}';
    if ((_extraPeriodBudgets.containsKey(key) &&
            _extraPeriodTransactions.containsKey(key)) ||
        _loadingExtraPeriods.contains(key)) {
      return;
    }
    _loadingExtraPeriods.add(key);
    _failedExtraPeriods.remove(key);
    try {
      final results = await Future.wait([
        ref
            .read(budgetsControllerProvider.notifier)
            .fetchBudgetsForPeriod(date.year, date.month),
        ref.read(transactionsRepositoryProvider).fetchTransactions(
              year: date.year,
              month: date.month,
            ),
      ]);
      if (!mounted) return;
      setState(() {
        _loadingExtraPeriods.remove(key);
        _extraPeriodBudgets[key] = results[0] as List<Budget>;
        _extraPeriodTransactions[key] = results[1] as List<LedgerTransaction>;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingExtraPeriods.remove(key);
        _failedExtraPeriods.add(key);
      });
    }
  }

  List<Budget> _budgetsForSelectedDate() {
    final activePeriod = ref.watch(ledgerPeriodProvider);
    if (_selectedDate.year == activePeriod.year &&
        _selectedDate.month == activePeriod.month) {
      return ref.watch(budgetsControllerProvider).budgets;
    }
    final key = '${_selectedDate.year}-${_selectedDate.month}';
    return _extraPeriodBudgets[key] ?? const <Budget>[];
  }

  List<LedgerTransaction> _transactionsForSelectedDate() {
    final activePeriod = ref.read(ledgerPeriodProvider);
    if (_selectedDate.year == activePeriod.year &&
        _selectedDate.month == activePeriod.month) {
      return ref.read(transactionsControllerProvider).transactions;
    }
    final key = '${_selectedDate.year}-${_selectedDate.month}';
    return _extraPeriodTransactions[key] ?? const <LedgerTransaction>[];
  }

  bool _isLoadingBudgetsForSelectedDate(BudgetsState budgetsState) {
    final activePeriod = ref.read(ledgerPeriodProvider);
    if (_selectedDate.year == activePeriod.year &&
        _selectedDate.month == activePeriod.month) {
      return budgetsState.isLoading;
    }
    final key = '${_selectedDate.year}-${_selectedDate.month}';
    return _loadingExtraPeriods.contains(key) ||
        (!_extraPeriodBudgets.containsKey(key) &&
            !_failedExtraPeriods.contains(key));
  }

  @override
  void dispose() {
    _amountFocusNode.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  double _parseAmountText(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    return double.tryParse(digits) ?? 0;
  }

  void _onAmountChanged(String raw) {
    final digitsRaw = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final digits =
        digitsRaw.length > 15 ? digitsRaw.substring(0, 15) : digitsRaw;
    if (digits.isEmpty) {
      if (_amountController.text.isNotEmpty) {
        _amountController.value = const TextEditingValue(text: '');
      }
      setState(() => _localError = null);
      return;
    }
    final numVal = int.tryParse(digits) ?? 0;
    final formatted = numVal > 0 ? _idrFormat.format(numVal) : '';
    if (_amountController.text != formatted) {
      _amountController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    setState(() => _localError = null);
  }

  void _addQuickAmount(int delta) {
    final current = _parseAmountText(_amountController.text).round();
    final next = (current + delta).clamp(0, 999999999999999);
    final formatted = _idrFormat.format(next);
    setState(() {
      _amountController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
      _localError = null;
    });
  }

  void _clearAmount() {
    setState(() {
      _amountController.clear();
      _localError = null;
    });
    _amountFocusNode.requestFocus();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null) {
      final monthChanged = picked.year != _selectedDate.year ||
          picked.month != _selectedDate.month;
      setState(() {
        _selectedDate = picked;
        if (monthChanged) {
          _selectedBudgetId = null;
        }
      });
      if (monthChanged) {
        await _ensurePeriodDataForDate(picked);
      }
    }
  }

  Future<void> _submit(
    List<TransactionCategory> categoriesForType,
    List<Budget> budgetsForDate,
    Map<int, TransactionCategory> categoriesById,
  ) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = _parseAmountText(_amountController.text);
    if (amount <= 0) {
      setState(() => _localError = 'Nominal transaksi harus lebih dari Rp 0.');
      _amountFocusNode.requestFocus();
      return;
    }

    final categoryId = _selectedCategoryId ??
        (categoriesForType.isNotEmpty ? categoriesForType.first.id : null);
    if (categoryId == null) {
      setState(() => _localError = 'Kategori belum tersedia.');
      return;
    }

    setState(() => _localError = null);

    final effectiveBudgetId =
        _type == TransactionType.expense ? _selectedBudgetId : null;

    if (effectiveBudgetId != null) {
      final transactions = _transactionsForSelectedDate();
      final impact = BudgetAlertEvaluator.previewExpenseImpact(
        budgets: budgetsForDate,
        transactions: transactions,
        budgetId: effectiveBudgetId,
        newAmount: amount,
        transactionDate: _selectedDate,
        editingExisting: widget.existing,
      );

      if (impact != null && impact.triggersOverbudgetWarning) {
        final budgetName = impact.after.budget.displayName(categoriesById);
        final proceed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              'Peringatan Overbudget',
              style: AppTypography.headlineSm(color: AppColors.onTintRed),
            ),
            content: Text(
              'Transaksi ini membuat anggaran "$budgetName" mencapai '
              '${impact.after.percentageRounded}% '
              '(${CurrencyFormatter.formatIdr(impact.after.spentAmount)} / '
              '${CurrencyFormatter.formatIdr(impact.after.budget.limitAmount)}). '
              'Tetap simpan transaksi?',
              style: AppTypography.bodyMd(),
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
                child: const Text('Tetap Simpan'),
              ),
            ],
          ),
        );
        if (proceed != true || !mounted) return;
      }
    }

    final ok = await ref
        .read(transactionsControllerProvider.notifier)
        .saveTransaction(
          editingId: widget.existing?.id,
          categoryId: categoryId,
          type: _type,
          amount: amount,
          transactionDate: _selectedDate,
          description: _descriptionController.text,
          accountId: _selectedAccountId,
          budgetId: effectiveBudgetId,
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
    final budgetsState = ref.watch(budgetsControllerProvider);
    final budgetsForDate = _budgetsForSelectedDate();
    final categoriesForType = txState.categoriesForType(_type);
    final activeAccounts = accountsState.accounts
        .where((a) => a.isActive)
        .toList(growable: false);

    if (categoriesForType.isNotEmpty &&
        (_selectedCategoryId == null ||
            !categoriesForType.any((c) => c.id == _selectedCategoryId))) {
      _selectedCategoryId = categoriesForType.first.id;
    }

    if (!_hasAutoSelectedAccount && activeAccounts.isNotEmpty) {
      _selectedAccountId = activeAccounts.first.id;
      _hasAutoSelectedAccount = true;
    } else if (_selectedAccountId != null &&
        !activeAccounts.any((a) => a.id == _selectedAccountId)) {
      _selectedAccountId = null;
    }

    if (_selectedBudgetId != null &&
        !_isLoadingBudgetsForSelectedDate(budgetsState) &&
        !budgetsForDate.any((b) => b.id == _selectedBudgetId)) {
      _selectedBudgetId = null;
    }

    final selectedBudget = _selectedBudgetId == null
        ? null
        : budgetsForDate.where((b) => b.id == _selectedBudgetId).firstOrNull;

    final isEdit = widget.existing != null;
    final parsedAmount = _parseAmountText(_amountController.text);
    final isCompactMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.tabletBreakpoint;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).pop(false);
        },
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isCompactMobile)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.outline,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                ),
              ),
            ),
          // Header (56px mobile / 64px desktop)
          Container(
            height: isCompactMobile ? 56 : 64,
            padding: EdgeInsets.symmetric(horizontal: isCompactMobile ? 16 : 20),
            decoration: const BoxDecoration(
              color: AppColors.surfaceLowest,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.tintBlue,
                    borderRadius: AppBorders.controlRadius,
                  ),
                  child: const Icon(
                    Icons.add_card_outlined,
                    size: 18,
                    color: AppColors.onTintBlue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isEdit ? 'Ubah Transaksi' : 'Tambah Transaksi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleMd(),
                  ),
                ),
                Material(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.controlRadius,
                  child: InkWell(
                    onTap: () => Navigator.of(context).pop(false),
                    borderRadius: AppBorders.controlRadius,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        borderRadius: AppBorders.controlRadius,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Icon(
                        Icons.close,
                        size: 20,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Body
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isCompactMobile ? 16 : 20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Jenis Transaksi
                    Text('Jenis Transaksi', style: AppTypography.labelMd()),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: _TypeToggleButton(
                            label: 'Pengeluaran',
                            icon: Icons.arrow_upward,
                            selected: _type == TransactionType.expense,
                            activeBg: AppColors.tintRed,
                            borderColor: AppColors.googleRed,
                            fgColor: AppColors.onTintRed,
                            onTap: () => setState(() {
                              _type = TransactionType.expense;
                              _selectedCategoryId = null;
                            }),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _TypeToggleButton(
                            label: 'Pemasukan',
                            icon: Icons.arrow_downward,
                            selected: _type == TransactionType.income,
                            activeBg: AppColors.tintGreen,
                            borderColor: AppColors.googleGreen,
                            fgColor: AppColors.onTintGreen,
                            onTap: () => setState(() {
                              _type = TransactionType.income;
                              _selectedCategoryId = null;
                              _selectedBudgetId = null;
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // 2. Nominal
                    Text('Nominal', style: AppTypography.labelMd()),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: _amountFocused
                                ? AppColors.primary
                                : AppColors.outlineVariant,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            'Rp',
                            style: AppTypography.titleLg(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: _amountController,
                              focusNode: _amountFocusNode,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(15),
                              ],
                              onChanged: _onAmountChanged,
                              style: AppTypography.headlineLg(),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: false,
                                hintText: '0',
                                hintStyle: AppTypography.headlineLg(
                                  color: AppColors.outlineVariant,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                errorBorder: InputBorder.none,
                                focusedErrorBorder: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _QuickAmtChip(
                          label: '+10 rb',
                          onTap: () => _addQuickAmount(10000),
                        ),
                        _QuickAmtChip(
                          label: '+25 rb',
                          onTap: () => _addQuickAmount(25000),
                        ),
                        _QuickAmtChip(
                          label: '+50 rb',
                          onTap: () => _addQuickAmount(50000),
                        ),
                        _QuickAmtChip(
                          label: '+100 rb',
                          onTap: () => _addQuickAmount(100000),
                        ),
                        _QuickAmtChip(
                          label: 'Reset',
                          isReset: true,
                          onTap: _clearAmount,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // 3. Kategori
                    Text('Kategori', style: AppTypography.labelMd()),
                    const SizedBox(height: 8),
                    if (categoriesForType.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppBorders.controlRadius,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          'Belum ada kategori untuk jenis transaksi ini.',
                          style: AppTypography.bodySm(),
                        ),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (var i = 0; i < categoriesForType.length; i++)
                            () {
                              final cat = categoriesForType[i];
                              final selected = _selectedCategoryId == cat.id;
                              final visual = LedgerVisuals.forCategoryName(
                                cat.name,
                                type: _type,
                                fallbackIndex: i,
                              );
                              return Material(
                                color: selected
                                    ? visual.tint
                                    : AppColors.surfaceLowest,
                                borderRadius: BorderRadius.circular(9999),
                                child: InkWell(
                                  onTap: () => setState(
                                    () => _selectedCategoryId = cat.id,
                                  ),
                                  borderRadius: BorderRadius.circular(9999),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(9999),
                                      border: Border.all(
                                        color: visual.accent,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          visual.icon,
                                          size: 16,
                                          color: visual.onTint,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          cat.name,
                                          style: AppTypography.labelMd(
                                            color: visual.onTint,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }(),
                        ],
                      ),
                    const SizedBox(height: 18),

                    // 4. Sumber Dana (Grid 3 kolom)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Sumber Dana', style: AppTypography.labelMd()),
                        if (_selectedAccountId != null)
                          InkWell(
                            onTap: () =>
                                setState(() => _selectedAccountId = null),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: Text(
                                'Tanpa akun',
                                style: AppTypography.labelSm(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (activeAccounts.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppBorders.controlRadius,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          'Belum ada akun kas aktif (transaksi dicatat manual umum).',
                          style: AppTypography.bodySm(),
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final itemWidth = (constraints.maxWidth - 16) / 3;
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final acc in activeAccounts)
                                SizedBox(
                                  width: itemWidth,
                                  child: _AccountGridOption(
                                    account: acc,
                                    selected: _selectedAccountId == acc.id,
                                    onTap: () => setState(() {
                                      _selectedAccountId =
                                          _selectedAccountId == acc.id
                                              ? null
                                              : acc.id;
                                    }),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),

                    // 4b. Anggaran (Opsional, khusus Pengeluaran)
                    if (_type == TransactionType.expense) ...[
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Anggaran (Opsional)',
                            style: AppTypography.labelMd(),
                          ),
                          if (_selectedBudgetId != null)
                            InkWell(
                              onTap: () =>
                                  setState(() => _selectedBudgetId = null),
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Text(
                                  'Tanpa anggaran',
                                  style: AppTypography.labelSm(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (budgetsForDate.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: AppBorders.controlRadius,
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            'Belum ada anggaran untuk ${DateFormatter.formatMonthYearShort(_selectedDate.year, _selectedDate.month)}.',
                            style: AppTypography.bodySm(),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _BudgetChoiceChip(
                              label: 'Tanpa anggaran',
                              icon: Icons.block_outlined,
                              selected: _selectedBudgetId == null,
                              onTap: () =>
                                  setState(() => _selectedBudgetId = null),
                            ),
                            for (final b in budgetsForDate)
                              _BudgetChoiceChip(
                                label: b.displayName(txState.categoriesById),
                                icon: Icons.pie_chart_outline,
                                selected: _selectedBudgetId == b.id,
                                onTap: () => setState(() {
                                  _selectedBudgetId =
                                      _selectedBudgetId == b.id ? null : b.id;
                                }),
                              ),
                          ],
                        ),
                      if (selectedBudget != null)
                        _BudgetImpactBox(
                          impact: BudgetAlertEvaluator.previewExpenseImpact(
                            budgets: budgetsForDate,
                            transactions: _transactionsForSelectedDate(),
                            budgetId: selectedBudget.id,
                            newAmount: parsedAmount,
                            transactionDate: _selectedDate,
                            editingExisting: widget.existing,
                          ),
                          budgetName:
                              selectedBudget.displayName(txState.categoriesById),
                        ),
                    ],

                    const SizedBox(height: 18),

                    // 5. Catatan & Tanggal (2 kolom)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final twoCols = constraints.maxWidth >= 340;
                        final noteField = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Catatan', style: AppTypography.labelMd()),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _descriptionController,
                              style: AppTypography.bodyMd(),
                              decoration: InputDecoration(
                                fillColor: AppColors.surface,
                                hintText: 'Contoh: Makan Siang',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ],
                        );

                        final dateField = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Tanggal', style: AppTypography.labelMd()),
                            const SizedBox(height: 6),
                            Material(
                              color: AppColors.surface,
                              borderRadius: AppBorders.controlRadius,
                              child: InkWell(
                                onTap: _pickDate,
                                borderRadius: AppBorders.controlRadius,
                                child: Container(
                                  height: 44,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: AppBorders.controlRadius,
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          DateFormatter.formatShort(
                                            _selectedDate,
                                          ),
                                          style: AppTypography.bodyMd(),
                                        ),
                                      ),
                                      const Icon(
                                        Icons.calendar_today_outlined,
                                        size: 16,
                                        color: AppColors.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );

                        if (!twoCols) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              noteField,
                              const SizedBox(height: 12),
                              dateField,
                            ],
                          );
                        }

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: noteField),
                            const SizedBox(width: 10),
                            Expanded(child: dateField),
                          ],
                        );
                      },
                    ),

                    if (_localError != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.tintRed,
                          borderRadius: AppBorders.controlRadius,
                          border: Border.all(color: AppColors.googleRed),
                        ),
                        child: Text(
                          _localError!,
                          style: AppTypography.bodySm(
                            color: AppColors.onTintRed,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Footer Actions
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: AppColors.surfaceLowest,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: txState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      'Batal',
                      style: AppTypography.labelMd(color: AppColors.onSurface),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: txState.isSubmitting
                        ? null
                        : () => _submit(
                              categoriesForType,
                              budgetsForDate,
                              txState.categoriesById,
                            ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: txState.isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : const Icon(Icons.check, size: 18),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isEdit ? 'Perbarui Transaksi' : 'Simpan Transaksi',
                        maxLines: 1,
                        style: AppTypography.labelMd(color: AppColors.onPrimary),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeToggleButton extends StatelessWidget {
  const _TypeToggleButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeBg,
    required this.borderColor,
    required this.fgColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color activeBg;
  final Color borderColor;
  final Color fgColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? activeBg : AppColors.surfaceLowest,
      borderRadius: AppBorders.controlRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppBorders.controlRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: AppBorders.controlRadius,
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fgColor),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: AppTypography.labelMd(color: fgColor),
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

class _QuickAmtChip extends StatelessWidget {
  const _QuickAmtChip({
    required this.label,
    required this.onTap,
    this.isReset = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isReset;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isReset ? AppColors.surfaceLowest : AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(9999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            label,
            style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

class _AccountGridOption extends StatelessWidget {
  const _AccountGridOption({
    required this.account,
    required this.selected,
    required this.onTap,
  });

  final CashAccount account;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.tintBlue : AppColors.surfaceLowest,
      borderRadius: AppBorders.controlRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppBorders.controlRadius,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: AppBorders.controlRadius,
            border: Border.all(
              color: selected ? AppColors.googleBlue : AppColors.border,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LedgerVisuals.accountBadge(account, size: 32),
              const SizedBox(height: 6),
              Text(
                account.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.labelMd(color: AppColors.onSurface),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BudgetChoiceChip extends StatelessWidget {
  const _BudgetChoiceChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.tintYellow : AppColors.surfaceLowest,
      borderRadius: BorderRadius.circular(9999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(
              color: selected ? AppColors.googleYellow : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? AppColors.onTintYellow
                    : AppColors.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMd(
                    color:
                        selected ? AppColors.onTintYellow : AppColors.onSurface,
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

class _BudgetImpactBox extends StatelessWidget {
  const _BudgetImpactBox({
    required this.impact,
    required this.budgetName,
  });

  final BudgetImpactPreview? impact;
  final String budgetName;

  @override
  Widget build(BuildContext context) {
    if (impact == null) return const SizedBox.shrink();

    final after = impact!.after;
    final Color bg;
    final Color border;
    final Color fg;
    switch (after.status) {
      case BudgetStatus.safe:
        bg = AppColors.tintGreen;
        border = AppColors.googleGreen;
        fg = AppColors.onTintGreen;
      case BudgetStatus.warning:
        bg = AppColors.tintYellow;
        border = AppColors.googleYellow;
        fg = AppColors.onTintYellow;
      case BudgetStatus.overbudget:
        bg = AppColors.tintRed;
        border = AppColors.googleRed;
        fg = AppColors.onTintRed;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppBorders.controlRadius,
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Anggaran $budgetName',
                    style: AppTypography.labelMd(color: fg),
                  ),
                ),
                Text(
                  '${after.percentageRounded}%',
                  style: AppTypography.labelMd(color: fg),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              after.remainingAmount >= 0
                  ? 'Sisa ${CurrencyFormatter.formatIdr(after.remainingAmount)} dari batas ${CurrencyFormatter.formatIdr(after.budget.limitAmount)}'
                  : 'Overbudget ${CurrencyFormatter.formatIdr(after.remainingAmount.abs())} dari batas ${CurrencyFormatter.formatIdr(after.budget.limitAmount)}',
              style: AppTypography.bodySm(color: AppColors.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}
