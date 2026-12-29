import '../../friends/social.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../accounts/domain/cash_account.dart';
import '../../auth/application/auth_providers.dart';
import '../application/split_bills_providers.dart';
import '../domain/bill_calculation_service.dart';
import '../domain/split_bills_repository.dart';

/// Membuka Floating Right-Side Drawer (desktop/tablet) atau Bottom Sheet (mobile)
/// untuk membuat Split Bill baru sesuai `tambah_split_bill.html`.
Future<bool> showSplitBillFormDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final width = MediaQuery.sizeOf(context).width;
  if (width >= AppSpacing.tabletBreakpoint) {
    final saved = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup jendela buat split bill',
      barrierColor: AppColors.onSurface.withValues(alpha: 0.30),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, _, _) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 520,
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
                child: const Material(
                  color: AppColors.surfaceLowest,
                  child: _SplitBillDrawerBody(),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, _, child) {
        final offsetAnimation =
            Tween<Offset>(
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
    return saved == true;
  }

  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: AppColors.border),
    ),
    builder: (_) => const FractionallySizedBox(
      heightFactor: 0.94,
      child: _SplitBillDrawerBody(),
    ),
  );
  return saved == true;
}

class _EditableMember {
  _EditableMember({
    required this.key,
    required String name,
    String phone = '',
    this.isOwner = false,
  }) : nameController = TextEditingController(text: name),
       phoneController = TextEditingController(text: phone);

  final String key;
  final bool isOwner;
  final TextEditingController nameController;
  final TextEditingController phoneController;
  String? friendId;
  bool _disposed = false;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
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
  }) : nameController = TextEditingController(text: name),
       priceController = TextEditingController(text: price),
       quantityController = TextEditingController(text: quantity),
       assignedMemberKeys = assignedKeys ?? <String>{};

  final String key;
  final TextEditingController nameController;
  final TextEditingController priceController;
  final TextEditingController quantityController;
  final Set<String> assignedMemberKeys;
  bool isShared = false;
  bool _disposed = false;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    nameController.dispose();
    priceController.dispose();
    quantityController.dispose();
  }
}

class _SplitBillDrawerBody extends ConsumerStatefulWidget {
  const _SplitBillDrawerBody();

  @override
  ConsumerState<_SplitBillDrawerBody> createState() =>
      _SplitBillDrawerBodyState();
}

