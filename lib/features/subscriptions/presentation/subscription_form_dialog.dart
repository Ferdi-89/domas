import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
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
    _nextDueDate =
        existing?.nextDueDate ?? DateTime(now.year, now.month, now.day);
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
      setState(
        () => _localError = 'Pilih kategori pengeluaran terlebih dahulu.',
      );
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
    final isEdit = widget.existing != null;

    return Dialog(
      backgroundColor: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.cardRadius,
        side: const BorderSide(color: AppColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 700),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.tintBlue,
                      borderRadius: AppBorders.controlRadius,
                    ),
                    child: const Icon(
                      Icons.autorenew_rounded,
                      size: 18,
                      color: AppColors.onTintBlue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isEdit
                          ? 'Ubah Langganan Berkala'
                          : 'Tambah Langganan Berkala',
                      style: AppTypography.headlineSm(),
                    ),
                  ),
                  IconButton(
                    onPressed: subsState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: const Icon(
                      Icons.close,
                      size: 20,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_localError != null) ...[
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
                        const SizedBox(height: 16),
                      ],
                      Text(
                        'Nama Layanan / Tagihan Rutin',
                        style: AppTypography.labelMd(),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _nameController,
                        style: AppTypography.bodyMd(),
                        decoration: const InputDecoration(
                          hintText: 'Contoh: WiFi Kosan, Spotify Student',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Nama layanan wajib diisi.'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      Text('Nominal Tagihan', style: AppTypography.labelMd()),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: AppTypography.bodyMd(),
                        decoration: const InputDecoration(
                          prefixText: 'Rp ',
                          hintText: '150000',
                        ),
                        validator: (v) {
                          final val = double.tryParse((v ?? '').trim()) ?? 0;
                          if (val <= 0) {
                            return 'Nominal harus lebih dari Rp 0.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Kategori Pengeluaran',
                        style: AppTypography.labelMd(),
                      ),
                      const SizedBox(height: 6),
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
                                child: Text(
                                  c.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (val) =>
                            setState(() => _selectedCategoryId = val),
                      ),
                      const SizedBox(height: 16),
                      if (activeAccounts.isNotEmpty) ...[
                        Text(
                          'Akun Kas Default (Opsional)',
                          style: AppTypography.labelMd(),
                        ),
                        const SizedBox(height: 6),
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
                                child: Text(
                                  a.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (val) =>
                              setState(() => _selectedAccountId = val),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Text('Siklus Tagihan', style: AppTypography.labelMd()),
                      const SizedBox(height: 6),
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
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tanggal Siklus',
                                  style: AppTypography.labelMd(),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _dueDayController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  style: AppTypography.bodyMd(),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Pengingat (H-Hari)',
                                  style: AppTypography.labelMd(),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _reminderDaysController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  style: AppTypography.bodyMd(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Jatuh Tempo Berikutnya',
                        style: AppTypography.labelMd(),
                      ),
                      const SizedBox(height: 6),
                      Material(
                        color: AppColors.surfaceLowest,
                        borderRadius: AppBorders.controlRadius,
                        child: InkWell(
                          onTap: _pickDate,
                          borderRadius: AppBorders.controlRadius,
                          child: Container(
                            height: AppSpacing.inputMinHeight,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              borderRadius: AppBorders.controlRadius,
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  DateFormatter.formatShort(_nextDueDate),
                                  style: AppTypography.bodyMd(),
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
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: () => setState(() => _isActive = !_isActive),
                        borderRadius: AppBorders.controlRadius,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Checkbox(
                                value: _isActive,
                                onChanged: (next) =>
                                    setState(() => _isActive = next ?? true),
                                activeColor: AppColors.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Langganan aktif (tampilkan pengingat jatuh tempo)',
                                  style: AppTypography.bodyMd(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: subsState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: subsState.isSubmitting ? null : _submit,
                    child: subsState.isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : const Text('Simpan'),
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
