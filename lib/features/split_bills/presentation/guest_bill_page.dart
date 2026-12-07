import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_badge.dart';
import '../../../core/widgets/brutalist_button.dart';
import '../../../core/widgets/mascot_widget.dart';
import '../application/guest_bill_providers.dart';
import '../domain/guest_bill.dart';

/// Halaman publik read-only Struk Digital Tamu (`/guest/bill/:token`, `06_guest_webview`, `UC-23`).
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
    await Clipboard.setData(ClipboardData(text: target));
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
    final senderLabel = selectedMember != null
        ? ' (${selectedMember.name})'
        : '';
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
      await Clipboard.setData(ClipboardData(text: message));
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

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 512),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: billAsync.when(
                  loading: _buildLoadingState,
                  error: (error, _) => _buildErrorState(error),
                  data: (bill) {
                    if (bill == null) {
                      return _buildNotFoundState();
                    }
                    return _buildReceiptBody(bill);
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
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border.all(color: AppColors.primary, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'MEMUAT STRUK DIGITAL...',
            style: AppTypography.labelLg(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Memverifikasi token struk publik INISIATOR secara aman.',
            style: AppTypography.bodySm(),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildNotFoundState() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border.all(color: AppColors.primary, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MascotWidget(
            mascot: InisiatorMascot.tidur,
            width: 88,
            height: 52,
          ),
          const SizedBox(height: AppSpacing.md),
          const BrutalistBadge(
            label: 'STRUK TIDAK DITEMUKAN',
            tone: BrutalistBadgeTone.danger,
            compact: true,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Tautan Struk Tidak Valid atau Sudah Dihapus',
            style: AppTypography.headlineSm(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Pastikan tautan Guest Link yang Anda buka benar, atau minta penyelenggara mengirimkan ulang tautan terbaru.',
            style: AppTypography.bodySm(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          BrutalistButton(
            label: 'MUAT ULANG',
            icon: Icons.refresh,
            variant: BrutalistButtonVariant.secondary,
            compact: true,
            onPressed: () =>
                ref.invalidate(guestBillProvider(widget.guestToken)),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(Object error) {
    final failure = FailureMapper.fromException(error);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border.all(color: AppColors.dangerRed, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MascotWidget(
            mascot: InisiatorMascot.tidur,
            width: 88,
            height: 52,
          ),
          const SizedBox(height: AppSpacing.md),
          const BrutalistBadge(
            label: 'GAGAL MEMUAT STRUK',
            tone: BrutalistBadgeTone.danger,
            compact: true,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            failure.message,
            style: AppTypography.bodySm(color: AppColors.dangerRed),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          BrutalistButton(
            label: 'COBA LAGI',
            icon: Icons.refresh,
            compact: true,
            onPressed: () =>
                ref.invalidate(guestBillProvider(widget.guestToken)),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptBody(GuestSplitBill bill) {
    final GuestBillMember? selectedMember;
    if (_selectedMemberName != null) {
      selectedMember = bill.members
          .where((m) => m.name == _selectedMemberName)
          .firstOrNull;
    } else {
      selectedMember = bill.members
              .where((m) => !m.isPaid)
              .firstOrNull ??
          bill.members.firstOrNull;
    }

    final isHighlightPaid =
        selectedMember != null ? selectedMember.isPaid : bill.isAllPaid;
    final highlightAmount = selectedMember?.amountOwed ?? bill.totalAmount;
    final highlightTitle = selectedMember != null
        ? 'TOTAL TAGIHAN (${selectedMember.name.toUpperCase()})'
        : 'TOTAL TAGIHAN STRUK';
    final copyTarget = bill.copyablePaymentTarget;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border.all(color: AppColors.primary, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: Mascot + INISIATOR // DIGITAL RECEIPT + Status Badge
          Container(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.primary, width: 1),
              ),
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.primary, width: 1),
                      ),
                      child: const MascotWidget(
                        mascot: InisiatorMascot.hitamPetak,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'INISIATOR // DIGITAL RECEIPT',
                            style: AppTypography.labelSm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            'REF: ${bill.shortRef}',
                            style: AppTypography.bodySm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                BrutalistBadge(
                  label: bill.isAllPaid ? 'LUNAS' : 'BELUM LUNAS',
                  tone: bill.isAllPaid
                      ? BrutalistBadgeTone.safe
                      : BrutalistBadgeTone.danger,
                  compact: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Event Title & Metadata
          Text(
            bill.title,
            style: AppTypography.displayLgMobile(),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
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
                  Text('•', style: AppTypography.bodySm()),
                Text(
                  'Penyelenggara: ${bill.organizerName!.trim()}',
                  style: AppTypography.bodySm(color: AppColors.primary),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(height: 1, color: AppColors.primary),
          const SizedBox(height: AppSpacing.md),

          // Highlight Box (Total Tagihan Anda)
          if (bill.members.length > 1) ...[
            Text(
              'PILIH NAMA ANDA UNTUK CEK TAGIHAN',
              style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: bill.members.map((m) {
                final isSelected = selectedMember?.name == m.name;
                return InkWell(
                  onTap: () => setState(() => _selectedMemberName = m.name),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.surfaceLowest,
                      border: Border.all(
                        color:
                            isSelected ? AppColors.primary : AppColors.border,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      m.name,
                      style: AppTypography.labelSm(
                        color: isSelected
                            ? AppColors.onPrimary
                            : AppColors.onSurface,
                      ),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],

          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: isHighlightPaid
                  ? const Color(0xFFEEF7EE)
                  : AppColors.surfaceLow,
              border: Border.all(
                color: isHighlightPaid ? AppColors.safeGreen : AppColors.primary,
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  highlightTitle,
                  style: AppTypography.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  CurrencyFormatter.formatIdr(highlightAmount),
                  style: AppTypography.displayLg(
                    color: isHighlightPaid
                        ? AppColors.safeGreen
                        : AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Icon(
                      isHighlightPaid
                          ? Icons.check_circle_outline
                          : Icons.schedule,
                      size: 16,
                      color: isHighlightPaid
                          ? AppColors.safeGreen
                          : AppColors.dangerRed,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        isHighlightPaid
                            ? 'Pembayaran telah dikonfirmasi lunas'
                            : 'Menunggu konfirmasi pembayaran',
                        style: AppTypography.bodySm(
                          color: isHighlightPaid
                              ? AppColors.safeGreen
                              : AppColors.dangerRed,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Rincian Item & Pembulatan
          Container(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'RINCIAN ITEM',
                  style: AppTypography.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                Text(
                  'JUMLAH',
                  style: AppTypography.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (bill.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                'Tidak ada rincian item terpisah.',
                style: AppTypography.bodySm(),
              ),
            )
          else
            ...bill.items.map(
              (item) => Container(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.surfaceContainer,
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '${item.quantity}x ${item.name}',
                        style: AppTypography.bodyMd(color: AppColors.onSurface),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      CurrencyFormatter.formatIdr(item.lineTotal),
                      style: AppTypography.labelLg(color: AppColors.onSurface),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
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
                ? AppColors.safeGreen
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
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.primary, width: 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'TOTAL AKHIR',
                    style: AppTypography.headlineSm(),
                  ),
                ),
                Text(
                  CurrencyFormatter.formatIdr(bill.totalAmount),
                  style: AppTypography.headlineSm(),
                ),
              ],
            ),
          ),

          if (bill.members.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              'STATUS PEMBAYARAN PESERTA (${bill.members.length})',
              style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.xs),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: bill.members.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final m = entry.value;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: m.isPaid
                          ? const Color(0xFFEEF7EE)
                          : AppColors.surfaceLowest,
                      border: idx < bill.members.length - 1
                          ? const Border(
                              bottom: BorderSide(
                                color: AppColors.border,
                                width: 1,
                              ),
                            )
                          : null,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.name,
                            style: AppTypography.bodySm(
                              color: AppColors.primary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          CurrencyFormatter.formatIdr(m.amountOwed),
                          style: AppTypography.labelLg(),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        BrutalistBadge(
                          label: m.isPaid ? 'LUNAS' : 'BELUM',
                          tone: m.isPaid
                              ? BrutalistBadgeTone.safe
                              : BrutalistBadgeTone.danger,
                          compact: true,
                        ),
                      ],
                    ),
                  );
                }).toList(growable: false),
              ),
            ),
          ],

          const SizedBox(height: AppSpacing.md),

          // Peeking Cat Mascot on top-right edge of Payment Box
          const Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: EdgeInsets.only(right: AppSpacing.md),
              child: MascotWidget(
                mascot: InisiatorMascot.peeking,
                width: 48,
                height: 30,
              ),
            ),
          ),

          // Payment Instruction Box
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_balance,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'INSTRUKSI PEMBAYARAN TRANSFER / QRIS',
                        style: AppTypography.labelSm(color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainer,
                    border: Border.all(color: AppColors.border, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'REKENING TUJUAN',
                        style: AppTypography.labelSm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      SelectableText(
                        bill.displayPaymentInstruction,
                        style: AppTypography.labelLg(color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                BrutalistButton(
                  label: _copiedPayment
                      ? 'BERHASIL DISALIN${copyTarget != null ? ' ($copyTarget)' : ''}'
                      : 'Salin Nomor Rekening',
                  icon: Icons.copy,
                  expand: true,
                  onPressed: () => _copyPaymentTarget(bill),
                ),
                const SizedBox(height: AppSpacing.sm),
                BrutalistButton(
                  label: 'Kirim Bukti Transfer via WhatsApp',
                  icon: Icons.chat_outlined,
                  variant: BrutalistButtonVariant.secondary,
                  expand: true,
                  onPressed: () =>
                      _sendProofViaWhatsApp(bill, selectedMember),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Footer Verification
          Container(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Column(
              children: [
                Wrap(
                  spacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.center,
                  children: [
                    const MascotWidget(
                      mascot: InisiatorMascot.hitamPetak,
                      width: 24,
                      height: 24,
                    ),
                    const Icon(
                      Icons.verified,
                      size: 14,
                      color: AppColors.safeGreen,
                    ),
                    Text(
                      'STRUK RESMI INISIATOR',
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'VERIFIKASI DIGITAL KAMPUS • TANPA PERLU LOGIN',
                  style: AppTypography.bodySm(color: AppColors.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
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
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodySm(color: AppColors.onSurfaceVariant),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          value,
          style: AppTypography.bodySm(color: valueColor),
        ),
      ],
    );
  }
}
