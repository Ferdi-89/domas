import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../application/subscriptions_providers.dart';
import '../domain/subscription.dart';

Future<bool> showPaySubscriptionDialog(
  BuildContext context,
  WidgetRef ref, {
  required Subscription subscription,
}) async {
  final paid = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PaySubscriptionDialog(subscription: subscription),
  );
  return paid == true;
}

class _PaySubscriptionDialog extends ConsumerStatefulWidget {
  const _PaySubscriptionDialog({required this.subscription});

  final Subscription subscription;

  @override
  ConsumerState<_PaySubscriptionDialog> createState() =>
      _PaySubscriptionDialogState();
}

class _PaySubscriptionDialogState
    extends ConsumerState<_PaySubscriptionDialog> {
  int? _selectedAccountId;

  @override
  void initState() {
    super.initState();
    final activeAccounts = ref
        .read(accountsControllerProvider)
        .accounts
        .where((a) => a.isActive)
        .toList(growable: false);
    if (widget.subscription.accountId != null &&
        activeAccounts.any((a) => a.id == widget.subscription.accountId)) {
      _selectedAccountId = widget.subscription.accountId;
    } else {
      _selectedAccountId = activeAccounts.firstOrNull?.id;
    }
  }

  Future<void> _confirm() async {
    final res = await ref
        .read(subscriptionsControllerProvider.notifier)
        .paySubscription(
          subscription: widget.subscription,
          accountId: _selectedAccountId,
        );
    if (res != null && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subsState = ref.watch(subscriptionsControllerProvider);
    final activeAccounts = ref
        .watch(accountsControllerProvider)
        .accounts
        .where((a) => a.isActive)
        .toList(growable: false);
    final nextCycleDate = SubscriptionStatusEvaluator.advanceNextDueDate(
      currentDueDate: widget.subscription.nextDueDate,
      cycle: widget.subscription.billingCycle,
      dueDay: widget.subscription.dueDay,
    );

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
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.tintGreen,
                      borderRadius: AppBorders.controlRadius,
                    ),
                    child: const Icon(
                      Icons.payments_outlined,
                      size: 18,
                      color: AppColors.onTintGreen,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Konfirmasi Bayar Langganan',
                      style: AppTypography.headlineSm(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Pembayaran "${widget.subscription.serviceName}" akan dicatat sebagai transaksi pengeluaran dan memajukan jadwal jatuh tempo berikutnya.',
                style: AppTypography.bodySm(),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppBorders.controlRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nominal Tagihan', style: AppTypography.labelMd()),
                    const SizedBox(height: 4),
                    Text(
                      CurrencyFormatter.formatIdr(widget.subscription.amount),
                      style: AppTypography.headlineMd(),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Jatuh tempo: ${DateFormatter.formatShort(widget.subscription.nextDueDate)} → ${DateFormatter.formatShort(nextCycleDate)}',
                      style: AppTypography.bodySm(),
                    ),
                  ],
                ),
              ),
              if (activeAccounts.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Potong Saldo Akun Kas', style: AppTypography.labelMd()),
                const SizedBox(height: 6),
                DropdownButtonFormField<int?>(
                  initialValue: _selectedAccountId,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Tanpa memotong saldo akun'),
                    ),
                    ...activeAccounts.map(
                      (a) => DropdownMenuItem<int?>(
                        value: a.id,
                        child: Text(
                          '${a.name} (${CurrencyFormatter.formatIdr(a.balance)})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) => setState(() => _selectedAccountId = val),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: subsState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: subsState.isSubmitting ? null : _confirm,
                    child: subsState.isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : const Text('Konfirmasi Bayar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
