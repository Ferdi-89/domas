import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/ledger_visuals.dart';
import '../../../core/utils/formatters.dart';
import '../application/accounts_providers.dart';
import '../domain/cash_account.dart';
import 'account_form_dialog.dart';

/// Halaman Saldo & Akun Kas DOMAS mengikuti Google Stitch (`saldo.html`).
class AccountsPage extends ConsumerStatefulWidget {
  const AccountsPage({super.key});

  @override
  ConsumerState<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends ConsumerState<AccountsPage> {
  Future<void> _openAccountDialog({CashAccount? existing}) async {
    final result = await showDialog<AccountFormData>(
      context: context,
      builder: (_) => AccountFormDialog(existing: existing),
    );
    if (result == null) return;

    await ref.read(accountsControllerProvider.notifier).saveAccount(
          editingId: existing?.id,
          name: result.name,
          type: result.type,
          accountNumber: result.accountNumber,
          balance: result.balance,
          minimumThreshold: result.minimumThreshold,
          isActive: result.isActive,
        );
  }

  Future<void> _confirmDeleteAccount(CashAccount account) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus Akun Kas?', style: AppTypography.headlineSm()),
        content: Text(
          'Hapus "${account.name}" dari daftar sumber dana Anda?',
          style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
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
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(accountsControllerProvider.notifier)
          .deleteAccount(account.id);
    }
  }

