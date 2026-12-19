import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brutalist_button.dart';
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
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'KONFIRMASI BAYAR LANGGANAN',
                style: AppTypography.headlineSm(),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Pembayaran "${widget.subscription.serviceName}" akan dicatat sebagai transaksi pengeluaran (source: subscription) dan memajukan jatuh tempo berikutnya.',
                style: AppTypography.bodySm(),
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NOMINAL TAGIHAN',
                      style: AppTypography.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      CurrencyFormatter.formatIdr(widget.subscription.amount),
                      style: AppTypography.headlineMd(),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Jatuh tempo: ${DateFormatter.formatShort(widget.subscription.nextDueDate)} -> ${DateFormatter.formatShort(nextCycleDate)}',
                      style: AppTypography.bodySm(),
                    ),
                  ],
                ),
              ),
              if (activeAccounts.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'POTONG SALDO AKUN KAS',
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
                      child: Text('Tanpa memotong saldo akun'),
                    ),
                    ...activeAccounts.map(
                      (a) => DropdownMenuItem<int?>(
                        value: a.id,
                        child: Text(
                          '${a.name} (${CurrencyFormatter.formatIdr(a.balance)})',
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) => setState(() => _selectedAccountId = val),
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
                    onPressed: subsState.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  BrutalistButton(
                    label: 'KONFIRMASI BAYAR',
                    compact: true,
                    isLoading: subsState.isSubmitting,
                    onPressed: _confirm,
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
