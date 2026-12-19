import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/period_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_badge.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_card.dart';
import '../../../core/widgets/mascot_widget.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../accounts/domain/cash_account.dart';
import '../application/transactions_providers.dart';
import '../domain/ledger_transaction.dart';
import 'widgets/category_manager_dialog.dart';
import 'widgets/transaction_drawer.dart';

/// Halaman Buku Kas Harian & Transaksi (`02_transaksi_drawer`, `UC-04` - `UC-08`).
class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(LedgerTransaction tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('HAPUS TRANSAKSI?', style: AppTypography.headlineSm()),
        content: Text(
          'Menghapus transaksi ${CurrencyFormatter.formatIdr(tx.amount)} juga akan merekonsiliasi saldo akun terkait.',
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
          .read(transactionsControllerProvider.notifier)
          .deleteTransaction(tx.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final txState = ref.watch(transactionsControllerProvider);
    final accountsState = ref.watch(accountsControllerProvider);
    final period = ref.watch(ledgerPeriodProvider);
    final accountsById = {
      for (final acc in accountsState.accounts) acc.id: acc,
    };
    final categoriesById = txState.categoriesById;
    final filtered = txState.filteredTransactions(accountsById);
    final summary = txState.periodSummary;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(period),
          if (txState.errorMessage != null)
            _StripAlert(
              message: txState.errorMessage!,
              color: AppColors.dangerRed,
              bgColor: AppColors.dangerRedTint,
            ),
          if (txState.infoMessage != null)
            _StripAlert(
              message: txState.infoMessage!,
              color: AppColors.safeGreen,
              bgColor: AppColors.safeGreenTint,
            ),
          _buildSummaryBar(summary, width),
          _buildFilterControls(txState, accountsState.accounts),
          if (txState.isLoading && txState.transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: BrutalistCard(
                backgroundColor: AppColors.surface,
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    const MascotWidget(
                      mascot: InisiatorMascot.tidur,
                      width: 88,
                      height: 52,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      txState.transactions.isEmpty
                          ? 'Belum ada transaksi di periode ini'
                          : 'Tidak ada transaksi yang cocok dengan filter',
                      style: AppTypography.headlineSm(),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Catat pemasukan atau pengeluaran baru untuk mulai melacak arus kas Anda.',
                      style: AppTypography.bodySm(),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      alignment: WrapAlignment.center,
                      children: [
                        if (txState.transactions.isNotEmpty)
                          BrutalistButton(
                            label: 'RESET FILTER',
                            variant: BrutalistButtonVariant.secondary,
                            compact: true,
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(transactionsControllerProvider.notifier)
                                  .clearFilters();
                            },
                          ),
                        BrutalistButton(
                          label: '+ CATAT TRANSAKSI',
                          compact: true,
                          onPressed: () => showTransactionDrawer(context),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else if (isDesktop)
            _buildDesktopLedgerTable(filtered, categoriesById, accountsById)
          else
            _buildMobileLedgerList(filtered, categoriesById, accountsById),
        ],
      ),
    );
  }

  Widget _buildHeader(LedgerPeriod period) {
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
                'MODUL 02 // BUKU KAS HARIAN (${DateFormatter.formatMonthYearUpper(period.year, period.month)})',
                style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              Text(
                'TRANSAKSI & MUTASI KAS',
                style: AppTypography.headlineMd(),
              ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              BrutalistButton(
                label: 'KELOLA KATEGORI',
                icon: Icons.category_outlined,
                variant: BrutalistButtonVariant.secondary,
                compact: true,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const CategoryManagerDialog(),
                ),
              ),
              BrutalistButton(
                label: '+ CATAT TRANSAKSI',
                compact: true,
                onPressed: () => showTransactionDrawer(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryBar(TransactionSummary summary, double width) {
    final cards = [
      _SummaryCell(
        label: 'PEMASUKAN PERIODE',
        value: CurrencyFormatter.formatIdr(summary.totalIncome, showSign: true),
        valueColor: AppColors.safeGreen,
        meta: '${summary.count} Total Entri',
      ),
      _SummaryCell(
        label: 'PENGELUARAN PERIODE',
        value: CurrencyFormatter.formatIdr(-summary.totalExpense),
        valueColor: AppColors.dangerRed,
        meta: 'Mutasi Keluar',
      ),
      _SummaryCell(
        label: 'ARUS KAS BERSIH',
        value: CurrencyFormatter.formatIdr(summary.netCashflow, showSign: true),
        valueColor: summary.netCashflow >= 0
            ? AppColors.safeGreen
            : AppColors.dangerRed,
        meta: 'Selisih Masuk - Keluar',
      ),
    ];

    if (width < AppSpacing.tabletBreakpoint) {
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
          ],
        ),
      ),
    );
  }

  Widget _buildFilterControls(
    TransactionsState txState,
    List<CashAccount> accounts,
  ) {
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
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _TypeTab(
            label: 'SEMUA',
            selected: txState.typeFilter == null,
            onTap: () => ref
                .read(transactionsControllerProvider.notifier)
                .setTypeFilter(null),
          ),
          _TypeTab(
            label: 'PENGELUARAN',
            selected: txState.typeFilter == TransactionType.expense,
            onTap: () => ref
                .read(transactionsControllerProvider.notifier)
                .setTypeFilter(TransactionType.expense),
          ),
          _TypeTab(
            label: 'PEMASUKAN',
            selected: txState.typeFilter == TransactionType.income,
            onTap: () => ref
                .read(transactionsControllerProvider.notifier)
                .setTypeFilter(TransactionType.income),
          ),
          SizedBox(
            width: 180,
            child: DropdownButtonFormField<int?>(
              initialValue: txState.categoryFilterId,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Semua Kategori'),
                ),
                ...txState.categories.map(
                  (c) => DropdownMenuItem<int?>(
                    value: c.id,
                    child: Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: (value) => ref
                  .read(transactionsControllerProvider.notifier)
                  .setCategoryFilter(value),
            ),
          ),
          SizedBox(
            width: 180,
            child: DropdownButtonFormField<int?>(
              initialValue: txState.accountFilterId,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Semua Sumber Dana'),
                ),
                ...accounts.map(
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
              onChanged: (value) => ref
                  .read(transactionsControllerProvider.notifier)
                  .setAccountFilter(value),
            ),
          ),
          SizedBox(
            width: 220,
            child: TextField(
              controller: _searchController,
              onChanged: (value) => ref
                  .read(transactionsControllerProvider.notifier)
                  .setSearchQuery(value),
              style: AppTypography.bodySm(color: AppColors.primary),
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'Cari entri...',
                prefixIcon: Icon(Icons.search, size: 16),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopLedgerTable(
    List<LedgerTransaction> items,
    Map<int, TransactionCategory> categoriesById,
    Map<int, CashAccount> accountsById,
  ) {
    return Container(
      color: AppColors.surfaceLowest,
      child: Column(
        children: [
          Container(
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
            child: Row(
              children: [
                SizedBox(
                  width: 120,
                  child: Text('TANGGAL', style: AppTypography.labelSm()),
                ),
                SizedBox(
                  width: 150,
                  child: Text('KATEGORI', style: AppTypography.labelSm()),
                ),
                Expanded(
                  child: Text(
                    'DESKRIPSI TRANSAKSI',
                    style: AppTypography.labelSm(),
                  ),
                ),
                SizedBox(
                  width: 160,
                  child: Text('SUMBER DANA', style: AppTypography.labelSm()),
                ),
                SizedBox(
                  width: 150,
                  child: Text(
                    'NOMINAL',
                    textAlign: TextAlign.right,
                    style: AppTypography.labelSm(),
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: Text(
                    'AKSI',
                    textAlign: TextAlign.right,
                    style: AppTypography.labelSm(),
                  ),
                ),
              ],
            ),
          ),
          ...items.map((tx) {
            final category = categoriesById[tx.categoryId];
            final account =
                tx.accountId != null ? accountsById[tx.accountId!] : null;
            final isIncome = tx.type == TransactionType.income;
            final signedAmount = isIncome ? tx.amount : -tx.amount;

            return Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: 12,
              ),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppColors.border, width: 1),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(
                      DateFormatter.formatShort(tx.transactionDate),
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 150,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: BrutalistBadge(
                        label: category?.name.toUpperCase() ?? 'KATEGORI',
                        tone: isIncome
                            ? BrutalistBadgeTone.safe
                            : BrutalistBadgeTone.neutral,
                        compact: true,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            (tx.description ?? '').trim().isNotEmpty
                                ? tx.description!
                                : (category?.name ?? 'Transaksi'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyMd(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        if (tx.source != TransactionSource.manual) ...[
                          const SizedBox(width: AppSpacing.xs),
                          BrutalistBadge(
                            label: tx.source.badgeLabel,
                            tone: BrutalistBadgeTone.neutral,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 160,
                    child: Text(
                      account?.name ?? 'Manual / Umum',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 150,
                    child: Text(
                      CurrencyFormatter.formatIdr(signedAmount, showSign: true),
                      textAlign: TextAlign.right,
                      style: AppTypography.labelLg(
                        color: isIncome
                            ? AppColors.safeGreen
                            : AppColors.dangerRed,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 96,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          onPressed: () =>
                              showTransactionDrawer(context, existing: tx),
                          tooltip: 'Ubah transaksi',
                          icon: const Icon(Icons.edit_outlined, size: 17),
                        ),
                        IconButton(
                          onPressed: () => _confirmDelete(tx),
                          tooltip: 'Hapus transaksi',
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 17,
                            color: AppColors.dangerRed,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMobileLedgerList(
    List<LedgerTransaction> items,
    Map<int, TransactionCategory> categoriesById,
    Map<int, CashAccount> accountsById,
  ) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: items.map((tx) {
          final category = categoriesById[tx.categoryId];
          final account =
              tx.accountId != null ? accountsById[tx.accountId!] : null;
          final isIncome = tx.type == TransactionType.income;
          final signedAmount = isIncome ? tx.amount : -tx.amount;

          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: BrutalistCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: BrutalistBadge(
                          label: category?.name.toUpperCase() ?? 'KATEGORI',
                          tone: isIncome
                              ? BrutalistBadgeTone.safe
                              : BrutalistBadgeTone.neutral,
                          compact: true,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        DateFormatter.formatShort(tx.transactionDate),
                        style: AppTypography.labelSm(),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          (tx.description ?? '').trim().isNotEmpty
                              ? tx.description!
                              : (category?.name ?? 'Transaksi'),
                          style: AppTypography.labelLg(),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        CurrencyFormatter.formatIdr(
                          signedAmount,
                          showSign: true,
                        ),
                        style: AppTypography.labelLg(
                          color: isIncome
                              ? AppColors.safeGreen
                              : AppColors.dangerRed,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        account?.name ?? 'Manual / Umum',
                        style: AppTypography.bodySm(),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () =>
                                showTransactionDrawer(context, existing: tx),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Text(
                                'UBAH',
                                style: AppTypography.labelSm(
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          InkWell(
                            onTap: () => _confirmDelete(tx),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Text(
                                'HAPUS',
                                style: AppTypography.labelSm(
                                  color: AppColors.dangerRed,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }).toList(growable: false),
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.meta,
  });

  final String label;
  final String value;
  final Color valueColor;
  final String meta;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      color: AppColors.surfaceLowest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: AppTypography.headlineLg(color: valueColor)
                .copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(meta, style: AppTypography.bodySm()),
        ],
      ),
    );
  }
}

class _TypeTab extends StatelessWidget {
  const _TypeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surfaceLowest,
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: 1,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: AppTypography.labelSm(
            color: selected ? AppColors.onPrimary : AppColors.primary,
          ).copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _StripAlert extends StatelessWidget {
  const _StripAlert({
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
