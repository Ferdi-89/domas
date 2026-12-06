import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_checkbox.dart';
import '../../../core/widgets/brutalist_input.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../application/subscriptions_providers.dart';
import '../domain/subscription.dart';

Future<bool> showSubscriptionFormDialog(
  BuildContext context,
  WidgetRef ref, {
  Subscription? existing,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SubscriptionFormDialog(existing: existing),
  );
  return saved == true;
}

class _SubscriptionFormDialog extends ConsumerStatefulWidget {
  const _SubscriptionFormDialog({this.existing});

  final Subscription? existing;

  @override
  ConsumerState<_SubscriptionFormDialog> createState() =>
      _SubscriptionFormDialogState();
}

class _SubscriptionFormDialogState
    extends ConsumerState<_SubscriptionFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final TextEditingController _dueDayController;
  late final TextEditingController _reminderDaysController;

  late BillingCycle _cycle;
  late DateTime _nextDueDate;
  late bool _isActive;
  int? _selectedCategoryId;
  int? _selectedAccountId;
  String? _localError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final now = DateTime.now();

    _nameController = TextEditingController(text: existing?.serviceName ?? '');
    _amountController = TextEditingController(
      text: existing != null ? existing.amount.round().toString() : '',
    );
    _dueDayController = TextEditingController(
      text: (existing?.dueDay ?? now.day).toString(),
    );
    _reminderDaysController = TextEditingController(
      text: (existing?.reminderDaysBefore ?? 3).toString(),
    );
    _cycle = existing?.billingCycle ?? BillingCycle.monthly;
    _nextDueDate = existing?.nextDueDate ?? DateTime(now.year, now.month, now.day);
    _isActive = existing?.isActive ?? true;
    _selectedCategoryId = existing?.categoryId;
    _selectedAccountId = existing?.accountId;

    if (_selectedCategoryId == null) {
      final expenseCats = ref
          .read(transactionsControllerProvider)
          .categoriesForType(TransactionType.expense);
      _selectedCategoryId = expenseCats.firstOrNull?.id;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _dueDayController.dispose();
    _reminderDaysController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _nextDueDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _nextDueDate = picked;
        _dueDayController.text = picked.day.toString();
      });
    }
  }

  Future<void> _submit() async {
    setState(() => _localError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedCategoryId == null) {
      setState(() => _localError = 'Pilih kategori pengeluaran terlebih dahulu.');
      return;
    }

    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    final dueDay =
        (int.tryParse(_dueDayController.text.trim()) ?? _nextDueDate.day)
            .clamp(1, 31);
    final reminderDays =
        (int.tryParse(_reminderDaysController.text.trim()) ?? 3).clamp(0, 30);

    final ok = await ref
        .read(subscriptionsControllerProvider.notifier)
        .saveSubscription(
          editingId: widget.existing?.id,
          serviceName: _nameController.text.trim(),
          categoryId: _selectedCategoryId!,
          accountId: _selectedAccountId,
          amount: amount,
          billingCycle: _cycle,
          dueDay: dueDay,
          nextDueDate: _nextDueDate,
          reminderDaysBefore: reminderDays,
          isActive: _isActive,
        );

    if (ok && mounted) {
      Navigator.of(context).pop(true);
    } else if (mounted) {
      setState(() {
        _localError =
            ref.read(subscriptionsControllerProvider).errorMessage ??
                'Gagal menyimpan langganan.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final subsState = ref.watch(subscriptionsControllerProvider);
    final expenseCats = ref
        .watch(transactionsControllerProvider)
        .categoriesForType(TransactionType.expense);
    final activeAccounts = ref
        .watch(accountsControllerProvider)
        .accounts
        .where((a) => a.isActive)
        .toList(growable: false);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 700),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              decoration: const BoxDecoration(
                color: AppColors.primary,
                border: Border(
                  bottom: BorderSide(color: AppColors.borderActive, width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? 'TAMBAH LANGGANAN BERKALA'
                          : 'UBAH LANGGANAN BERKALA',
                      style: AppTypography.headlineSm(
                        color: AppColors.onPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: subsState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close, color: AppColors.onPrimary),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_localError != null) ...[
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
                        const SizedBox(height: AppSpacing.md),
                      ],
                      BrutalistInput(
                        controller: _nameController,
                        label: 'Nama Layanan / Tagihan Rutin',
                        hintText: 'Contoh: WiFi Kosan, Spotify Student',
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Nama layanan wajib diisi.'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      BrutalistInput(
                        controller: _amountController,
                        label: 'Nominal Tagihan',
                        prefixText: 'Rp',
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (v) {
                          final val = double.tryParse((v ?? '').trim()) ?? 0;
                          if (val <= 0) return 'Nominal harus lebih dari Rp 0.';
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'KATEGORI PENGELUARAN',
                        style: AppTypography.labelSm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      DropdownButtonFormField<int?>(
                        initialValue: expenseCats.any(
                          (c) => c.id == _selectedCategoryId,
                        )
                            ? _selectedCategoryId
                            : expenseCats.firstOrNull?.id,
                        isExpanded: true,
                        items: expenseCats
                            .map(
                              (c) => DropdownMenuItem<int?>(
                                value: c.id,
                                child: Text(c.name),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (val) =>
                            setState(() => _selectedCategoryId = val),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (activeAccounts.isNotEmpty) ...[
                        Text(
                          'AKUN KAS PEMBAYARAN DEFAULT (OPSIONAL)',
                          style: AppTypography.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        DropdownButtonFormField<int?>(
                          initialValue: activeAccounts.any(
                            (a) => a.id == _selectedAccountId,
                          )
                              ? _selectedAccountId
                              : null,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Pilih saat membayar nanti'),
                            ),
                            ...activeAccounts.map(
                              (a) => DropdownMenuItem<int?>(
                                value: a.id,
                                child: Text(a.name),
                              ),
                            ),
                          ],
                          onChanged: (val) =>
                              setState(() => _selectedAccountId = val),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      Text(
                        'SIKLUS TAGIHAN',
                        style: AppTypography.labelSm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      DropdownButtonFormField<BillingCycle>(
                        initialValue: _cycle,
                        isExpanded: true,
                        items: BillingCycle.values
                            .map(
                              (c) => DropdownMenuItem<BillingCycle>(
                                value: c,
                                child: Text(c.label),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (val) {
                          if (val != null) setState(() => _cycle = val);
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.md,
                        children: [
                          SizedBox(
                            width: 140,
                            child: BrutalistInput(
                              controller: _dueDayController,
                              label: 'Tanggal Siklus',
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                            ),
                          ),
                          SizedBox(
                            width: 160,
                            child: BrutalistInput(
                              controller: _reminderDaysController,
                              label: 'Pengingat (H-Hari)',
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'JATUH TEMPO BERIKUTNYA',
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
                            color: AppColors.surfaceLowest,
                            border: Border.all(
                              color: AppColors.border,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                DateFormatter.formatShort(_nextDueDate),
                                style: AppTypography.bodyMd(
                                  color: AppColors.primary,
                                ),
                              ),
                              const Icon(
                                Icons.calendar_today,
                                size: 16,
                                color: AppColors.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          BrutalistCheckbox(
                            value: _isActive,
                            onChanged: (next) =>
                                setState(() => _isActive = next),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Langganan Aktif (tampilkan pengingat jatuh tempo)',
                              style: AppTypography.bodySm(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  top: BorderSide(color: AppColors.border, width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  BrutalistButton(
                    label: 'BATAL',
                    variant: BrutalistButtonVariant.secondary,
                    compact: true,
                    onPressed: subsState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  BrutalistButton(
                    label: 'SIMPAN',
                    compact: true,
                    isLoading: subsState.isSubmitting,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
