import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_badge.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_input.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../accounts/domain/cash_account.dart';
import '../../auth/application/auth_providers.dart';
import '../application/split_bills_providers.dart';
import '../domain/bill_calculation_service.dart';
import '../domain/split_bills_repository.dart';

Future<bool> showSplitBillFormDialog(BuildContext context, WidgetRef ref) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _SplitBillFormDialog(),
  );
  return saved == true;
}

class _EditableMember {
  _EditableMember({
    required this.key,
    required String name,
    String phone = '',
    this.isOwner = false,
  })  : nameController = TextEditingController(text: name),
        phoneController = TextEditingController(text: phone);

  final String key;
  final bool isOwner;
  final TextEditingController nameController;
  final TextEditingController phoneController;

  void dispose() {
    nameController.dispose();
    phoneController.dispose();
  }
}

class _EditableItem {
  _EditableItem({
    required this.key,
    String name = '',
    String price = '',
    String quantity = '1',
    Set<String>? assignedKeys,
  })  : nameController = TextEditingController(text: name),
        priceController = TextEditingController(text: price),
        quantityController = TextEditingController(text: quantity),
        assignedMemberKeys = assignedKeys ?? <String>{};

  final String key;
  final TextEditingController nameController;
  final TextEditingController priceController;
  final TextEditingController quantityController;
  final Set<String> assignedMemberKeys;

  void dispose() {
    nameController.dispose();
    priceController.dispose();
    quantityController.dispose();
  }
}

class _SplitBillFormDialog extends ConsumerStatefulWidget {
  const _SplitBillFormDialog();

  @override
  ConsumerState<_SplitBillFormDialog> createState() =>
      _SplitBillFormDialogState();
}

