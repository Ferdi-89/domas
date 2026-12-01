import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_checkbox.dart';
import '../../../core/widgets/brutalist_input.dart';
import '../domain/cash_account.dart';

class AccountFormData {
  const AccountFormData({
    required this.name,
    required this.type,
    this.accountNumber,
    required this.balance,
    required this.minimumThreshold,
    required this.isActive,
  });

  final String name;
  final AccountType type;
  final String? accountNumber;
  final double balance;
  final double minimumThreshold;
  final bool isActive;
}

/// Dialog tambah/ubah sumber dana (`public.accounts`) dengan gaya Swiss-Brutalist 0px.
class AccountFormDialog extends StatefulWidget {
  const AccountFormDialog({super.key, this.existing});

  final CashAccount? existing;

  @override
  State<AccountFormDialog> createState() => _AccountFormDialogState();
}

class _AccountFormDialogState extends State<AccountFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _numberController;
  late final TextEditingController _balanceController;
  late final TextEditingController _thresholdController;
  late AccountType _selectedType;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _numberController =
        TextEditingController(text: existing?.accountNumber ?? '');
    _balanceController = TextEditingController(
      text: existing != null ? existing.balance.round().toString() : '0',
    );
    _thresholdController = TextEditingController(
      text: existing != null
          ? existing.minimumThreshold.round().toString()
          : '0',
    );
    _selectedType = existing?.type ?? AccountType.bank;
    _isActive = existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _balanceController.dispose();
    _thresholdController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final balance = double.tryParse(_balanceController.text.trim()) ?? 0;
    final threshold = double.tryParse(_thresholdController.text.trim()) ?? 0;

    Navigator.of(context).pop(
      AccountFormData(
        name: _nameController.text.trim(),
        type: _selectedType,
        accountNumber: _numberController.text.trim(),
        balance: balance,
        minimumThreshold: threshold,
        isActive: _isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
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
                        isEdit ? 'UBAH SUMBER DANA' : 'TAMBAH SUMBER DANA',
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
                  controller: _nameController,
                  label: 'Nama Rekening / Dompet',
                  hintText: 'Contoh: BCA Tahapan Xpresi',
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Nama sumber dana wajib diisi.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'TIPE SUMBER DANA',
                  style:
                      AppTypography.labelSm(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: AccountType.values.map((type) {
                    final selected = _selectedType == type;
                    return InkWell(
                      onTap: () => setState(() => _selectedType = type),
                      borderRadius: AppBorders.zeroRadius,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.primary
                              : AppColors.surfaceLowest,
                          border: Border.all(
                            color: selected
                                ? AppColors.primary
                                : AppColors.border,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          type.label,
                          style: AppTypography.labelSm(
                            color: selected
                                ? AppColors.onPrimary
                                : AppColors.primary,
                          ),
                        ),
                      ),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: AppSpacing.md),
                BrutalistInput(
                  controller: _numberController,
                  label: 'Nomor Rekening / No. HP (Opsional)',
                  hintText: '8820-4910-2391',
                ),
                const SizedBox(height: AppSpacing.md),
                BrutalistInput(
                  controller: _balanceController,
                  label: 'Saldo Saat Ini',
                  prefixText: 'Rp',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) {
                    final parsed = double.tryParse((value ?? '').trim());
                    if (parsed == null || parsed < 0) {
                      return 'Masukkan saldo valid (>= 0).';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                BrutalistInput(
                  controller: _thresholdController,
                  label: 'Ambang Batas Minimum Darurat (Opsional)',
                  prefixText: 'Rp',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) {
                    final parsed = double.tryParse((value ?? '').trim());
                    if (parsed == null || parsed < 0) {
                      return 'Batas minimum harus >= 0.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    BrutalistCheckbox(
                      value: _isActive,
                      onChanged: (next) => setState(() => _isActive = next),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Aktifkan akun untuk transaksi & transfer',
                        style: AppTypography.bodySm(color: AppColors.primary),
                      ),
                    ),
                  ],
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
                      label: isEdit ? 'SIMPAN' : 'TAMBAHKAN',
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
