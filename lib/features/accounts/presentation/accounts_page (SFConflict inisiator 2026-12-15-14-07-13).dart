import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_badge.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_card.dart';
import '../../../core/widgets/brutalist_input.dart';
import '../../../core/widgets/mascot_widget.dart';
import '../application/accounts_providers.dart';
import '../domain/cash_account.dart';
import 'account_form_dialog.dart';

/// Halaman Saldo & Sumber Dana (`11_saldo_akun_kas`).
class AccountsPage extends ConsumerStatefulWidget {
  const AccountsPage({super.key});

  @override
  ConsumerState<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends ConsumerState<AccountsPage> {
  int? _fromAccountId;
  int? _toAccountId;
  final _transferAmountController = TextEditingController();
  final _transferNoteController = TextEditingController();

  @override
  void dispose() {
    _transferAmountController.dispose();
    _transferNoteController.dispose();
    super.dispose();
  }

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
        title: Text('HAPUS SUMBER DANA?', style: AppTypography.headlineSm()),
        content: Text(
          'Hapus "${account.name}" dari daftar akun kas Anda?',
          style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
        ),
        actions: [
          BrutalistButton(
            label: 'BATAL',
            variant: BrutalistButtonVariant.secondary,
            compact: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          BrutalistButton(
            label: 'HAPUS',
            variant: BrutalistButtonVariant.danger,
            compact: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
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

  Future<void> _executeTransfer(List<CashAccount> activeAccounts) async {
    final fromId = _fromAccountId ??
        (activeAccounts.isNotEmpty ? activeAccounts.first.id : null);
    final toId = _toAccountId ??
        (activeAccounts.length > 1 ? activeAccounts[1].id : null);
    final amount =
        double.tryParse(_transferAmountController.text.trim()) ?? 0.0;

    if (fromId == null || toId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Minimal dibutuhkan 2 akun aktif untuk transfer.'),
        ),
      );
      return;
    }

    final ok = await ref.read(accountsControllerProvider.notifier).transfer(
          fromAccountId: fromId,
          toAccountId: toId,
          amount: amount,
          note: _transferNoteController.text,
        );
    if (ok) {
      _transferAmountController.clear();
      _transferNoteController.clear();
    }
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

    if (activeAccounts.isNotEmpty &&
        (_fromAccountId == null ||
            !activeAccounts.any((a) => a.id == _fromAccountId))) {
      _fromAccountId = activeAccounts.first.id;
    }
    if (activeAccounts.length > 1 &&
        (_toAccountId == null ||
            !activeAccounts.any((a) => a.id == _toAccountId))) {
      _toAccountId = activeAccounts
          .firstWhere(
            (a) => a.id != _fromAccountId,
            orElse: () => activeAccounts.last,
          )
          .id;
    }

    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSubHeader(state),
          if (state.errorMessage != null)
            _InlineAlert(
              message: state.errorMessage!,
              color: AppColors.dangerRed,
              bgColor: AppColors.dangerRedTint,
            ),
          if (state.infoMessage != null)
            _InlineAlert(
              message: state.infoMessage!,
              color: AppColors.safeGreen,
              bgColor: AppColors.safeGreenTint,
            ),
          _buildKpiBar(summary, width),
          _buildFilterBar(state, summary),
          if (state.isLoading && state.accounts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (isDesktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 7,
                  child: Container(
                    decoration: const BoxDecoration(
                      border: Border(
                        right: BorderSide(color: AppColors.border, width: 1),
                      ),
                    ),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: _buildAccountsGridSection(state, width),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: _buildAllocationAndTransferPanel(
                      state,
                      summary,
                      activeAccounts,
                    ),
                  ),
                ),
              ],
            )
          else ...[
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: _buildAccountsGridSection(state, width),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: _buildAllocationAndTransferPanel(
                state,
                summary,
                activeAccounts,
              ),
            ),
          ],
          const Divider(),
          _buildTransferLogSection(state, accountsById),
        ],
      ),
    );
  }

  Widget _buildSubHeader(AccountsState state) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.sm,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SUB-SYSTEM // ACC-04',
                style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              Text(
                'SALDO & SUMBER DANA // LEDGER-ACC',
                style: AppTypography.headlineMd(),
              ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              BrutalistButton(
                label: 'REKONSILIASI',
                icon: Icons.refresh,
                variant: BrutalistButtonVariant.secondary,
                compact: true,
                onPressed: state.isLoading
                    ? null
                    : () => ref
                        .read(accountsControllerProvider.notifier)
                        .refresh(),
              ),
              BrutalistButton(
                label: '+ TAMBAH SUMBER DANA',
                compact: true,
                onPressed: () => _openAccountDialog(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKpiBar(AccountLiquiditySummary summary, double width) {
    final columns = width >= AppSpacing.desktopBreakpoint
        ? 4
        : (width >= AppSpacing.tabletBreakpoint ? 2 : 1);

    final cards = [
      _KpiTile(
        label: 'TOTAL LIKUIDITAS KAS',
        tag: 'KONSOLIDASI',
        value: CurrencyFormatter.formatIdr(summary.totalLiquidity),
        subtitle: '${summary.activeCount} Sumber Dana Aktif',
        footerLabel: 'STATUS AUDIT',
        footerValue: summary.lowBalanceAccounts.isEmpty
            ? 'REKONSILIASI PENUH'
            : '${summary.lowBalanceAccounts.length} DI BAWAH BATAS',
        footerColor: summary.lowBalanceAccounts.isEmpty
            ? AppColors.safeGreen
            : AppColors.warningAmber,
      ),
      _KpiTile(
        label: 'SALDO BANK TRANSFER',
        tag: '${summary.bankCount} AKUN',
        value: CurrencyFormatter.formatIdr(summary.bankTotal),
        subtitle: 'Rekening Bank Mahasiswa',
        footerLabel: 'PORSI KAS',
        footerValue:
            '${(summary.ratioFor(summary.bankTotal) * 100).toStringAsFixed(1)}% TOTAL',
      ),
      _KpiTile(
        label: 'DOMPET DIGITAL / E-WALLET',
        tag: '${summary.eWalletCount} AKUN',
        value: CurrencyFormatter.formatIdr(summary.eWalletTotal),
        subtitle: 'GoPay, OVO, ShopeePay, QRIS',
        footerLabel: 'PORSI KAS',
        footerValue:
            '${(summary.ratioFor(summary.eWalletTotal) * 100).toStringAsFixed(1)}% TOTAL',
      ),
      _KpiTile(
        label: 'KAS FISIK & CADANGAN',
        tag: '${summary.cashAndInvestmentCount} AKUN',
        value: CurrencyFormatter.formatIdr(summary.cashAndInvestmentTotal),
        subtitle: 'Dompet Tunai & Instrumen Pasif',
        footerLabel: 'PORSI KAS',
        footerValue:
            '${(summary.ratioFor(summary.cashAndInvestmentTotal) * 100).toStringAsFixed(1)}% TOTAL',
      ),
    ];

    if (columns == 1) {
      return Column(
        children: cards
            .map(
              (c) => Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: AppColors.border, width: 1),
                  ),
                ),
                child: c,
              ),
            )
            .toList(growable: false),
      );
    }

    if (columns == 2) {
      return Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[0]),
                  const VerticalDivider(width: 1),
                  Expanded(child: cards[1]),
                ],
              ),
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[2]),
                  const VerticalDivider(width: 1),
                  Expanded(child: cards[3]),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: cards[0]),
            const VerticalDivider(width: 1),
            Expanded(child: cards[1]),
            const VerticalDivider(width: 1),
            Expanded(child: cards[2]),
            const VerticalDivider(width: 1),
            Expanded(child: cards[3]),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterBar(
    AccountsState state,
    AccountLiquiditySummary summary,
  ) {
    final tabs = [
      (AccountFilterTab.all, 'SEMUA SUMBER DANA (${state.accounts.length})'),
      (AccountFilterTab.bank, 'REKENING BANK (${summary.bankCount})'),
      (AccountFilterTab.eWallet, 'E-WALLET (${summary.eWalletCount})'),
      (
        AccountFilterTab.cashAndInvestment,
        'KAS TUNAI & INVESTASI (${summary.cashAndInvestmentCount})',
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: tabs.map((tab) {
            final selected = state.selectedFilter == tab.$1;
            return Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: InkWell(
                onTap: () => ref
                    .read(accountsControllerProvider.notifier)
                    .setFilter(tab.$1),
                borderRadius: AppBorders.zeroRadius,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 6,
                  ),
                  color: selected ? AppColors.primary : Colors.transparent,
                  child: Text(
                    tab.$2,
                    maxLines: 1,
                    softWrap: false,
                    style: AppTypography.labelSm(
                      color:
                          selected ? AppColors.onPrimary : AppColors.onSurface,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            );
          }).toList(growable: false),
        ),
      ),
    );
  }

  Widget _buildAccountsGridSection(AccountsState state, double width) {
    final accounts = state.filteredAccounts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 1),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'KOMPARTEMEN SALDO AKTIF [${accounts.length}]',
                  style: AppTypography.labelLg(),
                ),
              ),
              Text(
                'AUTO-AUDIT: OK',
                style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (accounts.isEmpty)
          BrutalistCard(
            backgroundColor: AppColors.surface,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                const MascotWidget(
                  mascot: InisiatorMascot.pegangKoin,
                  width: 64,
                  height: 64,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Belum ada sumber dana pada kategori ini',
                  style: AppTypography.headlineSm(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Tambahkan rekening bank, e-wallet, atau kas tunai agar saldo otomatis terpantau saat transaksi dicatat.',
                  style: AppTypography.bodySm(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                BrutalistButton(
                  label: '+ TAMBAH SUMBER DANA',
                  compact: true,
                  onPressed: () => _openAccountDialog(),
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 520;
              if (!twoCols) {
                return Column(
                  children: [
                    for (var i = 0; i < accounts.length; i++) ...[
                      _AccountCard(
                        account: accounts[i],
                        isPrimaryCard: i == 0,
                        onEdit: () =>
                            _openAccountDialog(existing: accounts[i]),
                        onDelete: () => _confirmDeleteAccount(accounts[i]),
                      ),
                      if (i != accounts.length - 1)
                        const SizedBox(height: AppSpacing.md),
                    ],
                  ],
                );
              }

              final rows = <Widget>[];
              for (var i = 0; i < accounts.length; i += 2) {
                final first = accounts[i];
                final second = i + 1 < accounts.length ? accounts[i + 1] : null;
                rows.add(
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _AccountCard(
                            account: first,
                            isPrimaryCard: i == 0,
                            onEdit: () => _openAccountDialog(existing: first),
                            onDelete: () => _confirmDeleteAccount(first),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: second != null
                              ? _AccountCard(
                                  account: second,
                                  isPrimaryCard: false,
                                  onEdit: () =>
                                      _openAccountDialog(existing: second),
                                  onDelete: () =>
                                      _confirmDeleteAccount(second),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                );
                if (i + 2 < accounts.length) {
                  rows.add(const SizedBox(height: AppSpacing.md));
                }
              }
              return Column(children: rows);
            },
          ),
      ],
    );
  }

  Widget _buildAllocationAndTransferPanel(
    AccountsState state,
    AccountLiquiditySummary summary,
    List<CashAccount> activeAccounts,
  ) {
    final bankPct = summary.ratioFor(summary.bankTotal);
    final eWalletPct = summary.ratioFor(summary.eWalletTotal);
    final cashPct = summary.ratioFor(summary.cashTotal);
    final invPct = summary.ratioFor(summary.investmentTotal);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrutalistCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'DISTRIBUSI ALOKASI KAS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLg(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'RASIO AKTIF',
                    style: AppTypography.labelSm(color: AppColors.inkMuted),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                height: 22,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: summary.totalLiquidity <= 0
                    ? Center(
                        child: Text(
                          'BELUM ADA SALDO',
                          style: AppTypography.labelSm(
                            color: AppColors.inkMuted,
                          ),
                        ),
                      )
                    : Row(
                        children: [
                          if (bankPct > 0)
                            Expanded(
                              flex: (bankPct * 1000).round().clamp(1, 1000),
                              child: Container(color: AppColors.primary),
                            ),
                          if (eWalletPct > 0)
                            Expanded(
                              flex: (eWalletPct * 1000).round().clamp(1, 1000),
                              child:
                                  Container(color: AppColors.onSurfaceVariant),
                            ),
                          if (cashPct > 0)
                            Expanded(
                              flex: (cashPct * 1000).round().clamp(1, 1000),
                              child: Container(color: AppColors.outline),
                            ),
                          if (invPct > 0)
                            Expanded(
                              flex: (invPct * 1000).round().clamp(1, 1000),
                              child: Container(color: AppColors.outlineVariant),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: AppSpacing.md),
              _AllocationRow(
                swatchColor: AppColors.primary,
                label: 'Rekening Bank',
                amount: summary.bankTotal,
                ratio: bankPct,
              ),
              _AllocationRow(
                swatchColor: AppColors.onSurfaceVariant,
                label: 'Dompet Digital (E-Wallet)',
                amount: summary.eWalletTotal,
                ratio: eWalletPct,
              ),
              _AllocationRow(
                swatchColor: AppColors.outline,
                label: 'Kas Fisik & Tunai',
                amount: summary.cashTotal,
                ratio: cashPct,
              ),
              _AllocationRow(
                swatchColor: AppColors.outlineVariant,
                label: 'Cadangan & Investasi',
                amount: summary.investmentTotal,
                ratio: invPct,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        BrutalistCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          backgroundColor: AppColors.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'KESEHATAN SALDO & BATAS DARURAT',
                style: AppTypography.labelLg(),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (summary.lowBalanceAccounts.isEmpty)
                Text(
                  activeAccounts.isEmpty
                      ? 'Tambahkan sumber dana dan batas minimum untuk memantau ketahanan kas.'
                      : 'Semua akun aktif berada di atas ambang batas darurat yang ditetapkan.',
                  style: AppTypography.bodySm(
                    color: activeAccounts.isEmpty
                        ? AppColors.onSurfaceVariant
                        : AppColors.safeGreen,
                  ),
                )
              else
                ...summary.lowBalanceAccounts.map(
                  (acc) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.warningAmberTint,
                        border: Border.all(
                          color: AppColors.warningAmber,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '${acc.name}: saldo ${CurrencyFormatter.formatIdr(acc.balance)} di bawah batas minimum ${CurrencyFormatter.formatIdr(acc.minimumThreshold)}.',
                        style: AppTypography.bodySm(
                          color: AppColors.warningAmber,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        BrutalistCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          borderColor: AppColors.primary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'PINDAH SALDO CEPAT',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLg(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'ANTAR AKUN',
                    style: AppTypography.labelSm(color: AppColors.safeGreen),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (activeAccounts.length < 2)
                Text(
                  'Tambahkan minimal 2 sumber dana aktif untuk melakukan transfer antar akun.',
                  style: AppTypography.bodySm(),
                )
              else ...[
                _AccountDropdownField(
                  label: 'DARI SUMBER',
                  accounts: activeAccounts,
                  selectedId: _fromAccountId,
                  onChanged: (id) => setState(() => _fromAccountId = id),
                ),
                const SizedBox(height: AppSpacing.sm),
                _AccountDropdownField(
                  label: 'KE REKENING / WALLET',
                  accounts: activeAccounts,
                  selectedId: _toAccountId,
                  onChanged: (id) => setState(() => _toAccountId = id),
                ),
                const SizedBox(height: AppSpacing.sm),
                BrutalistInput(
                  controller: _transferAmountController,
                  label: 'Nominal Transfer (Rp)',
                  hintText: '300000',
                  prefixText: 'Rp',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
                const SizedBox(height: AppSpacing.sm),
                BrutalistInput(
                  controller: _transferNoteController,
                  label: 'Catatan Transfer (Opsional)',
                  hintText: 'Contoh: Top-up mingguan kantin',
                ),
                const SizedBox(height: AppSpacing.md),
                BrutalistButton(
                  label: 'EKSEKUSI PEMINDAHBUKUAN',
                  expand: true,
                  isLoading: state.isSubmitting,
                  onPressed: () => _executeTransfer(activeAccounts),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTransferLogSection(
    AccountsState state,
    Map<int, CashAccount> accountsById,
  ) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'LOG MUTASI & TRANSFER INTERNAL (INTER-LEDGER)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLg(),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '${state.transfers.length} ENTRI',
                style: AppTypography.labelSm(color: AppColors.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (state.transfers.isEmpty)
            BrutalistCard(
              backgroundColor: AppColors.surface,
              child: Text(
                'Belum ada riwayat pindah saldo antar akun.',
                style: AppTypography.bodySm(),
              ),
            )
          else
            BrutalistCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: state.transfers.map((transfer) {
                  final fromName =
                      accountsById[transfer.fromAccountId]?.name ??
                          'Akun #${transfer.fromAccountId}';
                  final toName = accountsById[transfer.toAccountId]?.name ??
                      'Akun #${transfer.toAccountId}';
                  return Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: AppColors.border, width: 1),
                      ),
                    ),
                    child: Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.xs,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$fromName -> $toName',
                              style: AppTypography.labelLg(),
                            ),
                            Text(
                              '${DateFormatter.formatDateTimeWib(transfer.transferredAt.toLocal())}${transfer.note != null ? ' • ${transfer.note}' : ''}',
                              style: AppTypography.bodySm(),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              CurrencyFormatter.formatIdr(transfer.amount),
                              style: AppTypography.labelLg(),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            const BrutalistBadge(
                              label: 'SUKSES',
                              tone: BrutalistBadgeTone.safe,
                              compact: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(growable: false),
              ),
            ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.tag,
    required this.value,
    required this.subtitle,
    required this.footerLabel,
    required this.footerValue,
    this.footerColor = AppColors.primary,
  });

  final String label;
  final String tag;
  final String value;
  final String subtitle;
  final String footerLabel;
  final String footerValue;
  final Color footerColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      color: AppColors.surfaceLowest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              BrutalistBadge(label: tag, compact: true),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            value,
            style: AppTypography.headlineLg().copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySm(),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.surfaceContainer, width: 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    footerLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    footerValue,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: AppTypography.labelSm(color: footerColor)
                        .copyWith(fontWeight: FontWeight.w700),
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

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.account,
    required this.isPrimaryCard,
    required this.onEdit,
    required this.onDelete,
  });

  final CashAccount account;
  final bool isPrimaryCard;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return BrutalistCard(
      backgroundColor: AppColors.surface,
      borderColor:
          account.isBelowThreshold ? AppColors.warningAmber : AppColors.outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.type.shortTag,
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      account.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headlineSm(),
                    ),
                    if (account.accountNumber != null &&
                        account.accountNumber!.isNotEmpty)
                      Text(
                        account.accountNumber!,
                        style: AppTypography.bodySm(),
                      ),
                  ],
                ),
              ),
              if (isPrimaryCard)
                const MascotWidget(
                  mascot: InisiatorMascot.hitamPetak,
                  width: 30,
                  height: 30,
                )
              else if (!account.isActive)
                const BrutalistBadge(
                  label: 'NONAKTIF',
                  tone: BrutalistBadgeTone.neutral,
                  compact: true,
                )
              else if (account.isBelowThreshold)
                const BrutalistBadge(
                  label: 'RENDAH',
                  tone: BrutalistBadgeTone.warning,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'SALDO TERSEDIA',
            style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
          ),
          Text(
            CurrencyFormatter.formatIdr(account.balance),
            style: AppTypography.headlineMd().copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (account.minimumThreshold > 0)
                  Flexible(
                    child: Text(
                      'Min: ${CurrencyFormatter.formatIdr(account.minimumThreshold)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSm(),
                    ),
                  )
                else
                  Text(
                    account.isActive ? 'AKTIF' : 'NONAKTIF',
                    style: AppTypography.labelSm(
                      color: account.isActive
                          ? AppColors.safeGreen
                          : AppColors.inkMuted,
                    ),
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: onEdit,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          'UBAH',
                          style: AppTypography.labelSm(color: AppColors.primary)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: onDelete,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          'HAPUS',
                          style:
                              AppTypography.labelSm(color: AppColors.dangerRed)
                                  .copyWith(fontWeight: FontWeight.w700),
                        ),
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

class _AllocationRow extends StatelessWidget {
  const _AllocationRow({
    required this.swatchColor,
    required this.label,
    required this.amount,
    required this.ratio,
  });

  final Color swatchColor;
  final String label;
  final double amount;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(width: 10, height: 10, color: swatchColor),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySm(color: AppColors.onSurface),
            ),
          ),
          Text(
            '${CurrencyFormatter.formatIdr(amount)} (${(ratio * 100).toStringAsFixed(1)}%)',
            style: AppTypography.labelSm(color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}

class _AccountDropdownField extends StatelessWidget {
  const _AccountDropdownField({
    required this.label,
    required this.accounts,
    required this.selectedId,
    required this.onChanged,
  });

  final String label;
  final List<CashAccount> accounts;
  final int? selectedId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<int>(
          initialValue: selectedId,
          isExpanded: true,
          decoration: const InputDecoration(),
          items: accounts
              .map(
                (acc) => DropdownMenuItem<int>(
                  value: acc.id,
                  child: Text(
                    '${acc.name} (${CurrencyFormatter.formatIdr(acc.balance)})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySm(color: AppColors.primary),
                  ),
                ),
              )
              .toList(growable: false),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _InlineAlert extends StatelessWidget {
  const _InlineAlert({
    required this.message,
    required this.color,
    required this.bgColor,
  });

  final String message;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          bottom: BorderSide(color: color, width: 1),
        ),
      ),
      child: Text(message, style: AppTypography.bodySm(color: color)),
    );
  }
}