  Future<void> _openTransferDialog(
    List<CashAccount> activeAccounts,
    List<AccountTransfer> transfers,
    Map<int, CashAccount> accountsById,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _TransferModalDialog(
        activeAccounts: activeAccounts,
        recentTransfers: transfers,
        accountsById: accountsById,
        onSubmitTransfer: ({
          required int fromAccountId,
          required int toAccountId,
          required double amount,
          String? note,
        }) {
          return ref.read(accountsControllerProvider.notifier).transfer(
                fromAccountId: fromAccountId,
                toAccountId: toAccountId,
                amount: amount,
                note: note,
              );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(accountsControllerProvider);
    final summary = state.summary;
    final accountsById = {
      for (final acc in state.accounts) acc.id: acc,
    };
    final activeAccounts =
        state.accounts.where((a) => a.isActive).toList(growable: false);

    final bankAccounts = state.accounts
        .where((a) => a.type == AccountType.bank)
        .toList(growable: false);
    final eWalletAccounts = state.accounts
        .where((a) => a.type == AccountType.eWallet)
        .toList(growable: false);
    final cashAccounts = state.accounts
        .where((a) => a.type == AccountType.cash)
        .toList(growable: false);
    final investmentAccounts = state.accounts
        .where((a) => a.type == AccountType.investment)
        .toList(growable: false);

    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;
    final isTabletOrDesktop = width >= AppSpacing.tabletBreakpoint;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isTabletOrDesktop ? 24 : 16,
        isTabletOrDesktop ? 24 : 16,
        isTabletOrDesktop ? 24 : 16,
        isDesktop ? 88 : 104,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 896),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.errorMessage != null) ...[
                _FeedbackBanner(
                  message: state.errorMessage!,
                  isError: true,
                  onDismiss: () => ref
                      .read(accountsControllerProvider.notifier)
                      .clearMessages(),
                ),
                const SizedBox(height: 16),
              ] else if (state.infoMessage != null) ...[
                _FeedbackBanner(
                  message: state.infoMessage!,
                  isError: false,
                  onDismiss: () => ref
                      .read(accountsControllerProvider.notifier)
                      .clearMessages(),
                ),
                const SizedBox(height: 16),
              ],

              // Header Card: Total Saldo Sekarang + 2 tombol (+ Tambah Akun & Transfer)
              _TotalBalanceHeaderCard(
                totalBalance: summary.totalLiquidity,
                activeCount: summary.activeCount,
                isMobileText: !isDesktop,
                onAddAccount: () => _openAccountDialog(),
                onTransfer: () => _openTransferDialog(
                  activeAccounts,
                  state.transfers,
                  accountsById,
                ),
              ),
              const SizedBox(height: 24),

              if (state.isLoading && state.accounts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.accounts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLowest,
                    borderRadius: AppBorders.cardRadius,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AppColors.tintBlue,
                          borderRadius: AppBorders.cardRadius,
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 26,
                          color: AppColors.onTintBlue,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Belum ada akun kas',
                        style: AppTypography.headlineSm(),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tambahkan rekening bank, e-wallet, atau dompet tunai untuk mulai memantau saldo Anda.',
                        style: AppTypography.bodyMd(
                          color: AppColors.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: () => _openAccountDialog(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Tambah Akun'),
                      ),
                    ],
                  ),
                )
              else ...[
                if (bankAccounts.isNotEmpty) ...[
                  _AccountGroupSection(
                    title: 'Bank',
                    accounts: bankAccounts,
                    onEdit: (acc) => _openAccountDialog(existing: acc),
                    onDelete: _confirmDeleteAccount,
                  ),
                  const SizedBox(height: 20),
                ],
                if (eWalletAccounts.isNotEmpty) ...[
                  _AccountGroupSection(
                    title: 'E-Wallet',
                    accounts: eWalletAccounts,
                    onEdit: (acc) => _openAccountDialog(existing: acc),
                    onDelete: _confirmDeleteAccount,
                  ),
                  const SizedBox(height: 20),
                ],
                if (cashAccounts.isNotEmpty) ...[
                  _AccountGroupSection(
                    title: 'Tunai',
                    accounts: cashAccounts,
                    onEdit: (acc) => _openAccountDialog(existing: acc),
                    onDelete: _confirmDeleteAccount,
                  ),
                  const SizedBox(height: 20),
                ],
                if (investmentAccounts.isNotEmpty)
                  _AccountGroupSection(
                    title: 'Cadangan & Investasi',
                    accounts: investmentAccounts,
                    onEdit: (acc) => _openAccountDialog(existing: acc),
                    onDelete: _confirmDeleteAccount,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TotalBalanceHeaderCard extends StatelessWidget {
  const _TotalBalanceHeaderCard({
    required this.totalBalance,
    required this.activeCount,
    required this.isMobileText,
    required this.onAddAccount,
    required this.onTransfer,
  });

  final double totalBalance;
  final int activeCount;
  final bool isMobileText;
  final VoidCallback onAddAccount;
  final VoidCallback onTransfer;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final stackActions = width < 640;
    final isCompactMobile = width < AppSpacing.tabletBreakpoint;

    final balanceSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Total Saldo Sekarang',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: isCompactMobile
                    ? AppTypography.labelMd(color: AppColors.onTintBlue)
                    : AppTypography.labelLg(color: AppColors.onTintBlue),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isCompactMobile ? 8 : 12,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: BorderRadius.circular(9999),
              ),
              child: Text(
                '$activeCount Akun Aktif',
                style: isCompactMobile
                    ? AppTypography.labelSm(color: AppColors.onTintBlue)
                    : AppTypography.labelMd(color: AppColors.onTintBlue),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            CurrencyFormatter.formatIdr(totalBalance),
            style: isMobileText
                ? AppTypography.displayLgMobile()
                : AppTypography.displayLg(),
          ),
        ),
      ],
    );

    final addButton = FilledButton(
      onPressed: onAddAccount,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        minimumSize: Size(0, isCompactMobile ? 42 : AppSpacing.buttonMinHeight),
        padding: EdgeInsets.symmetric(
          horizontal: isCompactMobile ? 12 : 20,
          vertical: isCompactMobile ? 10 : 14,
        ),
        shape: AppBorders.controlShape,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '+ Tambah Akun',
          maxLines: 1,
          softWrap: false,
          style: isCompactMobile
              ? AppTypography.labelMd(color: AppColors.onPrimary)
              : AppTypography.labelLg(color: AppColors.onPrimary),
        ),
      ),
    );

    final transferButton = OutlinedButton.icon(
      onPressed: onTransfer,
      icon: Icon(Icons.swap_horiz, size: isCompactMobile ? 16 : 18),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'Transfer',
          maxLines: 1,
          softWrap: false,
          style: isCompactMobile
              ? AppTypography.labelMd(color: AppColors.onSurface)
              : AppTypography.labelLg(color: AppColors.onSurface),
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.surfaceLowest,
        foregroundColor: AppColors.onSurface,
        minimumSize: Size(0, isCompactMobile ? 42 : AppSpacing.buttonMinHeight),
        side: const BorderSide(color: AppColors.border),
        padding: EdgeInsets.symmetric(
          horizontal: isCompactMobile ? 12 : 20,
          vertical: isCompactMobile ? 10 : 14,
        ),
        shape: AppBorders.controlShape,
      ),
    );

    return Container(
      padding: EdgeInsets.all(isCompactMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: AppColors.tintBlue,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.googleBlue),
      ),
      child: stackActions
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                balanceSection,
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: addButton),
                    const SizedBox(width: 8),
                    Expanded(child: transferButton),
                  ],
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: balanceSection),
                const SizedBox(width: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [addButton, transferButton],
                ),
              ],
            ),
    );
  }
}