class _SplitBillDrawerBodyState extends ConsumerState<_SplitBillDrawerBody> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _taxController = TextEditingController(text: '0');
  final _discountController = TextEditingController(text: '0');
  final _paymentInfoController = TextEditingController();
  final _newMemberController = TextEditingController();

  final List<_EditableMember> _members = <_EditableMember>[];
  final List<_EditableItem> _items = <_EditableItem>[];
  final List<VoidCallback> _pendingDisposals = <VoidCallback>[];

  int _seq = 1;
  int? _selectedAccountId;
  String? _localError;

  @override
  void initState() {
    super.initState();
    final userName =
        ref.read(authControllerProvider).user?.name.trim() ?? 'Kamu';
    final ownerKey = 'm_${_seq++}';
    final friendKey = 'm_${_seq++}';

    _members.addAll([
      _EditableMember(
        key: ownerKey,
        name: userName.isEmpty ? 'Kamu' : userName,
        isOwner: true,
      ),
      _EditableMember(key: friendKey, name: 'Teman 1'),
    ]);

    _items.add(
      _EditableItem(key: 'i_${_seq++}', assignedKeys: <String>{ownerKey}),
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
    _newMemberController.dispose();
    for (final m in _members) {
      m.dispose();
    }
    for (final i in _items) {
      i.dispose();
    }
    for (final disposeFn in _pendingDisposals) {
      disposeFn();
    }
    _pendingDisposals.clear();
    super.dispose();
  }

  String _formatAccountPaymentInfo(CashAccount account) {
    final accNum = account.accountNumber?.trim();
    if (accNum != null && accNum.isNotEmpty) {
      return '${account.name} ($accNum)';
    }
    return account.name;
  }

  void _addMember({String? customName}) {
    final name = (customName ?? '').trim();
    final key = 'm_${_seq++}';
    setState(() {
      _members.add(
        _EditableMember(
          key: key,
          name: name.isEmpty ? 'Peserta ${_members.length}' : name,
        ),
      );
      _newMemberController.clear();
    });
  }

  void _scheduleDispose(VoidCallback disposeFn) {
    _pendingDisposals.add(disposeFn);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      disposeFn();
      _pendingDisposals.remove(disposeFn);
    });
  }

  void _removeMember(_EditableMember member) {
    if (_members.length <= 2 || member.isOwner) return;
    setState(() {
      _members.remove(member);
      for (final item in _items) {
        item.assignedMemberKeys.remove(member.key);
        if (item.assignedMemberKeys.isEmpty) {
          item.assignedMemberKeys.add(_members.first.key);
        }
        if (item.assignedMemberKeys.length <= 1) {
          item.isShared = false;
        }
      }
    });
    _scheduleDispose(member.dispose);
  }

  void _addItem() {
    setState(() {
      _items.add(
        _EditableItem(
          key: 'i_${_seq++}',
          assignedKeys: <String>{_members.first.key},
        ),
      );
    });
  }

  void _removeItem(_EditableItem item) {
    if (_items.length <= 1) return;
    setState(() {
      _items.remove(item);
    });
    _scheduleDispose(item.dispose);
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
          final qty = int.tryParse(e.value.quantityController.text.trim()) ?? 1;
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
              'Harga item "${item.nameController.text.trim()}" harus lebih dari Rp 0.',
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
            friendId: m.friendId,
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
            memberWeights: <String, double>{for (final k in assigned) k: 1.0},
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
    final isCompactMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.tabletBreakpoint;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (!splitState.isSubmitting) {
            Navigator.of(context).pop(false);
          }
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
            padding: EdgeInsets.symmetric(
              horizontal: isCompactMobile ? 16 : 20,
            ),
            decoration: const BoxDecoration(
              color: AppColors.surfaceLowest,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.tintBlue,
                    borderRadius: AppBorders.controlRadius,
                  ),
                  child: const Icon(
                    Icons.group_add_outlined,
                    size: 18,
                    color: AppColors.onTintBlue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Buat Split Bill',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleMd(),
                  ),
                ),
                Material(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.controlRadius,
                  child: InkWell(
                    onTap: splitState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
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

          // Scrollable Form Body
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isCompactMobile ? 16 : 20),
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

                    Text('Judul Tagihan', style: AppTypography.labelMd()),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _titleController,
                      style: AppTypography.bodyMd(),
                      decoration: InputDecoration(
                        fillColor: AppColors.surface,
                        hintText: 'Contoh: Makan Malam Ayam Geprek',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Judul tagihan wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    if (activeAccounts.isNotEmpty) ...[
                      Text(
                        'Akun Tujuan Pembayaran',
                        style: AppTypography.labelMd(),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int?>(
                        initialValue: _selectedAccountId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          fillColor: AppColors.surface,
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Isi manual / tanpa akun tertentu'),
                          ),
                          ...activeAccounts.map(
                            (acc) => DropdownMenuItem<int?>(
                              value: acc.id,
                              child: Text(
                                acc.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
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
                      const SizedBox(height: 16),
                    ],

                    Text(
                      'Instruksi Rekening / QRIS (Tampil di Link Tamu)',
                      style: AppTypography.labelMd(),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _paymentInfoController,
                      style: AppTypography.bodyMd(),
                      decoration: InputDecoration(
                        fillColor: AppColors.surface,
                        hintText: 'Contoh: BCA 5420819344 a.n. Raka Mahendra',
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Peserta section
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.person_add_alt),
                        label: const Text('Pilih teman DOMAS'),
                        onPressed: () async {
                          final p = await pickFriend(
                            context,
                            ref,
                            _members.map((m) => m.friendId).toSet(),
                          );
                          if (!mounted || p == null) return;
                          final label = '@${p['handle']}';
                          if (_members.length == 2 &&
                              _members.last.nameController.text == 'Teman 1' &&
                              _members.last.phoneController.text.isEmpty) {
                            _members.last.nameController.text = label;
                          } else {
                            _addMember(customName: label);
                          }
                          setState(
                            () => _members.last.friendId = p['peer'] as String,
                          );
                        },
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Peserta (${_members.length})',
                          style: AppTypography.titleSm(),
                        ),
                        TextButton.icon(
                          onPressed: () => _addMember(),
                          icon: const Icon(Icons.person_add_alt_1, size: 16),
                          label: const Text('Tambah'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _newMemberController,
                            style: AppTypography.bodyMd(),
                            decoration: InputDecoration(
                              isDense: true,
                              fillColor: AppColors.surface,
                              hintText: 'Tambah nama peserta...',
                            ),
                            onSubmitted: (val) {
                              if (val.trim().isNotEmpty) {
                                _addMember(customName: val);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: () {
                            if (_newMemberController.text.trim().isNotEmpty) {
                              _addMember(customName: _newMemberController.text);
                            } else {
                              _addMember();
                            }
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.tintBlue,
                            foregroundColor: AppColors.onTintBlue,
                            shape: AppBorders.controlShape,
                          ),
                          child: const Text('Tambah'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ..._members.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final member = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppBorders.controlRadius,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: member.nameController,
                                readOnly: member.friendId != null,
                                style: AppTypography.bodySm(
                                  color: AppColors.onSurface,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  fillColor: AppColors.surfaceLowest,
                                  hintText: member.isOwner
                                      ? 'Nama Kamu (Pembayar)'
                                      : 'Peserta ${idx + 1}',
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: member.phoneController,
                                keyboardType: TextInputType.phone,
                                style: AppTypography.bodySm(
                                  color: AppColors.onSurface,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  fillColor: AppColors.surfaceLowest,
                                  hintText: member.isOwner
                                      ? 'WA (Opsional)'
                                      : 'WA: 0812...',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (member.isOwner)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.tintBlue,
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                child: Text(
                                  'Pembayar',
                                  style: AppTypography.labelSm(
                                    color: AppColors.onTintBlue,
                                  ),
                                ),
                              )
                            else
                              IconButton(
                                onPressed: _members.length > 2
                                    ? () => _removeMember(member)
                                    : null,
                                tooltip: 'Hapus peserta',
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                padding: EdgeInsets.zero,
                                icon: const Icon(
                                  Icons.close,
                                  size: 18,
                                  color: AppColors.onTintRed,
                                ),
                              ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 16),

                    // Daftar Item section
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Daftar Item (${_items.length})',
                          style: AppTypography.titleSm(),
                        ),
                        TextButton.icon(
                          onPressed: _addItem,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Tambah Item'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ..._items.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final item = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppBorders.controlRadius,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final isNarrow = constraints.maxWidth < 340;
                                final nameField = TextField(
                                  controller: item.nameController,
                                  style: AppTypography.bodySm(
                                    color: AppColors.onSurface,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    fillColor: AppColors.surfaceLowest,
                                    hintText: 'Item ${idx + 1}...',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                );
                                final priceField = TextField(
                                  controller: item.priceController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  style: AppTypography.bodySm(
                                    color: AppColors.onSurface,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    fillColor: AppColors.surfaceLowest,
                                    hintText: 'Rp Harga',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                );
                                final qtyField = TextField(
                                  controller: item.quantityController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  style: AppTypography.bodySm(
                                    color: AppColors.onSurface,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    fillColor: AppColors.surfaceLowest,
                                    hintText: 'Qty',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                );
                                final deleteBtn = _items.length > 1
                                    ? IconButton(
                                        onPressed: () => _removeItem(item),
                                        tooltip: 'Hapus item',
                                        constraints: const BoxConstraints(
                                          minWidth: 30,
                                          minHeight: 30,
                                        ),
                                        padding: EdgeInsets.zero,
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          size: 18,
                                          color: AppColors.onTintRed,
                                        ),
                                      )
                                    : null;

                                if (isNarrow) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(child: nameField),
                                          if (deleteBtn != null) ...[
                                            const SizedBox(width: 4),
                                            deleteBtn,
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(flex: 2, child: priceField),
                                          const SizedBox(width: 8),
                                          Expanded(child: qtyField),
                                        ],
                                      ),
                                    ],
                                  );
                                }

                                return Row(
                                  children: [
                                    Expanded(flex: 4, child: nameField),
                                    const SizedBox(width: 8),
                                    SizedBox(width: 100, child: priceField),
                                    const SizedBox(width: 6),
                                    SizedBox(width: 52, child: qtyField),
                                    ?deleteBtn,
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  item.isShared
                                      ? 'Patungan antara:'
                                      : 'Pesanan milik:',
                                  style: AppTypography.bodySm(),
                                ),
                                ..._members.map((member) {
                                  final isSelected = item.assignedMemberKeys
                                      .contains(member.key);
                                  final label =
                                      member.nameController.text.trim().isEmpty
                                      ? 'Peserta'
                                      : member.nameController.text.trim();
                                  return _BuyerChip(
                                    label: label,
                                    selected: isSelected,
                                    onTap: () {
                                      setState(() {
                                        if (!item.isShared) {
                                          // Mode bayar sendiri: 1 tap langsung memilih 1 pemilik pesanan.
                                          item.assignedMemberKeys
                                            ..clear()
                                            ..add(member.key);
                                        } else if (isSelected &&
                                            item.assignedMemberKeys.length >
                                                1) {
                                          item.assignedMemberKeys.remove(
                                            member.key,
                                          );
                                        } else {
                                          item.assignedMemberKeys.add(
                                            member.key,
                                          );
                                        }
                                      });
                                    },
                                  );
                                }),
                                _BuyerChip(
                                  label: 'Patungan',
                                  selected: item.isShared,
                                  onTap: () {
                                    setState(() {
                                      item.isShared = !item.isShared;
                                      if (item.isShared) {
                                        if (item.assignedMemberKeys.length ==
                                                1 &&
                                            _members.length == 2) {
                                          item.assignedMemberKeys.addAll(
                                            _members.map((m) => m.key),
                                          );
                                        }
                                      } else {
                                        final keepKey =
                                            item.assignedMemberKeys.isNotEmpty
                                            ? item.assignedMemberKeys.first
                                            : _members.first.key;
                                        item.assignedMemberKeys
                                          ..clear()
                                          ..add(keepKey);
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 12),

                    // Pajak & Diskon
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pajak & Layanan',
                                style: AppTypography.labelMd(),
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _taxController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: AppTypography.bodyMd(),
                                decoration: InputDecoration(
                                  fillColor: AppColors.surface,
                                  prefixText: 'Rp ',
                                ),
                                onChanged: (_) => setState(() {}),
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
                                'Diskon / Promo',
                                style: AppTypography.labelMd(),
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _discountController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: AppTypography.bodyMd(),
                                decoration: InputDecoration(
                                  fillColor: AppColors.surface,
                                  prefixText: 'Rp ',
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Ringkasan Otomatis
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: AppBorders.controlRadius,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Total Tagihan',
                                  style: AppTypography.labelMd(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                CurrencyFormatter.formatIdr(
                                  preview.totalAmount,
                                ),
                                style: AppTypography.headlineSm(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Subtotal ${CurrencyFormatter.formatIdr(preview.itemsSubtotal)} · Pajak +${CurrencyFormatter.formatIdr(preview.taxAmount)} · Diskon -${CurrencyFormatter.formatIdr(preview.discountAmount)}',
                            style: AppTypography.bodySm(),
                          ),
                          const SizedBox(height: 10),
                          const Divider(height: 1, color: AppColors.border),
                          const SizedBox(height: 8),
                          ..._members.map((m) {
                            final share = preview.memberShares[m.key];
                            final label = m.nameController.text.trim().isEmpty
                                ? 'Peserta'
                                : m.nameController.text.trim();
                            final itemSub = share?.itemSubtotal ?? 0;
                            final hasTaxOrDisc =
                                preview.taxAmount > 0 ||
                                preview.discountAmount > 0;
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          m.isOwner
                                              ? '$label (Pembayar · Lunas)'
                                              : label,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.bodySm(
                                            color: AppColors.onSurface,
                                          ),
                                        ),
                                        if (hasTaxOrDisc && itemSub > 0)
                                          Text(
                                            'Pesanan ${CurrencyFormatter.formatIdr(itemSub)} + proporsi pajak/diskon',
                                            style: AppTypography.labelSm(
                                              color: AppColors.onSurfaceVariant,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    CurrencyFormatter.formatIdr(
                                      share?.amountOwed ?? 0,
                                    ),
                                    style: AppTypography.labelMd(
                                      color: AppColors.onSurface,
                                    ),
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

          // Sticky Footer
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: AppColors.surfaceLowest,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: splitState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: splitState.isSubmitting ? null : _submit,
                    icon: splitState.isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : const Icon(Icons.check, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Simpan Split Bill', maxLines: 1),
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

class _BuyerChip extends StatelessWidget {
  const _BuyerChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.tintBlue : AppColors.surfaceLowest,
      borderRadius: BorderRadius.circular(9999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(
              color: selected ? AppColors.googleBlue : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.labelSm(
              color: selected
                  ? AppColors.onTintBlue
                  : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
