import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../application/guest_bill_providers.dart';
import '../domain/guest_bill.dart';

/// Halaman publik read-only Struk Digital Tamu (`/guest/bill/:token`)
/// bergaya Minimalis Modern DOMAS dan responsif tanpa overflow di mobile.
class GuestBillPage extends ConsumerStatefulWidget {
  const GuestBillPage({
    super.key,
    required this.guestToken,
  });

  final String guestToken;

  @override
  ConsumerState<GuestBillPage> createState() => _GuestBillPageState();
}

class _GuestBillPageState extends ConsumerState<GuestBillPage> {
  String? _selectedMemberName;
  bool _copiedPayment = false;

  Future<void> _copyPaymentTarget(GuestSplitBill bill) async {
    final target = bill.copyablePaymentTarget ?? bill.displayPaymentInstruction;
    try {
      await Clipboard.setData(ClipboardData(text: target));
    } catch (_) {}
    if (!mounted) return;
    setState(() => _copiedPayment = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Berhasil disalin: $target')),
    );
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copiedPayment = false);
      }
    });
  }

  Future<void> _sendProofViaWhatsApp(
    GuestSplitBill bill,
    GuestBillMember? selectedMember,
  ) async {
    final amount = selectedMember?.amountOwed ?? bill.totalAmount;
    final senderLabel =
        selectedMember != null ? ' (${selectedMember.name})' : '';
    final organizer = bill.organizerName?.trim();
    final greeting = (organizer != null && organizer.isNotEmpty)
        ? 'Halo $organizer,'
        : 'Halo,';

    final message = '$greeting saya$senderLabel sudah transfer '
        '${CurrencyFormatter.formatIdr(amount)} untuk "${bill.title}" '
        '(${bill.shortRef}). Berikut bukti transfernya.';

    final uri = Uri.https('wa.me', '/', <String, String>{'text': message});
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      try {
        await Clipboard.setData(ClipboardData(text: message));
      } catch (_) {}
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tidak dapat membuka WhatsApp otomatis. Pesan konfirmasi disalin.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final billAsync = ref.watch(guestBillProvider(widget.guestToken));
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = width < 440;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isCompact ? 16 : 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                padding: EdgeInsets.all(isCompact ? 18 : 24),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.cardRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: billAsync.when(
                  loading: _buildLoadingState,
                  error: (error, _) => _buildErrorState(error),
                  data: (bill) {
                    if (bill == null) {
                      return _buildNotFoundState();
                    }
                    return _buildReceiptBody(bill, isCompact: isCompact);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(height: 16),
          Text(
            'Memuat Struk Digital...',
            style: AppTypography.titleMd(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Memverifikasi tautan struk publik DOMAS secara aman.',
            style: AppTypography.bodySm(),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildNotFoundState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.tintRed,
              borderRadius: AppBorders.cardRadius,
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              size: 26,
              color: AppColors.onTintRed,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.tintRed,
              borderRadius: BorderRadius.circular(9999),
            ),
            child: Text(
              'Struk Tidak Ditemukan',
              style: AppTypography.labelSm(color: AppColors.onTintRed),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Tautan Struk Tidak Valid atau Sudah Dihapus',
            style: AppTypography.headlineSm(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Pastikan tautan Guest Link yang Anda buka benar, atau minta penyelenggara mengirimkan ulang tautan terbaru.',
            style: AppTypography.bodySm(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () =>
                ref.invalidate(guestBillProvider(widget.guestToken)),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Muat Ulang'),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(Object error) {
    final failure = FailureMapper.fromException(error);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.tintRed,
              borderRadius: AppBorders.cardRadius,
            ),
            child: const Icon(
              Icons.error_outline,
              size: 26,
              color: AppColors.onTintRed,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Gagal Memuat Struk',
            style: AppTypography.headlineSm(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            failure.message,
            style: AppTypography.bodySm(color: AppColors.onTintRed),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () =>
                ref.invalidate(guestBillProvider(widget.guestToken)),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptBody(GuestSplitBill bill, {required bool isCompact}) {
    final GuestBillMember? selectedMember;
    if (_selectedMemberName != null) {
      selectedMember = bill.members
          .where((m) => m.name == _selectedMemberName)
          .firstOrNull;
    } else {
      selectedMember = bill.members.where((m) => !m.isPaid).firstOrNull ??
          bill.members.firstOrNull;
    }

    final isHighlightPaid =
        selectedMember != null ? selectedMember.isPaid : bill.isAllPaid;
    final highlightAmount = selectedMember?.amountOwed ?? bill.totalAmount;
    final highlightTitle = selectedMember != null
        ? 'Total Tagihan (${selectedMember.name})'
        : 'Total Tagihan Struk';
    final copyTarget = bill.copyablePaymentTarget;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header: DOMAS Brand + Ref + Status Pill (never overflows on 375px)
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: AppBorders.controlRadius,
              ),
              child: const Icon(
                Icons.account_balance_wallet,
                color: AppColors.onPrimary,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DOMAS · Struk Digital',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleSm(),
                  ),
                  Text(
                    'Ref: ${bill.shortRef}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.monoMd().copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color:
                    bill.isAllPaid ? AppColors.tintGreen : AppColors.tintYellow,
                borderRadius: BorderRadius.circular(9999),
              ),
              child: Text(
                bill.isAllPaid ? 'Lunas' : 'Belum Lunas',
                style: AppTypography.labelMd(
                  color: bill.isAllPaid
                      ? AppColors.onTintGreen
                      : AppColors.onTintYellow,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(height: 1, color: AppColors.border),
        const SizedBox(height: 16),

        // Title & Metadata
        Text(bill.title, style: AppTypography.headlineMd()),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          children: [
            if (bill.createdAt != null)
              Text(
                DateFormatter.formatDateTimeWib(bill.createdAt!),
                style: AppTypography.bodySm(),
              ),
            if (bill.organizerName != null &&
                bill.organizerName!.trim().isNotEmpty) ...[
              if (bill.createdAt != null)
                Text('·', style: AppTypography.bodySm()),
              Text(
                'Penyelenggara: ${bill.organizerName!.trim()}',
                style: AppTypography.bodySm(color: AppColors.primary),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),

        // Member Selector Chips
        if (bill.members.length > 1) ...[
          Text('Pilih namamu untuk cek porsi', style: AppTypography.labelMd()),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: bill.members.map((m) {
              final isSelected = selectedMember?.name == m.name;
              return Material(
                color: isSelected
                    ? AppColors.tintBlue
                    : AppColors.surfaceLowest,
                borderRadius: BorderRadius.circular(9999),
                child: InkWell(
                  onTap: () => setState(() => _selectedMemberName = m.name),
                  borderRadius: BorderRadius.circular(9999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9999),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.googleBlue
                            : AppColors.border,
                      ),
                    ),
                    child: Text(
                      m.name,
                      style: AppTypography.labelMd(
                        color: isSelected
                            ? AppColors.onTintBlue
                            : AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 14),
        ],

        // Highlight Amount Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isHighlightPaid ? AppColors.tintGreen : AppColors.tintBlue,
            borderRadius: AppBorders.cardRadius,
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                highlightTitle,
                style: AppTypography.labelMd(
                  color: isHighlightPaid
                      ? AppColors.onTintGreen
                      : AppColors.onTintBlue,
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  CurrencyFormatter.formatIdr(highlightAmount),
                  style: isCompact
                      ? AppTypography.displayLgMobile()
                      : AppTypography.displayLg(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    isHighlightPaid
                        ? Icons.check_circle_outline
                        : Icons.schedule,
                    size: 16,
                    color: isHighlightPaid
                        ? AppColors.onTintGreen
                        : AppColors.onTintBlue,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isHighlightPaid
                          ? 'Pembayaran telah dikonfirmasi lunas'
                          : 'Menunggu konfirmasi pembayaran',
                      style: AppTypography.bodySm(
                        color: isHighlightPaid
                            ? AppColors.onTintGreen
                            : AppColors.onTintBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Rincian Item
        Text('Rincian Item', style: AppTypography.titleSm()),
        const SizedBox(height: 8),
        if (bill.items.isEmpty)
          Text('Tidak ada rincian item terpisah.', style: AppTypography.bodySm())
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppBorders.controlRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: bill.items.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    border: idx < bill.items.length - 1
                        ? const Border(
                            bottom: BorderSide(color: AppColors.border),
                          )
                        : null,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          '${item.quantity}x ${item.name}',
                          style: AppTypography.bodyMd(),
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
              }).toList(growable: false),
            ),
          ),
        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            borderRadius: AppBorders.controlRadius,
          ),
          child: Column(
            children: [
              _ReceiptLine(
                label: 'Subtotal Item',
                value: CurrencyFormatter.formatIdr(bill.itemsSubtotal),
              ),
              const SizedBox(height: 4),
              _ReceiptLine(
                label: 'Pajak & Service',
                value: CurrencyFormatter.formatIdr(
                  bill.taxAmount,
                  showSign: bill.taxAmount > 0,
                ),
              ),
              const SizedBox(height: 4),
              _ReceiptLine(
                label: 'Diskon / Promo',
                value: bill.discountAmount > 0
                    ? '-${CurrencyFormatter.formatIdr(bill.discountAmount)}'
                    : 'Rp 0',
                valueColor: bill.discountAmount > 0
                    ? AppColors.onTintGreen
                    : AppColors.onSurfaceVariant,
              ),
              if (bill.roundingAdjustment.abs() > 0.001) ...[
                const SizedBox(height: 4),
                _ReceiptLine(
                  label: 'Pembulatan Kasir',
                  value: CurrencyFormatter.formatIdr(
                    bill.roundingAdjustment,
                    showSign: true,
                  ),
                ),
              ],
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Divider(height: 1, color: AppColors.border),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text('Total Akhir', style: AppTypography.titleSm()),
                  ),
                  Text(
                    CurrencyFormatter.formatIdr(bill.totalAmount),
                    style: AppTypography.titleMd(),
                  ),
                ],
              ),
            ],
          ),
        ),

        if (bill.members.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Status Peserta (${bill.members.length})',
            style: AppTypography.titleSm(),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppBorders.controlRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: bill.members.asMap().entries.map((entry) {
                final idx = entry.key;
                final m = entry.value;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    border: idx < bill.members.length - 1
                        ? const Border(
                            bottom: BorderSide(color: AppColors.border),
                          )
                        : null,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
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
                      const SizedBox(width: 10),
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              m.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodyMd(),
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  CurrencyFormatter.formatIdr(m.amountOwed),
                                  style: AppTypography.titleSm(),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: m.isPaid
                                        ? AppColors.tintGreen
                                        : AppColors.tintRed,
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                  child: Text(
                                    m.isPaid ? 'Lunas' : 'Belum',
                                    style: AppTypography.labelSm(
                                      color: m.isPaid
                                          ? AppColors.onTintGreen
                                          : AppColors.onTintRed,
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
              }).toList(growable: false),
            ),
          ),
        ],

        const SizedBox(height: 20),

        // Payment Instruction Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppBorders.cardRadius,
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.account_balance_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Instruksi Pembayaran Transfer / QRIS',
                      style: AppTypography.labelMd(color: AppColors.primary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.controlRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Rekening Tujuan', style: AppTypography.labelSm()),
                    const SizedBox(height: 4),
                    SelectableText(
                      bill.displayPaymentInstruction,
                      style: AppTypography.titleSm(color: AppColors.primary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _copyPaymentTarget(bill),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _copiedPayment ? Icons.check : Icons.content_copy,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _copiedPayment
                            ? 'Berhasil Disalin${copyTarget != null ? ' ($copyTarget)' : ''}'
                            : 'Salin Nomor Rekening',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => _sendProofViaWhatsApp(bill, selectedMember),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.tintGreen,
                  foregroundColor: AppColors.onTintGreen,
                  side: const BorderSide(color: AppColors.googleGreen),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.chat_outlined, size: 18),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Kirim Bukti Transfer via WhatsApp',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Footer
        const Divider(height: 1, color: AppColors.border),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.verified_outlined,
              size: 15,
              color: AppColors.onTintGreen,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Struk Digital DOMAS · Tanpa Perlu Login',
                textAlign: TextAlign.center,
                style: AppTypography.bodySm(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ReceiptLine extends StatelessWidget {
  const _ReceiptLine({
    required this.label,
    required this.value,
    this.valueColor = AppColors.onSurface,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: AppTypography.bodySm())),
        const SizedBox(width: 8),
        Text(value, style: AppTypography.labelMd(color: valueColor)),
      ],
    );
  }
}