class _AccountGroupSection extends StatelessWidget {
  const _AccountGroupSection({
    required this.title,
    required this.accounts,
    required this.onEdit,
    required this.onDelete,
  });

  final String title;
  final List<CashAccount> accounts;
  final ValueChanged<CashAccount> onEdit;
  final ValueChanged<CashAccount> onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: AppTypography.titleSm(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceLowest,
            borderRadius: AppBorders.cardRadius,
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < accounts.length; i++) ...[
                _AccountRowTile(
                  account: accounts[i],
                  onEdit: () => onEdit(accounts[i]),
                  onDelete: () => onDelete(accounts[i]),
                ),
                if (i != accounts.length - 1)
                  const Divider(height: 1, thickness: 1, color: AppColors.border),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AccountRowTile extends StatefulWidget {
  const _AccountRowTile({
    required this.account,
    required this.onEdit,
    required this.onDelete,
  });

  final CashAccount account;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<_AccountRowTile> createState() => _AccountRowTileState();
}

class _AccountRowTileState extends State<_AccountRowTile> {
  bool _copied = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copyNumber(String number) async {
    _resetTimer?.cancel();
    setState(() => _copied = true);
    _resetTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
    try {
      await Clipboard.setData(ClipboardData(text: number));
    } catch (_) {
      // Abaikan kegagalan platform clipboard bila tidak tersedia.
    }
  }

  @override
  Widget build(BuildContext context) {
    final acc = widget.account;
    final accNumber = (acc.accountNumber ?? '').trim();
    final numberPrefix = acc.type == AccountType.eWallet ? 'No. HP: ' : 'No. Rek: ';
    final subtitle = acc.minimumThreshold > 0
        ? '${acc.type.label} · Batas min ${CurrencyFormatter.formatIdr(acc.minimumThreshold)}'
        : acc.type.label;

    final isCompact = MediaQuery.sizeOf(context).width < 520;

    final statusBadges = <Widget>[
      if (!acc.isActive)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(9999),
          ),
          child: Text(
            'Nonaktif',
            style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
          ),
        ),
      if (acc.isBelowThreshold)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.tintYellow,
            borderRadius: BorderRadius.circular(9999),
          ),
          child: Text(
            'Saldo Rendah',
            style: AppTypography.labelSm(color: AppColors.onTintYellow),
          ),
        ),
    ];

    final numberPill = accNumber.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      '$numberPrefix$accNumber',
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.monoMd(
                        color: AppColors.onSurfaceVariant,
                      ).copyWith(fontSize: 11),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => _copyNumber(accNumber),
                    borderRadius: BorderRadius.circular(9999),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _copied ? Icons.check : Icons.content_copy,
                          size: 14,
                          color: _copied
                              ? AppColors.onTintGreen
                              : AppColors.onSurfaceVariant,
                        ),
                        if (_copied) ...[
                          const SizedBox(width: 4),
                          Text(
                            'Tersalin',
                            style: AppTypography.labelSm(
                              color: AppColors.onTintGreen,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );

    final menuButton = PopupMenuButton<String>(
      tooltip: 'Aksi akun',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      color: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.controlRadius,
        side: const BorderSide(color: AppColors.border),
      ),
      icon: const Icon(
        Icons.more_vert,
        size: 18,
        color: AppColors.onSurfaceVariant,
      ),
      onSelected: (value) {
        if (value == 'edit') {
          widget.onEdit();
        } else if (value == 'delete') {
          widget.onDelete();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          value: 'edit',
          child: Row(
            children: [
              const Icon(
                Icons.edit_outlined,
                size: 18,
                color: AppColors.onSurface,
              ),
              const SizedBox(width: 8),
              Text('Ubah Akun', style: AppTypography.bodyMd()),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'delete',
          child: Row(
            children: [
              const Icon(
                Icons.delete_outline,
                size: 18,
                color: AppColors.onTintRed,
              ),
              const SizedBox(width: 8),
              Text(
                'Hapus Akun',
                style: AppTypography.bodyMd(color: AppColors.onTintRed),
              ),
            ],
          ),
        ),
      ],
    );

    return Padding(
      padding: EdgeInsets.all(isCompact ? 16 : 20),
      child: Row(
        crossAxisAlignment:
            isCompact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          LedgerVisuals.accountBadge(acc, size: isCompact ? 40 : 44),
          SizedBox(width: isCompact ? 12 : 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isCompact)
                  LayoutBuilder(
                    builder: (context, innerConstraints) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              acc.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.titleMd(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: innerConstraints.maxWidth * 0.65,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                CurrencyFormatter.formatIdr(acc.balance),
                                style: AppTypography.titleSm(),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(acc.name, style: AppTypography.titleMd()),
                      ...statusBadges,
                    ],
                  ),
                if (isCompact && statusBadges.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, runSpacing: 4, children: statusBadges),
                ],
                const SizedBox(height: 2),
                Text(subtitle, style: AppTypography.bodySm()),
                numberPill,
              ],
            ),
          ),
          if (!isCompact) ...[
            const SizedBox(width: 12),
            Text(
              CurrencyFormatter.formatIdr(acc.balance),
              style: AppTypography.titleMd(),
            ),
          ],
          const SizedBox(width: 4),
          menuButton,
        ],
      ),
    );
  }
}