class _SplitBillFormDialogState extends ConsumerState<_SplitBillFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _taxController = TextEditingController(text: '0');
  final _discountController = TextEditingController(text: '0');
  final _paymentInfoController = TextEditingController();

  final List<_EditableMember> _members = <_EditableMember>[];
  final List<_EditableItem> _items = <_EditableItem>[];

  int _seq = 1;
  int? _selectedAccountId;
  String? _localError;

  @override
  void initState() {
    super.initState();
    final userName =
        ref.read(authControllerProvider).user?.name.trim() ?? 'Saya (Pembayar)';
    final ownerKey = 'm_${_seq++}';
    final friendKey = 'm_${_seq++}';

    _members.addAll([
      _EditableMember(key: ownerKey, name: userName, isOwner: true),
      _EditableMember(key: friendKey, name: 'Teman 1'),
    ]);

    _items.add(
      _EditableItem(
        key: 'i_${_seq++}',
        assignedKeys: <String>{ownerKey, friendKey},
      ),
    );

    final activeAccounts = ref
        .read(accountsControllerProvider)
        .accounts
        .where((a) => a.isActive)
        .toList(growable: false);
    if (activeAccounts.isNotEmpty) {
      _selectedAccountId = activeAccounts.first.id;
      _paymentInfoController.text = _formatAccountPaymentInfo(
        activeAccounts.first,
      );
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _taxController.dispose();
    _discountController.dispose();
    _paymentInfoController.dispose();
    for (final m in _members) {
      m.dispose();
    }
    for (final i in _items) {
      i.dispose();
    }
    super.dispose();
  }

  String _formatAccountPaymentInfo(CashAccount account) {
    final accNum = account.accountNumber?.trim();
    if (accNum != null && accNum.isNotEmpty) {
      return '${account.name} ($accNum)';
    }
    return account.name;
  }

  void _addMember() {
    final key = 'm_${_seq++}';
    setState(() {
      _members.add(
        _EditableMember(
          key: key,
          name: 'Peserta ${_members.length}',
        ),
      );
      for (final item in _items) {
        if (item.assignedMemberKeys.length == _members.length - 1) {
          item.assignedMemberKeys.add(key);
        }
      }
    });
  }

  void _removeMember(_EditableMember member) {
    if (_members.length <= 2 || member.isOwner) return;
    setState(() {
      _members.remove(member);
      for (final item in _items) {
        item.assignedMemberKeys.remove(member.key);
        if (item.assignedMemberKeys.isEmpty) {
          item.assignedMemberKeys.addAll(_members.map((m) => m.key));
        }
      }
    });
    member.dispose();
  }

  void _addItem() {
    setState(() {
      _items.add(
        _EditableItem(
          key: 'i_${_seq++}',
          assignedKeys: _members.map((m) => m.key).toSet(),
        ),
      );
    });
  }

  void _removeItem(_EditableItem item) {
    if (_items.length <= 1) return;
    setState(() {
      _items.remove(item);
    });
    item.dispose();
  }

  BillCalculationResult _computePreview() {
    final memberInputs = _members
        .asMap()
        .entries
        .map((e) {
          final rawName = e.value.nameController.text.trim();
          return CalculationMemberInput(
            key: e.value.key,
            name: rawName.isEmpty ? 'Peserta ${e.key + 1}' : rawName,
            phoneNumber: e.value.phoneController.text.trim(),
            isOwner: e.value.isOwner,
          );
        })
        .toList(growable: false);

    final itemInputs = _items
        .asMap()
        .entries
        .map((e) {
          final unitPrice =
              double.tryParse(e.value.priceController.text.trim()) ?? 0;
          final qty =
              int.tryParse(e.value.quantityController.text.trim()) ?? 1;
          final selected = e.value.assignedMemberKeys.isEmpty
              ? memberInputs.map((m) => m.key)
              : e.value.assignedMemberKeys;
          final weights = <String, double>{
            for (final key in selected) key: 1.0,
          };
          return CalculationItemInput(
            key: e.value.key,
            name: e.value.nameController.text.trim().isEmpty
                ? 'Item ${e.key + 1}'
                : e.value.nameController.text.trim(),
            unitPrice: unitPrice < 0 ? 0 : unitPrice,
            quantity: qty <= 0 ? 1 : qty,
            memberWeights: weights,
          );
        })
        .toList(growable: false);

    final tax = double.tryParse(_taxController.text.trim()) ?? 0;
    final discount = double.tryParse(_discountController.text.trim()) ?? 0;

    return BillCalculationService.calculate(
      members: memberInputs,
      items: itemInputs,
      taxAmount: tax < 0 ? 0 : tax,
      discountAmount: discount < 0 ? 0 : discount,
    );
  }

  Future<void> _submit() async {
    setState(() => _localError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    for (final m in _members) {
      if (m.nameController.text.trim().isEmpty) {
        setState(() => _localError = 'Semua nama peserta harus diisi.');
        return;
      }
    }

    final namesSeen = <String>{};
    for (final m in _members) {
      final norm = m.nameController.text.trim().toLowerCase();
      if (!namesSeen.add(norm)) {
        setState(() => _localError = 'Nama peserta tidak boleh duplikat.');
        return;
      }
    }

    for (final item in _items) {
      if (item.nameController.text.trim().isEmpty) {
        setState(() => _localError = 'Semua nama item pesanan harus diisi.');
        return;
      }
      final price = double.tryParse(item.priceController.text.trim());
      if (price == null || price <= 0) {
        setState(
          () => _localError =
              'Harga item "${item.nameController.text.trim()}" harus > 0.',
        );
        return;
      }
    }

    final tax = double.tryParse(_taxController.text.trim()) ?? 0;
    final discount = double.tryParse(_discountController.text.trim()) ?? 0;

    final memberInputs = _members
        .map(
          (m) => CalculationMemberInput(
            key: m.key,
            name: m.nameController.text.trim(),
            phoneNumber: m.phoneController.text.trim(),
            isOwner: m.isOwner,
          ),
        )
        .toList(growable: false);

    final itemInputs = _items
        .map((item) {
          final unitPrice = double.parse(item.priceController.text.trim());
          final qty = int.tryParse(item.quantityController.text.trim()) ?? 1;
          final assigned = item.assignedMemberKeys.isEmpty
              ? _members.map((m) => m.key)
              : item.assignedMemberKeys;
          return CalculationItemInput(
            key: item.key,
            name: item.nameController.text.trim(),
            unitPrice: unitPrice,
            quantity: qty <= 0 ? 1 : qty,
            memberWeights: <String, double>{
              for (final k in assigned) k: 1.0,
            },
          );
        })
        .toList(growable: false);

    final ok = await ref
        .read(splitBillsControllerProvider.notifier)
        .createSplitBill(
          CreateSplitBillInput(
            title: _titleController.text.trim(),
            taxAmount: tax,
            discountAmount: discount,
            accountId: _selectedAccountId,
            paymentInfo: _paymentInfoController.text.trim(),
            members: memberInputs,
            items: itemInputs,
          ),
        );

    if (ok && mounted) {
      Navigator.of(context).pop(true);
    } else if (mounted) {
      setState(() {
        _localError =
            ref.read(splitBillsControllerProvider).errorMessage ??
                'Gagal menyimpan split bill.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final splitState = ref.watch(splitBillsControllerProvider);
    final activeAccounts = ref
        .watch(accountsControllerProvider)
        .accounts
        .where((a) => a.isActive)
        .toList(growable: false);
    final preview = _computePreview();

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 760),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MODUL 04 // ITEMIZED SPLIT BILL WIZARD',
                          style: AppTypography.labelSm(
                            color: AppColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'BUAT SPLIT BILL BARU',
                          style: AppTypography.headlineSm(
                            color: AppColors.onPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: splitState.isSubmitting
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
                        controller: _titleController,
                        label: 'Judul Acara / Struk Patungan',
                        hintText: 'Contoh: Makan Malam Bareng',
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Judul acara wajib diisi.'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.md,
                        children: [
                          SizedBox(
                            width: 220,
                            child: BrutalistInput(
                              controller: _taxController,
                              label: 'Pajak & Layanan',
                              prefixText: 'Rp',
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: BrutalistInput(
                              controller: _discountController,
                              label: 'Diskon / Promo',
                              prefixText: 'Rp',
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (activeAccounts.isNotEmpty) ...[
                        Text(
                          'AKUN TUJUAN PEMBAYARAN',
                          style: AppTypography.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        DropdownButtonFormField<int?>(
                          initialValue: _selectedAccountId,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Isi Manual / Tanpa Akun Tertentu'),
                            ),
                            ...activeAccounts.map(
                              (acc) => DropdownMenuItem<int?>(
                                value: acc.id,
                                child: Text(acc.name),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _selectedAccountId = value;
                              if (value != null) {
                                final acc = activeAccounts
                                    .where((a) => a.id == value)
                                    .firstOrNull;
                                if (acc != null) {
                                  _paymentInfoController.text =
                                      _formatAccountPaymentInfo(acc);
                                }
                              }
                            });
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      BrutalistInput(
                        controller: _paymentInfoController,
                        label: 'Instruksi Rekening / QRIS (Tampil di Guest Link)',
                        hintText: 'Contoh: BCA 88204910 a.n. Raka Pratama',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '01 // PESERTA PATUNGAN (${_members.length})',
                            style: AppTypography.labelLg(),
                          ),
                          BrutalistButton(
                            label: '+ Peserta',
                            variant: BrutalistButtonVariant.secondary,
                            compact: true,
                            onPressed: _addMember,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ..._members.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final member = entry.value;
                        return Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: member.isOwner
                                ? AppColors.surface
                                : AppColors.surfaceLowest,
                            border: Border.all(
                              color: AppColors.border,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: member.nameController,
                                  style: AppTypography.bodySm(
                                    color: AppColors.primary,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    hintText: member.isOwner
                                        ? 'Nama Anda (Pembayar)'
                                        : 'Nama Peserta ${idx + 1}',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: member.phoneController,
                                  keyboardType: TextInputType.phone,
                                  style: AppTypography.bodySm(
                                    color: AppColors.primary,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    hintText: member.isOwner
                                        ? 'No. WA (Opsional)'
                                        : 'WA: 0812...',
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              if (member.isOwner)
                                const BrutalistBadge(
                                  label: 'PEMBAYAR',
                                  tone: BrutalistBadgeTone.solid,
                                  compact: true,
                                )
                              else
                                IconButton(
                                  onPressed: _members.length > 2
                                      ? () => _removeMember(member)
                                      : null,
                                  tooltip: 'Hapus peserta',
                                  icon: const Icon(
                                    Icons.close,
                                    size: 16,
                                    color: AppColors.dangerRed,
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '02 // RINCIAN ITEM & ALOKASI (${_items.length})',
                            style: AppTypography.labelLg(),
                          ),
                          BrutalistButton(
                            label: '+ Item Struk',
                            variant: BrutalistButtonVariant.secondary,
                            compact: true,
                            onPressed: _addItem,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ..._items.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final item = entry.value;
                        final allSelected =
                            item.assignedMemberKeys.length == _members.length;
                        return Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceLowest,
                            border: Border.all(
                              color: AppColors.border,
                              width: 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    (idx + 1).toString().padLeft(2, '0'),
                                    style: AppTypography.labelSm(
                                      color: AppColors.inkMuted,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    flex: 4,
                                    child: TextField(
                                      controller: item.nameController,
                                      style: AppTypography.bodySm(
                                        color: AppColors.primary,
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        hintText: 'Nama menu / item...',
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  SizedBox(
                                    width: 112,
                                    child: TextField(
                                      controller: item.priceController,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                      style: AppTypography.bodySm(
                                        color: AppColors.primary,
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        hintText: 'Rp Harga',
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  SizedBox(
                                    width: 56,
                                    child: TextField(
                                      controller: item.quantityController,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                      style: AppTypography.bodySm(
                                        color: AppColors.primary,
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        hintText: 'Qty',
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  if (_items.length > 1)
                                    IconButton(
                                      onPressed: () => _removeItem(item),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 16,
                                        color: AppColors.dangerRed,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                spacing: AppSpacing.xs,
                                runSpacing: AppSpacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  InkWell(
                                    onTap: () {
                                      setState(() {
                                        if (allSelected) {
                                          item.assignedMemberKeys
                                            ..clear()
                                            ..add(_members.first.key);
                                        } else {
                                          item.assignedMemberKeys.addAll(
                                            _members.map((m) => m.key),
                                          );
                                        }
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: allSelected
                                            ? AppColors.primary
                                            : AppColors.surface,
                                        border: Border.all(
                                          color: allSelected
                                              ? AppColors.primary
                                              : AppColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        'SEMUA RATA',
                                        style: AppTypography.labelSm(
                                          color: allSelected
                                              ? AppColors.onPrimary
                                              : AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                  ..._members.map((member) {
                                    final isSelected = item.assignedMemberKeys
                                        .contains(member.key);
                                    final label = member.nameController.text
                                            .trim()
                                            .isEmpty
                                        ? 'Peserta'
                                        : member.nameController.text.trim();
                                    return InkWell(
                                      onTap: () {
                                        setState(() {
                                          if (isSelected &&
                                              item.assignedMemberKeys.length >
                                                  1) {
                                            item.assignedMemberKeys
                                                .remove(member.key);
                                          } else {
                                            item.assignedMemberKeys
                                                .add(member.key);
                                          }
                                        });
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppColors.surfaceContainer
                                              : AppColors.surfaceLowest,
                                          border: Border.all(
                                            color: isSelected
                                                ? AppColors.primary
                                                : AppColors.border,
                                          ),
                                        ),
                                        child: Text(
                                          label,
                                          style: AppTypography.labelSm(
                                            color: isSelected
                                                ? AppColors.primary
                                                : AppColors.inkMuted,
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          border: Border.all(
                            color: AppColors.primary,
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'PRATINJAU REKONSILIASI 100%',
                                  style: AppTypography.labelLg(),
                                ),
                                Text(
                                  CurrencyFormatter.formatIdr(
                                    preview.totalAmount,
                                  ),
                                  style: AppTypography.headlineSm(),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Subtotal ${CurrencyFormatter.formatIdr(preview.itemsSubtotal)} • Pajak +${CurrencyFormatter.formatIdr(preview.taxAmount)} • Diskon -${CurrencyFormatter.formatIdr(preview.discountAmount)}',
                              style: AppTypography.bodySm(),
                            ),
                            const Divider(height: AppSpacing.md),
                            ..._members.map((m) {
                              final share = preview.memberShares[m.key];
                              final label = m.nameController.text.trim().isEmpty
                                  ? 'Peserta'
                                  : m.nameController.text.trim();
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        m.isOwner
                                            ? '$label (Porsi Anda • Auto Lunas)'
                                            : label,
                                        style: AppTypography.bodySm(
                                          color: AppColors.primary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      CurrencyFormatter.formatIdr(
                                        share?.amountOwed ?? 0,
                                      ),
                                      style: AppTypography.labelLg(),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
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
                    onPressed: splitState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  BrutalistButton(
                    label: 'SIMPAN SPLIT BILL',
                    compact: true,
                    isLoading: splitState.isSubmitting,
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
