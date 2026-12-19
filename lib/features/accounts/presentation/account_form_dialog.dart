import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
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

/// Dialog tambah/ubah sumber dana (`public.accounts`) bergaya Minimalis Modern DOMAS.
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
      backgroundColor: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.cardRadius,
        side: const BorderSide(color: AppColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                        Icons.account_balance_wallet_outlined,
                        size: 18,
                        color: AppColors.onTintBlue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isEdit ? 'Ubah Sumber Dana' : 'Tambah Sumber Dana',
                        style: AppTypography.headlineSm(),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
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
                Text('Nama Rekening / Dompet', style: AppTypography.labelMd()),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  style: AppTypography.bodyMd(),
                  decoration: const InputDecoration(
                    hintText: 'Contoh: BCA Tahapan Xpresi',
                  ),
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Nama sumber dana wajib diisi.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Text('Tipe Sumber Dana', style: AppTypography.labelMd()),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AccountType.values.map((type) {
                    final selected = _selectedType == type;
                    return Material(
                      color: selected
                          ? AppColors.tintBlue
                          : AppColors.surfaceLowest,
                      borderRadius: BorderRadius.circular(9999),
                      child: InkWell(
                        onTap: () => setState(() => _selectedType = type),
                        borderRadius: BorderRadius.circular(9999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(
                              color: selected
                                  ? AppColors.googleBlue
                                  : AppColors.border,
                            ),
                          ),
                          child: Text(
                            type.label,
                            style: AppTypography.labelMd(
                              color: selected
                                  ? AppColors.onTintBlue
                                  : AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 16),
                Text(
                  'Nomor Rekening / No. HP (Opsional)',
                  style: AppTypography.labelMd(),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _numberController,
                  style: AppTypography.bodyMd(),
                  decoration: const InputDecoration(
                    hintText: '8820-4910-2391',
                  ),
                ),
                const SizedBox(height: 16),
                Text('Saldo Saat Ini', style: AppTypography.labelMd()),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _balanceController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTypography.bodyMd(),
                  decoration: const InputDecoration(
                    prefixText: 'Rp ',
                    hintText: '0',
                  ),
                  validator: (value) {
                    final parsed = double.tryParse((value ?? '').trim());
                    if (parsed == null || parsed < 0) {
                      return 'Masukkan saldo valid (>= 0).';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  'Ambang Batas Minimum Darurat (Opsional)',
                  style: AppTypography.labelMd(),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _thresholdController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTypography.bodyMd(),
                  decoration: const InputDecoration(
                    prefixText: 'Rp ',
                    hintText: '0',
                  ),
                  validator: (value) {
                    final parsed = double.tryParse((value ?? '').trim());
                    if (parsed == null || parsed < 0) {
                      return 'Batas minimum harus >= 0.';
                    }
                    return null;
                  },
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
                            'Aktifkan akun untuk transaksi & transfer',
                            style: AppTypography.bodyMd(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: _submit,
                      child: Text(isEdit ? 'Simpan' : 'Tambahkan'),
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
