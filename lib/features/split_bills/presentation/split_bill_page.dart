import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_badge.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/brutalist_card.dart';
import '../../../core/widgets/mascot_widget.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../application/split_bills_providers.dart';
import '../domain/bill_calculation_service.dart';
import '../domain/split_bill.dart';
import 'split_bill_form_dialog.dart';

/// Halaman Split Bill, Kalkulasi Itemized, Piutang & WhatsApp (`04_split_bill_piutang`, `UC-21` - `UC-27`).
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
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    setState(() => _copiedBillId = bill.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Tautan disalin: $url')),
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'QR STRUK DIGITAL TAMU',
                  style: AppTypography.headlineSm(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  bill.title,
                  style: AppTypography.bodySm(color: AppColors.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLowest,
                      border: Border.all(color: AppColors.primary, width: 1),
                    ),
                    child: QrImageView(
                      data: url,
                      size: 200,
                      backgroundColor: AppColors.surfaceLowest,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: AppColors.primary,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border.all(color: AppColors.border, width: 1),
                  ),
                  child: SelectableText(
                    url,
                    style: AppTypography.labelSm(color: AppColors.onSurface),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    BrutalistButton(
                      label: 'SALIN LINK',
                      variant: BrutalistButtonVariant.secondary,
                      compact: true,
                      onPressed: () {
                        _copyGuestLink(bill);
                        Navigator.of(ctx).pop();
                      },
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    BrutalistButton(
                      label: 'TUTUP',
                      compact: true,
                      onPressed: () => Navigator.of(ctx).pop(),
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
      await Clipboard.setData(ClipboardData(text: message));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Nomor WA ${member.name} belum valid. Draf pesan tagihan disalin ke clipboard.',
          ),
        ),
      );
      return;
    }

    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      await Clipboard.setData(ClipboardData(text: message));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tidak dapat membuka WhatsApp otomatis. Tautan/pesan disalin: $uri',
          ),
        ),
      );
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
            '- ${m.name}: ${CurrencyFormatter.formatIdr(m.amountOwed)} [${m.isPaid ? 'LUNAS' : 'BELUM LUNAS'}]',
      ),
      '',
      'Struk Digital: $guestUrl',
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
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

    int? selectedCategoryId = incomeCategories
            .where((c) {
              final name = c.name.toLowerCase();
              return name.contains('split') ||
                  name.contains('patungan') ||
                  name.contains('pelunasan');
            })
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
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'TUTUP ACARA & CATAT PEMASUKAN',
                        style: AppTypography.headlineSm(),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Acara "${bundle.bill.title}" akan ditandai SELESAI dan seluruh pelunasan peserta akan dicatat ke Buku Kas (source: split_bill).',
                        style: AppTypography.bodySm(),
                      ),
                      if (bundle.unpaidMemberCount > 0) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: AppColors.warningAmberTint,
                            border: Border.all(
                              color: AppColors.warningAmber,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            'Catatan: Masih ada ${bundle.unpaidMemberCount} peserta berstatus Belum Lunas (${CurrencyFormatter.formatIdr(bundle.unpaidReceivableAmount)}). Menutup acara akan menandai seluruh tagihan selesai.',
                            style: AppTypography.bodySm(
                              color: AppColors.warningAmber,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      if (incomeCategories.isNotEmpty) ...[
                        Text(
                          'KATEGORI PEMASUKAN',
                          style: AppTypography.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        DropdownButtonFormField<int?>(
                          initialValue: selectedCategoryId,
                          isExpanded: true,
                          items: incomeCategories
                              .map(
                                (c) => DropdownMenuItem<int?>(
                                  value: c.id,
                                  child: Text(c.name),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: (val) =>
                              setDialogState(() => selectedCategoryId = val),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (accounts.isNotEmpty) ...[
                        Text(
                          'AKUN KAS PENERIMA DANA',
                          style: AppTypography.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        DropdownButtonFormField<int?>(
                          initialValue: selectedAccountId,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Tanpa Akun Kas Spesifik'),
                            ),
                            ...accounts.map(
                              (a) => DropdownMenuItem<int?>(
                                value: a.id,
                                child: Text(a.name),
                              ),
                            ),
                          ],
                          onChanged: (val) =>
                              setDialogState(() => selectedAccountId = val),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          BrutalistButton(
                            label: 'BATAL',
                            variant: BrutalistButtonVariant.secondary,
                            compact: true,
                            onPressed: () => Navigator.of(ctx).pop(false),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          BrutalistButton(
                            label: 'TUTUP ACARA',
                            compact: true,
                            onPressed: () => Navigator.of(ctx).pop(true),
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
      await ref.read(splitBillsControllerProvider.notifier).completeSplitBill(
            splitBillId: bundle.bill.id,
            categoryId: selectedCategoryId,
            accountId: selectedAccountId,
          );
    }
  }

  Future<void> _confirmDeleteBill(SplitBillBundle bundle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'HAPUS SPLIT BILL?',
                  style: AppTypography.headlineSm(),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Acara "${bundle.bill.title}" beserta rincian peserta dan item akan dihapus permanen.',
                  style: AppTypography.bodySm(),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    BrutalistButton(
                      label: 'BATAL',
                      variant: BrutalistButtonVariant.secondary,
                      compact: true,
                      onPressed: () => Navigator.of(ctx).pop(false),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    BrutalistButton(
                      label: 'HAPUS',
                      variant: BrutalistButtonVariant.danger,
                      compact: true,
                      onPressed: () => Navigator.of(ctx).pop(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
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
    final userName =
        ref.watch(authControllerProvider).user?.name ?? 'Pembayar Utama';
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final selectedBundle = state.selectedBundle;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.errorMessage != null)
            _FeedbackBanner(
              message: state.errorMessage!,
              color: AppColors.dangerRed,
              bgColor: AppColors.dangerRedTint,
              onClose: () =>
                  ref.read(splitBillsControllerProvider.notifier).clearFeedback(),
            ),
          if (state.infoMessage != null)
            _FeedbackBanner(
              message: state.infoMessage!,
              color: AppColors.safeGreen,
              bgColor: AppColors.safeGreenTint,
              onClose: () =>
                  ref.read(splitBillsControllerProvider.notifier).clearFeedback(),
            ),
          _buildTopMetricsStrip(state, width),
          if (state.isLoading && state.bills.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (isDesktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 356,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(
                        right: BorderSide(color: AppColors.border, width: 1),
                      ),
                    ),
                    child: _buildMasterPane(state, isDesktop: true),
                  ),
                ),
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceLowest,
                      border: Border(
                        left: BorderSide(color: AppColors.border, width: 1),
                      ),
                    ),
                    child: selectedBundle == null
                        ? _buildEmptyDetailState()
                        : _buildDetailPane(
                            bundle: selectedBundle,
                            state: state,
                            ownerName: userName,
                          ),
                  ),
                ),
              ],
            )
          else if (_mobileShowDetail && selectedBundle != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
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
                      BrutalistButton(
                        label: '← KEMBALI KE DAFTAR',
                        variant: BrutalistButtonVariant.secondary,
                        compact: true,
                        onPressed: () =>
                            setState(() => _mobileShowDetail = false),
                      ),
                    ],
                  ),
                ),
                _buildDetailPane(
                  bundle: selectedBundle,
                  state: state,
                  ownerName: userName,
                ),
              ],
            )
          else
            _buildMasterPane(state, isDesktop: false),
        ],
      ),
    );
  }

  Widget _buildTopMetricsStrip(SplitBillsState state, double width) {
    final isWide = width >= 860;
    final metric1 = Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(
          right: isWide
              ? const BorderSide(color: AppColors.border, width: 1)
              : BorderSide.none,
          bottom: isWide
              ? BorderSide.none
              : const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'TOTAL PIUTANG BELUM LUNAS',
                style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
              ),
              BrutalistBadge(
                label: '${state.unpaidDebtorsCount} DEBTORS',
                tone: state.unpaidDebtorsCount > 0
                    ? BrutalistBadgeTone.danger
                    : BrutalistBadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            CurrencyFormatter.formatIdr(state.totalUnpaidReceivable),
            style: isWide
                ? AppTypography.displayLg(color: AppColors.primary)
                : AppTypography.displayLgMobile(color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tertunda dari ${state.unpaidBillsCount} tagihan split bill aktif',
            style: AppTypography.bodySm(),
          ),
        ],
      ),
    );

    final metric2 = Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(
          right: isWide
              ? const BorderSide(color: AppColors.border, width: 1)
              : BorderSide.none,
          bottom: isWide
              ? BorderSide.none
              : const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOTAL SUDAH DILUNASI',
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    BrutalistBadge(
                      label: '${state.settledMembersCount} TERSELESAIKAN',
                      tone: BrutalistBadgeTone.safe,
                      compact: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const MascotWidget(
                mascot: InisiatorMascot.pegangKoin,
                width: 48,
                height: 36,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            CurrencyFormatter.formatIdr(state.totalCollected),
            style: isWide
                ? AppTypography.displayLg(color: AppColors.safeGreen)
                : AppTypography.displayLgMobile(color: AppColors.safeGreen),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tercatat dari pelunasan peserta & buku kas',
            style: AppTypography.bodySm(),
          ),
        ],
      ),
    );

    final metric3 = Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      color: AppColors.surfaceLowest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'SPLIT BILL AKTIF',
                style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
              ),
              const BrutalistBadge(
                label: 'MODUL // SPL',
                tone: BrutalistBadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${state.activeBillsCount} Acara',
            style: isWide
                ? AppTypography.displayLg(color: AppColors.primary)
                : AppTypography.displayLgMobile(color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${state.bills.length} total acara tercatat • ${state.settledBillsCount} selesai',
            style: AppTypography.bodySm(),
          ),
        ],
      ),
    );

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: metric1),
                Expanded(child: metric2),
                Expanded(child: metric3),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [metric1, metric2, metric3],
            ),
    );
  }

  Widget _buildMasterPane(SplitBillsState state, {required bool isDesktop}) {
    final visible = state.filteredBills;
    final activeId = state.selectedBundle?.bill.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: const BoxDecoration(
            color: AppColors.surfaceLowest,
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrutalistButton(
                label: '+ Buat Split Bill Baru',
                icon: Icons.add,
                expand: true,
                onPressed: () async {
                  final created = await showSplitBillFormDialog(context, ref);
                  if (created && !isDesktop && mounted) {
                    setState(() => _mobileShowDetail = true);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: Row(
                  children: SplitBillsFilter.values.map((f) {
                    final active = state.filter == f;
                    final count = switch (f) {
                      SplitBillsFilter.all => state.bills.length,
                      SplitBillsFilter.unpaid => state.unpaidBillsCount,
                      SplitBillsFilter.settled => state.settledBillsCount,
                    };
                    final label = f == SplitBillsFilter.all
                        ? f.label
                        : '${f.label} ($count)';
                    return Expanded(
                      child: InkWell(
                        onTap: () => ref
                            .read(splitBillsControllerProvider.notifier)
                            .setFilter(f),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.surfaceLowest
                                : Colors.transparent,
                            border: active
                                ? Border.all(color: AppColors.border, width: 1)
                                : null,
                          ),
                          child: Text(
                            label.toUpperCase(),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSm(
                              color: active
                                  ? AppColors.primary
                                  : AppColors.onSurfaceVariant,
                            ).copyWith(
                              fontWeight:
                                  active ? FontWeight.w700 : FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(growable: false),
                ),
              ),
            ],
          ),
        ),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: BrutalistCard(
              backgroundColor: AppColors.surfaceLowest,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  const MascotWidget(
                    mascot: InisiatorMascot.tidur,
                    width: 84,
                    height: 48,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Belum Ada Tagihan Split Bill',
                    style: AppTypography.headlineSm(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Catat tagihan makan atau acara kampus bayar sendiri-sendiri, hitung pesanan per orang + pajak/diskon secara presisi, dan kirim tagihan WhatsApp.',
                    style: AppTypography.bodySm(),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          ...visible.map((bundle) {
            final bill = bundle.bill;
            final isSelected = bill.id == activeId;
            return InkWell(
              onTap: () {
                ref
                    .read(splitBillsControllerProvider.notifier)
                    .selectBill(bill.id);
                if (!isDesktop) {
                  setState(() => _mobileShowDetail = true);
                }
              },
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.surfaceLowest
                      : AppColors.surface,
                  border: Border(
                    left: BorderSide(
                      color: isSelected
                          ? AppColors.primary
                          : Colors.transparent,
                      width: 3,
                    ),
                    bottom: const BorderSide(
                      color: AppColors.border,
                      width: 1,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            bill.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.headlineSm(),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        BrutalistBadge(
                          label:
                              '${bundle.paidMemberCount}/${bundle.members.length} LUNAS',
                          tone: bundle.isSettled || bundle.isAllPaid
                              ? BrutalistBadgeTone.safe
                              : (isSelected
                                  ? BrutalistBadgeTone.solid
                                  : BrutalistBadgeTone.neutral),
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      bill.createdAt != null
                          ? DateFormatter.formatDateTimeWib(bill.createdAt!)
                          : bill.shortLedgerCode,
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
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
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'TOTAL TRANSAKSI',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelSm(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.formatIdr(bill.totalAmount),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelLg(),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  bundle.isSettled
                                      ? 'STATUS LEDGER'
                                      : 'PIUTANG TERTAGIH',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelSm(
                                    color: bundle.isSettled
                                        ? AppColors.safeGreen
                                        : AppColors.dangerRed,
                                  ),
                                ),
                                Text(
                                  bundle.isSettled
                                      ? 'LUNAS TOTAL'
                                      : CurrencyFormatter.formatIdr(
                                          bundle.unpaidReceivableAmount,
                                        ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelLg(
                                    color: bundle.isSettled
                                        ? AppColors.safeGreen
                                        : AppColors.dangerRed,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: const BoxDecoration(
            color: AppColors.surfaceLowest,
            border: Border(top: BorderSide(color: AppColors.border, width: 1)),
          ),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                'KODE BUKU: SPLIT-2026',
                style: AppTypography.labelSm(color: AppColors.inkMuted),
              ),
              Text(
                'REC: 100% ITEMIZED',
                style: AppTypography.labelSm(color: AppColors.inkMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyDetailState() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: BrutalistCard(
        backgroundColor: AppColors.surface,
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const MascotWidget(
              mascot: InisiatorMascot.pegangKoin,
              width: 96,
              height: 72,
            ),
            const SizedBox(height: AppSpacing.md),
            const BrutalistBadge(
              label: 'SPLIT BILL & PIUTANG // UC-21 - UC-27',
              tone: BrutalistBadgeTone.neutral,
              compact: true,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Pilih atau Buat Split Bill',
              style: AppTypography.headlineMd(),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Pilih salah satu tagihan di sebelah kiri atau buat baru untuk menetapkan pesanan masing-masing, pajak/diskon proporsional, dan menagih peserta via WhatsApp.',
              style: AppTypography.bodySm(),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            BrutalistButton(
              label: '+ Buat Split Bill Baru',
              compact: true,
              onPressed: () => showSplitBillFormDialog(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailPane({
    required SplitBillBundle bundle,
    required SplitBillsState state,
    required String ownerName,
  }) {
    final bill = bundle.bill;
    final guestUrl = AppConfig.guestBillUrl(bill.guestToken);
    final isCopied = _copiedBillId == bill.id;
    final membersById = <int, SplitBillMember>{
      for (final m in bundle.members) m.id: m,
    };
    final recoveredPct = (bundle.recoveryRatio * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Section A: Detail Header & Total Summary
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: const BoxDecoration(
            color: AppColors.surfaceLowest,
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 1),
            ),
          ),
          child: Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'LEDGER ID ${bill.shortLedgerCode}',
                          style: AppTypography.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        BrutalistBadge(
                          label: bundle.isSettled
                              ? 'SELESAI & TERCATAT'
                              : '${bundle.unpaidMemberCount} BELUM LUNAS',
                          tone: bundle.isSettled
                              ? BrutalistBadgeTone.safe
                              : BrutalistBadgeTone.danger,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(bill.title, style: AppTypography.headlineLg()),
                    const SizedBox(height: 2),
                    Text(
                      'Pembayar: $ownerName${bill.paymentInfo != null && bill.paymentInfo!.trim().isNotEmpty ? ' • ${bill.paymentInfo!.trim()}' : ''}',
                      style: AppTypography.bodySm(),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'TOTAL STRUK FISIK',
                    style: AppTypography.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    CurrencyFormatter.formatIdr(bill.totalAmount),
                    style: AppTypography.displayLg(),
                  ),
                  Text(
                    '${bundle.paidMemberCount} Lunas (${CurrencyFormatter.formatIdr(bundle.paidCollectedAmount)})',
                    style: AppTypography.labelSm(color: AppColors.safeGreen),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Section B: Guest Webview Link Box
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 1),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.lock_open_outlined,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              'TAUTAN STRUK DIGITAL TAMU (TANPA LOGIN)',
                              style: AppTypography.labelSm(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Bagikan tautan ini ke grup chat. Peserta dapat melihat rincian item dan instruksi transfer tanpa akun.',
                        style: AppTypography.bodySm(),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainer,
                          border: Border.all(color: AppColors.border, width: 1),
                        ),
                        child: SelectableText(
                          guestUrl,
                          style: AppTypography.labelSm(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    BrutalistButton(
                      label: isCopied ? 'Tersalin!' : 'Salin Tautan',
                      icon: Icons.copy,
                      variant: BrutalistButtonVariant.secondary,
                      compact: true,
                      onPressed: () => _copyGuestLink(bill),
                    ),
                    BrutalistButton(
                      label: 'Tampilkan QR',
                      icon: Icons.qr_code_2,
                      compact: true,
                      onPressed: () => _showQrDialog(bill),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // Section C: Member Collection Table (DAFTAR PENAGIHAN PESERTA)
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: const BoxDecoration(
            color: AppColors.surfaceLowest,
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          'DAFTAR PENAGIHAN PESERTA (${bundle.members.length} ORANG)',
                          style: AppTypography.headlineSm(),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'STATUS: $recoveredPct% RECOVERED',
                    style: AppTypography.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: bundle.members.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final member = entry.value;
                    final memberAssigns =
                        bundle.assignmentsForMember(member.id);
                    final assignedItemNames = memberAssigns
                        .map((a) => bundle.items
                            .where((i) => i.id == a.splitBillItemId)
                            .firstOrNull
                            ?.name)
                        .whereType<String>()
                        .toList(growable: false);
                    final allocSummary = assignedItemNames.isEmpty
                        ? 'Tidak ada pesanan item'
                        : '${assignedItemNames.join(', ')} • Prop. Pajak/Diskon';
                    final displayPhone =
                        WhatsAppBillingHelper.formatDisplayPhone(
                      member.phoneNumber,
                    );

                    return Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: member.isPaid
                            ? const Color(0xFFEEF7EE)
                            : AppColors.surfaceLowest,
                        border: Border(
                          left: BorderSide(
                            color: member.isPaid
                                ? AppColors.safeGreen
                                : AppColors.dangerRed,
                            width: 3,
                          ),
                          bottom: idx < bundle.members.length - 1
                              ? const BorderSide(
                                  color: AppColors.border,
                                  width: 1,
                                )
                              : BorderSide.none,
                        ),
                      ),
                      child: Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.sm,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  color: member.isPaid
                                      ? AppColors.safeGreen
                                      : AppColors.primary,
                                  child: Text(
                                    member.initials,
                                    style: AppTypography.labelSm(
                                      color: AppColors.onPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        member.name,
                                        style: AppTypography.labelLg(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (displayPhone.isNotEmpty)
                                        Text(
                                          displayPhone,
                                          style: AppTypography.bodySm(),
                                        ),
                                      Text(
                                        allocSummary,
                                        style: AppTypography.labelSm(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    CurrencyFormatter.formatIdr(
                                      member.amountOwed,
                                    ),
                                    style: AppTypography.labelLg(
                                      color: member.isPaid
                                          ? AppColors.safeGreen
                                          : AppColors.primary,
                                    ),
                                  ),
                                  Text(
                                    member.isPaid ? 'LUNAS' : 'BELUM LUNAS',
                                    style: AppTypography.labelSm(
                                      color: member.isPaid
                                          ? AppColors.safeGreen
                                          : AppColors.dangerRed,
                                    ),
                                  ),
                                ],
                              ),
                              if (!bundle.isSettled) ...[
                                BrutalistButton(
                                  label: member.isPaid ? 'Batal' : 'Lunas',
                                  icon: member.isPaid
                                      ? Icons.undo
                                      : Icons.check,
                                  variant: BrutalistButtonVariant.secondary,
                                  compact: true,
                                  onPressed: state.isSubmitting
                                      ? null
                                      : () => ref
                                          .read(splitBillsControllerProvider
                                              .notifier)
                                          .toggleMemberPaid(
                                            member: member,
                                            isPaid: !member.isPaid,
                                          ),
                                ),
                                if (!member.isPaid)
                                  BrutalistButton(
                                    label: 'Tagih WA',
                                    icon: Icons.send,
                                    compact: true,
                                    onPressed: () => _sendWhatsAppReminder(
                                      bill,
                                      member,
                                    ),
                                  ),
                              ],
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
        ),

        // Section D: Itemized Receipt Breakdown
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(
              bottom: BorderSide(color: AppColors.border, width: 1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FORMULA: 01 ITEM -> 02 PEMESAN -> 03 PROP. TAX',
                          style: AppTypography.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'RINCIAN PESANAN PER ORANG',
                          style: AppTypography.headlineSm(),
                        ),
                      ],
                    ),
                  ),
                  const MascotWidget(
                    mascot: InisiatorMascot.peeking,
                    width: 56,
                    height: 36,
                  ),
                ],
              ),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...bundle.items.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final item = entry.value;
                      final assigns = bundle.assignmentsForItem(item.id);
                      final assigneeLabel = assigns.isEmpty
                          ? 'Belum dialokasikan'
                          : assigns.length == 1
                              ? (membersById[assigns.first.splitBillMemberId]
                                      ?.name ??
                                  'Peserta')
                              : assigns
                                  .map((a) {
                                    final name = membersById[
                                                a.splitBillMemberId]
                                            ?.name ??
                                        'Peserta';
                                    return '$name (${(a.splitRatio * 100).round()}%)';
                                  })
                                  .join(', ');

                      return Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: AppColors.border,
                              width: 1,
                            ),
                          ),
                        ),
                        child: Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.xs,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    (idx + 1).toString().padLeft(2, '0'),
                                    style: AppTypography.labelSm(
                                      color: AppColors.inkMuted,
                                    ),
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: AppTypography.labelLg(),
                                    ),
                                    Text(
                                      '${item.quantity}x ${CurrencyFormatter.formatIdr(item.price)}',
                                      style: AppTypography.bodySm(),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Wrap(
                              spacing: AppSpacing.sm,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                BrutalistBadge(
                                  label: assigneeLabel,
                                  tone: assigns.length > 1
                                      ? BrutalistBadgeTone.solid
                                      : BrutalistBadgeTone.neutral,
                                  compact: true,
                                ),
                                Text(
                                  CurrencyFormatter.formatIdr(item.lineTotal),
                                  style: AppTypography.labelLg(),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      color: AppColors.surface,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ReceiptSummaryLine(
                            label: 'SUBTOTAL ITEM TERKONSUMSI',
                            value: CurrencyFormatter.formatIdr(
                              bundle.itemsSubtotal,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _ReceiptSummaryLine(
                            label: 'Pajak & Biaya Layanan (Proporsional)',
                            value: CurrencyFormatter.formatIdr(
                              bill.taxAmount,
                              showSign: bill.taxAmount > 0,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _ReceiptSummaryLine(
                            label: 'Diskon / Promo',
                            value: bill.discountAmount > 0
                                ? '-${CurrencyFormatter.formatIdr(bill.discountAmount)}'
                                : 'Rp 0',
                            valueColor: bill.discountAmount > 0
                                ? AppColors.safeGreen
                                : AppColors.primary,
                          ),
                          if (bundle.roundingAdjustment.abs() > 0.001) ...[
                            const SizedBox(height: 6),
                            _ReceiptSummaryLine(
                              label: 'Pembulatan Rekonsiliasi',
                              value: CurrencyFormatter.formatIdr(
                                bundle.roundingAdjustment,
                                showSign: true,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.only(top: AppSpacing.sm),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: AppColors.primary,
                                  width: 2,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'TOTAL REKONSILIASI AKHIR',
                                    style: AppTypography.labelLg(),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  CurrencyFormatter.formatIdr(bill.totalAmount),
                                  style: AppTypography.headlineSm(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Section E: Audit & Settlement Actions Bar
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          color: AppColors.surfaceLowest,
          child: Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                bill.settledAt != null
                    ? 'Ditutup: ${DateFormatter.formatDateTimeWib(bill.settledAt!)}'
                    : (bill.createdAt != null
                        ? 'Dibuat: ${DateFormatter.formatDateTimeWib(bill.createdAt!)} oleh $ownerName'
                        : 'Dibuat oleh $ownerName'),
                style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  BrutalistButton(
                    label: 'Salin Ringkasan',
                    icon: Icons.copy_all,
                    variant: BrutalistButtonVariant.secondary,
                    compact: true,
                    onPressed: () => _copyReceiptSummary(bundle),
                  ),
                  BrutalistButton(
                    label: 'Hapus',
                    icon: Icons.delete_outline,
                    variant: BrutalistButtonVariant.secondary,
                    compact: true,
                    onPressed: state.isSubmitting
                        ? null
                        : () => _confirmDeleteBill(bundle),
                  ),
                  if (!bundle.isSettled)
                    BrutalistButton(
                      label: 'Tutup Acara',
                      icon: Icons.archive_outlined,
                      variant: BrutalistButtonVariant.danger,
                      compact: true,
                      isLoading: state.isSubmitting,
                      onPressed: () => _confirmCompleteBill(bundle),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReceiptSummaryLine extends StatelessWidget {
  const _ReceiptSummaryLine({
    required this.label,
    required this.value,
    this.valueColor = AppColors.primary,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
          ),
        ),
        Text(value, style: AppTypography.labelLg(color: valueColor)),
      ],
    );
  }
}

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({
    required this.message,
    required this.color,
    required this.bgColor,
    required this.onClose,
  });

  final String message;
  final Color color;
  final Color bgColor;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(bottom: BorderSide(color: color, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(message, style: AppTypography.bodySm(color: color)),
          ),
          IconButton(
            onPressed: onClose,
            icon: Icon(Icons.close, size: 16, color: color),
          ),
        ],
      ),
    );
  }
}
