import '../../friends/social.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../application/split_bills_providers.dart';
import '../domain/bill_calculation_service.dart';
import '../domain/split_bill.dart';
import 'split_bill_form_dialog.dart';

/// Halaman Split Bill DOMAS mengikuti Google Stitch (`split_bill.html`).
class SplitBillPage extends ConsumerStatefulWidget {
  const SplitBillPage({super.key});

  @override
  ConsumerState<SplitBillPage> createState() => _SplitBillPageState();
}

class _SplitBillPageState extends ConsumerState<SplitBillPage> {
  bool _mobileShowDetail = false;
  String? _copiedBillId;

  Future<void> _copyGuestLink(SplitBill bill) async {
    final url = AppConfig.guestBillUrl(bill.guestToken);
    try {
      await Clipboard.setData(ClipboardData(text: url));
    } catch (_) {}
    if (!mounted) return;
    setState(() => _copiedBillId = bill.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Tautan tamu untuk "${bill.title}" disalin.')),
    );
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && _copiedBillId == bill.id) {
        setState(() => _copiedBillId = null);
      }
    });
  }

  Future<void> _showQrDialog(SplitBill bill) async {
    final url = AppConfig.guestBillUrl(bill.guestToken);
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.surfaceLowest,
        shape: RoundedRectangleBorder(
          borderRadius: AppBorders.cardRadius,
          side: const BorderSide(color: AppColors.border),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'QR Struk Digital Tamu',
                  style: AppTypography.headlineSm(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  bill.title,
                  style: AppTypography.bodySm(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLowest,
                      borderRadius: AppBorders.cardRadius,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: QrImageView(
                      data: url,
                      size: 196,
                      backgroundColor: AppColors.surfaceLowest,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: AppColors.onSurface,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppBorders.controlRadius,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SelectableText(
                    url,
                    style: AppTypography.monoMd().copyWith(fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        _copyGuestLink(bill);
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Salin Link'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Tutup'),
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

  Future<void> _sendWhatsAppReminder(
    SplitBill bill,
    SplitBillMember member,
  ) async {
    final guestUrl = AppConfig.guestBillUrl(bill.guestToken);
    final message = WhatsAppBillingHelper.buildReminderMessage(
      memberName: member.name,
      billTitle: bill.title,
      amountOwed: member.amountOwed,
      guestUrl: guestUrl,
      paymentInfo: bill.paymentInfo,
    );
    final uri = WhatsAppBillingHelper.buildWhatsAppUri(
      rawPhone: member.phoneNumber,
      memberName: member.name,
      billTitle: bill.title,
      amountOwed: member.amountOwed,
      guestUrl: guestUrl,
      paymentInfo: bill.paymentInfo,
    );

    if (uri == null) {
      try {
        await Clipboard.setData(ClipboardData(text: message));
      } catch (_) {}
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Draf pesan WhatsApp untuk ${member.name} disalin ke clipboard.',
          ),
        ),
      );
      return;
    }

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      try {
        await Clipboard.setData(ClipboardData(text: message));
      } catch (_) {}
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tidak dapat membuka WhatsApp otomatis. Pesan untuk ${member.name} disalin.',
          ),
        ),
      );
    }
  }

  Future<void> _handleCardWhatsAppAction(SplitBillBundle bundle) async {
    final unpaidMembers = bundle.members
        .where((m) => !m.isPaid)
        .toList(growable: false);
    if (unpaidMembers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua peserta sudah melunasi tagihan.')),
      );
      return;
    }
    if (unpaidMembers.length == 1) {
      await _sendWhatsAppReminder(bundle.bill, unpaidMembers.first);
      return;
    }

    final chosen = await showDialog<SplitBillMember>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tagih via WhatsApp', style: AppTypography.headlineSm()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pilih peserta yang ingin dikirim pengingat tagihan:',
              style: AppTypography.bodySm(),
            ),
            const SizedBox(height: 12),
            ...unpaidMembers.map(
              (m) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(m),
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(m.name, overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        CurrencyFormatter.formatIdr(m.amountOwed),
                        style: AppTypography.labelMd(
                          color: AppColors.onTintRed,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
        ],
      ),
    );

    if (chosen != null) {
      await _sendWhatsAppReminder(bundle.bill, chosen);
    }
  }

  Future<void> _copyReceiptSummary(SplitBillBundle bundle) async {
    final bill = bundle.bill;
    final guestUrl = AppConfig.guestBillUrl(bill.guestToken);
    final lines = <String>[
      'STRUK SPLIT BILL: ${bill.title} (${bill.shortLedgerCode})',
      'Total Tagihan: ${CurrencyFormatter.formatIdr(bill.totalAmount)}',
      if (bill.paymentInfo != null && bill.paymentInfo!.trim().isNotEmpty)
        'Tujuan Pembayaran: ${bill.paymentInfo!.trim()}',
      '',
      'Daftar Peserta:',
      ...bundle.members.map(
        (m) =>
            '- ${m.name}: ${CurrencyFormatter.formatIdr(m.amountOwed)} [${m.isPaid ? 'Lunas' : 'Belum Lunas'}]',
      ),
      '',
      'Link Tamu: $guestUrl',
    ];
    try {
      await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ringkasan struk disalin ke clipboard.')),
    );
  }

  Future<void> _confirmCompleteBill(SplitBillBundle bundle) async {
    final txState = ref.read(transactionsControllerProvider);
    final accounts = ref
        .read(accountsControllerProvider)
        .accounts
        .where((a) => a.isActive)
        .toList(growable: false);
    final incomeCategories = txState.categories
        .where((c) => c.type == TransactionType.income)
        .toList(growable: false);

    int? selectedCategoryId =
        incomeCategories
            .where((c) => c.name.toLowerCase().contains('patungan'))
            .firstOrNull
            ?.id ??
        incomeCategories.firstOrNull?.id;
    int? selectedAccountId = bundle.bill.accountId ?? accounts.firstOrNull?.id;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Dialog(
              backgroundColor: AppColors.surfaceLowest,
              shape: RoundedRectangleBorder(
                borderRadius: AppBorders.cardRadius,
                side: const BorderSide(color: AppColors.border),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Tutup Acara & Catat Pemasukan',
                        style: AppTypography.headlineSm(),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Acara "${bundle.bill.title}" akan ditandai selesai dan seluruh pelunasan peserta dicatat ke Buku Kas.',
                        style: AppTypography.bodySm(),
                      ),
                      if (bundle.unpaidMemberCount > 0) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.tintYellow,
                            borderRadius: AppBorders.controlRadius,
                            border: Border.all(color: AppColors.googleYellow),
                          ),
                          child: Text(
                            'Catatan: Masih ada ${bundle.unpaidMemberCount} peserta belum lunas (${CurrencyFormatter.formatIdr(bundle.unpaidReceivableAmount)}). Menutup acara akan menandai seluruh tagihan selesai.',
                            style: AppTypography.bodySm(
                              color: AppColors.onTintYellow,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (incomeCategories.isNotEmpty) ...[
                        Text(
                          'Kategori Pemasukan',
                          style: AppTypography.labelMd(),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<int?>(
                          initialValue: selectedCategoryId,
                          isExpanded: true,
                          items: incomeCategories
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
                              setDialogState(() => selectedCategoryId = val),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (accounts.isNotEmpty) ...[
                        Text(
                          'Akun Kas Penerima Dana',
                          style: AppTypography.labelMd(),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<int?>(
                          initialValue: selectedAccountId,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Tanpa akun kas spesifik'),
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
                          onChanged: (val) =>
                              setDialogState(() => selectedAccountId = val),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Batal'),
                          ),
                          const SizedBox(width: 10),
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Tutup Acara'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed == true) {
      await ref
          .read(splitBillsControllerProvider.notifier)
          .completeSplitBill(
            splitBillId: bundle.bill.id,
            categoryId: selectedCategoryId,
            accountId: selectedAccountId,
          );
    }
  }

  Future<void> _confirmDeleteBill(SplitBillBundle bundle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus Split Bill?', style: AppTypography.headlineSm()),
        content: Text(
          'Acara "${bundle.bill.title}" beserta rincian peserta dan item akan dihapus permanen.',
          style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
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
      final ok = await ref
          .read(splitBillsControllerProvider.notifier)
          .deleteSplitBill(bundle.bill.id);
      if (ok && mounted) {
        setState(() => _mobileShowDetail = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(splitBillsControllerProvider);
    final userName = ref.watch(authControllerProvider).user?.name ?? 'Kamu';
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;
    final isTabletOrDesktop = width >= AppSpacing.tabletBreakpoint;
    final selectedBundle = state.selectedBundle;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isTabletOrDesktop ? 24 : 16,
        isTabletOrDesktop ? 24 : 16,
        isTabletOrDesktop ? 24 : 16,
        isDesktop ? 88 : 104,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1152),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.errorMessage != null) ...[
                _FeedbackBanner(
                  message: state.errorMessage!,
                  isError: true,
                  onClose: () => ref
                      .read(splitBillsControllerProvider.notifier)
                      .clearFeedback(),
                ),
                const SizedBox(height: 16),
              ] else if (state.infoMessage != null) ...[
                _FeedbackBanner(
                  message: state.infoMessage!,
                  isError: false,
                  onClose: () => ref
                      .read(splitBillsControllerProvider.notifier)
                      .clearFeedback(),
                ),
                const SizedBox(height: 16),
              ],

              // 1. Top Summary: Two compact stat pills side-by-side
              _buildStatPillsRow(state, width),
              const SizedBox(height: 20),

              // 2. Action & Filter Row
              _buildFilterAndActionRow(state, isDesktop),
              const SizedBox(height: 20),

              // 3. Master-Detail Content
              if (state.isLoading && state.bills.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (isDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 7,
                      child: _buildBillList(state, isDesktop: true),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 5,
                      child: selectedBundle == null
                          ? _buildEmptyDetailCard()
                          : _buildCalculatorDetailCard(
                              bundle: selectedBundle,
                              state: state,
                              ownerName: userName,
                            ),
                    ),
                  ],
                )
              else if (_mobileShowDetail && selectedBundle != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            setState(() => _mobileShowDetail = false),
                        icon: const Icon(Icons.arrow_back, size: 18),
                        label: const Text('Kembali ke Daftar'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildCalculatorDetailCard(
                      bundle: selectedBundle,
                      state: state,
                      ownerName: userName,
                    ),
                  ],
                )
              else
                _buildBillList(state, isDesktop: false),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatPillsRow(SplitBillsState state, double width) {
    if (width < 640) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.tintYellow,
                  borderRadius: AppBorders.cardRadius,
                  border: Border.all(color: AppColors.googleYellow),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Piutang',
                      style: AppTypography.labelSm(
                        color: AppColors.onTintYellow,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        CurrencyFormatter.formatIdr(
                          state.totalUnpaidReceivable,
                        ),
                        style: AppTypography.titleLg(),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${state.unpaidDebtorsCount} belum bayar',
                      style: AppTypography.labelSm(
                        color: state.unpaidDebtorsCount > 0
                            ? AppColors.onTintRed
                            : AppColors.onTintGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.tintBlue,
                  borderRadius: AppBorders.cardRadius,
                  border: Border.all(color: AppColors.googleBlue),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tagihan Aktif',
                      style: AppTypography.labelSm(color: AppColors.onTintBlue),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${state.activeBillsCount} Tagihan',
                        style: AppTypography.titleLg(),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      state.activeBillsCount > 0
                          ? 'Menunggu lunas'
                          : 'Semua lunas',
                      style: AppTypography.labelSm(color: AppColors.onTintBlue),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final piutangCard = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.tintYellow,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              borderRadius: AppBorders.controlRadius,
            ),
            child: const Icon(
              Icons.payments_outlined,
              size: 20,
              color: AppColors.onTintYellow,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Total Piutang',
                      style: AppTypography.labelMd(
                        color: AppColors.onTintYellow,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        CurrencyFormatter.formatIdr(
                          state.totalUnpaidReceivable,
                        ),
                        style: AppTypography.headlineMd(),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: state.unpaidDebtorsCount > 0
                        ? AppColors.tintRed
                        : AppColors.surfaceLowest,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Text(
                    '${state.unpaidDebtorsCount} belum bayar',
                    style: AppTypography.labelMd(
                      color: state.unpaidDebtorsCount > 0
                          ? AppColors.onTintRed
                          : AppColors.onTintGreen,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final aktifCard = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.tintBlue,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              borderRadius: AppBorders.controlRadius,
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              size: 20,
              color: AppColors.onTintBlue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Tagihan Aktif',
                      style: AppTypography.labelMd(color: AppColors.onTintBlue),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${state.activeBillsCount} Tagihan',
                        style: AppTypography.headlineMd(),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLowest,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Text(
                    state.activeBillsCount > 0
                        ? 'Menunggu lunas'
                        : 'Semua lunas',
                    style: AppTypography.labelMd(color: AppColors.onTintBlue),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: piutangCard),
          const SizedBox(width: 16),
          Expanded(child: aktifCard),
        ],
      ),
    );
  }

  Widget _buildFilterAndActionRow(SplitBillsState state, bool isDesktop) {
    final filterTabs = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _FilterPillTab(
          label: 'Semua',
          count: state.bills.length,
          selected: state.filter == SplitBillsFilter.all,
          onTap: () => ref
              .read(splitBillsControllerProvider.notifier)
              .setFilter(SplitBillsFilter.all),
        ),
        _FilterPillTab(
          label: 'Aktif',
          count: state.unpaidBillsCount,
          selected: state.filter == SplitBillsFilter.unpaid,
          onTap: () => ref
              .read(splitBillsControllerProvider.notifier)
              .setFilter(SplitBillsFilter.unpaid),
        ),
        _FilterPillTab(
          label: 'Lunas',
          count: state.settledBillsCount,
          selected: state.filter == SplitBillsFilter.settled,
          onTap: () => ref
              .read(splitBillsControllerProvider.notifier)
              .setFilter(SplitBillsFilter.settled),
        ),
      ],
    );

    final createBtn = FilledButton.icon(
      onPressed: () async {
        final created = await showSplitBillFormDialog(context, ref);
        if (created && !isDesktop && mounted) {
          setState(() => _mobileShowDetail = true);
        }
      },
      icon: const Icon(Icons.add, size: 18),
      label: const Text('Buat Split Bill'),
    );

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [filterTabs, createBtn],
    );
  }

  Widget _buildBillList(SplitBillsState state, {required bool isDesktop}) {
    final visible = state.filteredBills;
    final activeId = state.selectedBundle?.bill.id;

    if (visible.isEmpty) {
      return Container(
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
                Icons.group_outlined,
                size: 26,
                color: AppColors.onTintBlue,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada tagihan Split Bill',
              style: AppTypography.headlineSm(),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Catat patungan makan atau acara kampus, bagi per item + pajak/diskon secara proporsional, dan bagikan link tamu.',
              style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () async {
                final created = await showSplitBillFormDialog(context, ref);
                if (created && !isDesktop && mounted) {
                  setState(() => _mobileShowDetail = true);
                }
              },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Buat Split Bill'),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < visible.length; i++) ...[
          _buildBillCard(
            bundle: visible[i],
            isSelected: isDesktop && visible[i].bill.id == activeId,
            isDesktop: isDesktop,
          ),
          if (i != visible.length - 1) const SizedBox(height: 16),
        ],
      ],
    );
  }

  Widget _buildBillCard({
    required SplitBillBundle bundle,
    required bool isSelected,
    required bool isDesktop,
  }) {
    final bill = bundle.bill;
    final isCopied = _copiedBillId == bill.id;
    final isDone = bundle.isSettled || bundle.isAllPaid;

    void selectThisBill() {
      ref.read(splitBillsControllerProvider.notifier).selectBill(bill.id);
      if (!isDesktop) {
        setState(() => _mobileShowDetail = true);
      }
    }

    final isCompactMobile = MediaQuery.sizeOf(context).width < 640;

    return InkWell(
      onTap: selectThisBill,
      borderRadius: AppBorders.cardRadius,
      child: Container(
        padding: EdgeInsets.all(isCompactMobile ? 16 : 20),
        decoration: BoxDecoration(
          color: AppColors.surfaceLowest,
          borderRadius: AppBorders.cardRadius,
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isDone ? AppColors.tintGreen : AppColors.tintYellow,
                    borderRadius: AppBorders.controlRadius,
                  ),
                  child: Icon(
                    isDone ? Icons.check_circle_outline : Icons.restaurant,
                    size: 20,
                    color: isDone
                        ? AppColors.onTintGreen
                        : AppColors.onTintYellow,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bill.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleMd(),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${bill.createdAt != null ? DateFormatter.formatShort(bill.createdAt!) : bill.shortLedgerCode} · ${bundle.members.length} peserta',
                        style: AppTypography.bodySm(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      CurrencyFormatter.formatIdr(bill.totalAmount),
                      style: AppTypography.headlineSm(),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDone
                            ? AppColors.tintGreen
                            : AppColors.tintYellow,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        isDone ? 'Lunas' : 'Belum Lunas',
                        style: AppTypography.labelSm(
                          color: isDone
                              ? AppColors.onTintGreen
                              : AppColors.onTintYellow,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Participant chips with paid/unpaid dots
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: bundle.members
                  .map((m) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: m.isPaid
                                  ? AppColors.googleGreen
                                  : AppColors.googleRed,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(m.name, style: AppTypography.labelMd()),
                        ],
                      ),
                    );
                  })
                  .toList(growable: false),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 12),

            if (!isDone)
              TextButton.icon(
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Ingatkan di DOMAS'),
                onPressed: () async {
                  await remind(context, ref, bill.id, bundle.members);
                  if (mounted) {
                    await ref.read(splitBillsControllerProvider.notifier).refresh();
                  }
                },
              ),
            // Quick Action Row
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => _copyGuestLink(bill),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isCopied ? Icons.check : Icons.content_copy,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isCopied ? 'Tersalin' : 'Salin Link Tamu',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelMd(
                                color: AppColors.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isDone)
                      OutlinedButton(
                        onPressed: () => _handleCardWhatsAppAction(bundle),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          backgroundColor: AppColors.tintGreen,
                          foregroundColor: AppColors.onTintGreen,
                          side: const BorderSide(color: AppColors.googleGreen),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.chat_outlined, size: 15),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Tagih via WhatsApp',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelMd(
                                  color: AppColors.onTintGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                TextButton.icon(
                  onPressed: selectThisBill,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right, size: 16),
                  label: const Text('Rincian'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyDetailCard() {
    return Container(
      padding: const EdgeInsets.all(28),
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
              Icons.calculate_outlined,
              size: 26,
              color: AppColors.onTintBlue,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Kalkulator Split Bill',
            style: AppTypography.headlineSm(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Pilih salah satu tagihan di sebelah kiri untuk melihat rincian item, pajak/diskon proporsional, dan status pembayaran peserta.',
            style: AppTypography.bodySm(),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildCalculatorDetailCard({
    required SplitBillBundle bundle,
    required SplitBillsState state,
    required String ownerName,
  }) {
    final bill = bundle.bill;
    final membersById = <int, SplitBillMember>{
      for (final m in bundle.members) m.id: m,
    };
    final isCompact = MediaQuery.sizeOf(context).width < 460;

    return Container(
      padding: EdgeInsets.all(isCompact ? 16 : 24),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kalkulator Split Bill',
                      style: AppTypography.labelSm(color: AppColors.primary),
                    ),
                    const SizedBox(height: 2),
                    Text(bill.title, style: AppTypography.headlineSm()),
                    const SizedBox(height: 2),
                    Text(
                      '${bill.createdAt != null ? DateFormatter.formatShort(bill.createdAt!) : bill.shortLedgerCode} · Dibayar duluan oleh $ownerName',
                      style: AppTypography.bodySm(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                CurrencyFormatter.formatIdr(bill.totalAmount),
                style: AppTypography.titleLg(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 16),

          // Daftar Item
          Text('Daftar Item', style: AppTypography.labelMd()),
          const SizedBox(height: 10),
          if (bundle.items.isEmpty)
            Text('Belum ada rincian item.', style: AppTypography.bodySm())
          else
            ...bundle.items.map((item) {
              final assigns = bundle.assignmentsForItem(item.id);
              final assigneeNames = assigns.isEmpty
                  ? bundle.members.map((m) => m.name).toList()
                  : assigns
                        .map(
                          (a) =>
                              membersById[a.splitBillMemberId]?.name ??
                              'Peserta',
                        )
                        .toList();

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppBorders.controlRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item.quantity}x ${item.name}',
                            style: AppTypography.titleSm(),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: assigneeNames
                                .map((name) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.tintBlue,
                                      borderRadius: BorderRadius.circular(9999),
                                    ),
                                    child: Text(
                                      name,
                                      style: AppTypography.labelSm(
                                        color: AppColors.onTintBlue,
                                      ),
                                    ),
                                  );
                                })
                                .toList(growable: false),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      CurrencyFormatter.formatIdr(item.lineTotal),
                      style: AppTypography.titleSm(),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 8),

          // Subtotal, Pajak & Diskon Breakdown (auto-split proportionally)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: AppBorders.controlRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.calculate_outlined,
                        size: 16,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rincian Perhitungan',
                            style: AppTypography.labelMd(
                              color: AppColors.onSurface,
                            ),
                          ),
                          Text(
                            'Pajak & diskon dibagi otomatis sesuai porsi item tiap peserta.',
                            style: AppTypography.bodySm(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 8),
                _BreakdownLine(
                  label: 'Subtotal Semua Item',
                  value: CurrencyFormatter.formatIdr(bundle.itemsSubtotal),
                ),
                const SizedBox(height: 4),
                _BreakdownLine(
                  label: 'Pajak & Layanan (sesuai porsi)',
                  value: CurrencyFormatter.formatIdr(
                    bill.taxAmount,
                    showSign: bill.taxAmount > 0,
                  ),
                ),
                const SizedBox(height: 4),
                _BreakdownLine(
                  label: 'Diskon Promo (sesuai porsi)',
                  value: bill.discountAmount > 0
                      ? '-${CurrencyFormatter.formatIdr(bill.discountAmount)}'
                      : 'Rp 0',
                  color: bill.discountAmount > 0
                      ? AppColors.onTintGreen
                      : AppColors.onSurfaceVariant,
                ),
                if (bundle.roundingAdjustment.abs() > 0.001) ...[
                  const SizedBox(height: 4),
                  _BreakdownLine(
                    label: 'Pembulatan',
                    value: CurrencyFormatter.formatIdr(
                      bundle.roundingAdjustment,
                      showSign: true,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Total Akhir Tagihan',
                        style: AppTypography.titleSm(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      CurrencyFormatter.formatIdr(bill.totalAmount),
                      style: AppTypography.titleSm(),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Ringkasan per Orang
          Text('Ringkasan per Orang', style: AppTypography.labelMd()),
          const SizedBox(height: 10),
          ...bundle.members.map((member) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppBorders.controlRadius,
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: member.isPaid
                          ? AppColors.tintBlue
                          : AppColors.tintRed,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      member.initials,
                      style: AppTypography.labelSm(
                        color: member.isPaid
                            ? AppColors.onTintBlue
                            : AppColors.onTintRed,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 96),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                member.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.titleSm(),
                              ),
                              Text(
                                CurrencyFormatter.formatIdr(member.amountOwed),
                                style: AppTypography.bodySm(),
                              ),
                            ],
                          ),
                        ),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (!bundle.isSettled && !member.isPaid)
                              Tooltip(
                                message: 'Tagih via WhatsApp',
                                child: InkWell(
                                  onTap: () =>
                                      _sendWhatsAppReminder(bill, member),
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: Icon(
                                      Icons.chat_outlined,
                                      size: 17,
                                      color: AppColors.onTintGreen,
                                    ),
                                  ),
                                ),
                              ),
                            if (bundle.isSettled)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.tintGreen,
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                child: Text(
                                  'Lunas',
                                  style: AppTypography.labelMd(
                                    color: AppColors.onTintGreen,
                                  ),
                                ),
                              )
                            else
                              Material(
                                color: member.isPaid
                                    ? AppColors.tintGreen
                                    : AppColors.surfaceLowest,
                                borderRadius: BorderRadius.circular(9999),
                                child: InkWell(
                                  onTap: state.isSubmitting
                                      ? null
                                      : () => ref
                                            .read(
                                              splitBillsControllerProvider
                                                  .notifier,
                                            )
                                            .toggleMemberPaid(
                                              member: member,
                                              isPaid: !member.isPaid,
                                            ),
                                  borderRadius: BorderRadius.circular(9999),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(9999),
                                      border: Border.all(
                                        color: AppColors.googleGreen,
                                      ),
                                    ),
                                    child: Text(
                                      member.isPaid
                                          ? 'Lunas ✓'
                                          : 'Tandai Lunas',
                                      style: AppTypography.labelMd(
                                        color: AppColors.onTintGreen,
                                      ),
                                    ),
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
          }),

          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 14),

          // Secondary & Settlement Actions
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _showQrDialog(bill),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                icon: const Icon(Icons.qr_code_2, size: 16),
                label: const Text('Tampilkan QR'),
              ),
              OutlinedButton.icon(
                onPressed: () => _copyReceiptSummary(bundle),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                icon: const Icon(Icons.copy_all, size: 16),
                label: const Text('Salin Ringkasan'),
              ),
              OutlinedButton.icon(
                onPressed: state.isSubmitting
                    ? null
                    : () => _confirmDeleteBill(bundle),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  foregroundColor: AppColors.onTintRed,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                icon: const Icon(Icons.delete_outline, size: 16),
                label: const Text('Hapus'),
              ),
              if (!bundle.isSettled)
                FilledButton.icon(
                  onPressed: state.isSubmitting
                      ? null
                      : () => _confirmCompleteBill(bundle),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: const Text('Tutup Acara'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterPillTab extends StatelessWidget {
  const _FilterPillTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(
              color: selected ? Colors.transparent : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTypography.labelMd(
                  color: selected
                      ? AppColors.onTintBlue
                      : AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.surfaceLowest
                      : AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Text(
                  '$count',
                  style: AppTypography.labelSm(
                    color: selected
                        ? AppColors.onTintBlue
                        : AppColors.onSurfaceVariant,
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

class _BreakdownLine extends StatelessWidget {
  const _BreakdownLine({
    required this.label,
    required this.value,
    this.color = AppColors.onSurfaceVariant,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(label, style: AppTypography.bodySm(color: color)),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: AppTypography.labelMd(
            color: color == AppColors.onTintGreen
                ? AppColors.onTintGreen
                : AppColors.onSurface,
          ),
        ),
      ],
    );
  }
}

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({
    required this.message,
    required this.isError,
    required this.onClose,
  });

  final String message;
  final bool isError;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isError ? AppColors.tintRed : AppColors.tintGreen,
        borderRadius: AppBorders.controlRadius,
        border: Border.all(
          color: isError ? AppColors.googleRed : AppColors.googleGreen,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: isError ? AppColors.onTintRed : AppColors.onTintGreen,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySm(
                color: isError ? AppColors.onTintRed : AppColors.onTintGreen,
              ),
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: Icon(
              Icons.close,
              size: 16,
              color: isError ? AppColors.onTintRed : AppColors.onTintGreen,
            ),
          ),
        ],
      ),
    );
  }
}