class _TransferModalDialog extends StatefulWidget {
  const _TransferModalDialog({
    required this.activeAccounts,
    required this.recentTransfers,
    required this.accountsById,
    required this.onSubmitTransfer,
  });

  final List<CashAccount> activeAccounts;
  final List<AccountTransfer> recentTransfers;
  final Map<int, CashAccount> accountsById;
  final Future<bool> Function({
    required int fromAccountId,
    required int toAccountId,
    required double amount,
    String? note,
  }) onSubmitTransfer;

  @override
  State<_TransferModalDialog> createState() => _TransferModalDialogState();
}

class _TransferModalDialogState extends State<_TransferModalDialog> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  int? _fromId;
  int? _toId;
  String? _localError;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.activeAccounts.isNotEmpty) {
      _fromId = widget.activeAccounts.first.id;
    }
    if (widget.activeAccounts.length > 1) {
      _toId = widget.activeAccounts[1].id;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_fromId == null || _toId == null) {
      setState(() => _localError = 'Minimal 2 akun aktif untuk transfer.');
      return;
    }
    if (_fromId == _toId) {
      setState(() => _localError = 'Akun asal dan tujuan tidak boleh sama.');
      return;
    }
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    if (amount <= 0) {
      setState(() => _localError = 'Nominal transfer harus lebih dari Rp 0.');
      return;
    }
    final fromAccount = widget.accountsById[_fromId!];
    if (fromAccount != null && amount > fromAccount.balance) {
      setState(
        () => _localError =
            'Saldo ${fromAccount.name} tidak mencukupi (${CurrencyFormatter.formatIdr(fromAccount.balance)}).',
      );
      return;
    }

    setState(() {
      _localError = null;
      _submitting = true;
    });

    final ok = await widget.onSubmitTransfer(
      fromAccountId: _fromId!,
      toAccountId: _toId!,
      amount: amount,
      note: _noteController.text,
    );

    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _localError =
            'Transfer gagal diproses. Pastikan saldo mencukupi dan akun berbeda.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canTransfer = widget.activeAccounts.length >= 2;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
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
                      Icons.swap_horiz,
                      size: 20,
                      color: AppColors.onTintBlue,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Transfer Antar Akun',
                      style: AppTypography.titleMd(),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 16),
              if (!canTransfer)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.tintYellow,
                    borderRadius: AppBorders.controlRadius,
                  ),
                  child: Text(
                    'Tambahkan minimal 2 akun kas aktif untuk memindahkan saldo antar akun.',
                    style: AppTypography.bodyMd(color: AppColors.onTintYellow),
                  ),
                )
              else ...[
                Text(
                  'Dari Akun',
                  style: AppTypography.labelMd(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<int>(
                  initialValue: _fromId,
                  isExpanded: true,
                  items: [
                    for (final acc in widget.activeAccounts)
                      DropdownMenuItem<int>(
                        value: acc.id,
                        child: Text(
                          '${acc.name} (${CurrencyFormatter.formatIdr(acc.balance)})',
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMd(),
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _fromId = v),
                ),
                const SizedBox(height: 12),
                Text(
                  'Ke Akun',
                  style: AppTypography.labelMd(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<int>(
                  initialValue: _toId,
                  isExpanded: true,
                  items: [
                    for (final acc in widget.activeAccounts)
                      DropdownMenuItem<int>(
                        value: acc.id,
                        child: Text(
                          '${acc.name} (${CurrencyFormatter.formatIdr(acc.balance)})',
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMd(),
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _toId = v),
                ),
                const SizedBox(height: 12),
                Text(
                  'Nominal',
                  style: AppTypography.labelMd(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTypography.bodyMd(),
                  decoration: const InputDecoration(
                    prefixText: 'Rp ',
                    hintText: '50000',
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Catatan (Opsional)',
                  style: AppTypography.labelMd(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _noteController,
                  style: AppTypography.bodyMd(),
                  decoration: const InputDecoration(
                    hintText: 'Contoh: Top up GoPay mingguan',
                  ),
                ),
              ],
              if (_localError != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.tintRed,
                    borderRadius: AppBorders.controlRadius,
                  ),
                  child: Text(
                    _localError!,
                    style: AppTypography.bodySm(color: AppColors.onTintRed),
                  ),
                ),
              ],
              if (widget.recentTransfers.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Riwayat Transfer Terakhir',
                  style: AppTypography.labelMd(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  constraints: const BoxConstraints(maxHeight: 140),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppBorders.controlRadius,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(10),
                    itemCount: widget.recentTransfers.take(5).length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 12, color: AppColors.border),
                    itemBuilder: (_, idx) {
                      final tr = widget.recentTransfers[idx];
                      final fromName =
                          widget.accountsById[tr.fromAccountId]?.name ?? 'Akun';
                      final toName =
                          widget.accountsById[tr.toAccountId]?.name ?? 'Akun';
                      return Row(
                        children: [
                          Expanded(
                            child: Text(
                              '$fromName → $toName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySm(
                                color: AppColors.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            CurrencyFormatter.formatIdr(tr.amount),
                            style: AppTypography.labelMd(
                              color: AppColors.onSurface,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _submitting ? null : () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  if (canTransfer) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: _submitting ? null : _submit,
                        child: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.onPrimary,
                                ),
                              )
                            : const Text('Proses Transfer'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final bg = isError ? AppColors.tintRed : AppColors.tintGreen;
    final border = isError ? AppColors.googleRed : AppColors.googleGreen;
    final fg = isError ? AppColors.onTintRed : AppColors.onTintGreen;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppBorders.controlRadius,
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodyMd(color: fg),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close, size: 16, color: fg),
          ),
        ],
      ),
    );
  }
}
