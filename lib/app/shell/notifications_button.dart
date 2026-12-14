import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../features/accounts/application/accounts_providers.dart';
import '../../features/budgets/application/budgets_providers.dart';
import '../../features/subscriptions/application/subscriptions_providers.dart';
import '../../features/transactions/application/transactions_providers.dart';

class _AlertItem {
  const _AlertItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.tintColor,
    required this.routePath,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color tintColor;
  final String routePath;
}

class _ReadAlertIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  void markAllRead(Iterable<String> ids) {
    state = {...state, ...ids};
  }
}

final _readAlertIdsProvider =
    NotifierProvider<_ReadAlertIdsNotifier, Set<String>>(
  _ReadAlertIdsNotifier.new,
);

/// Tombol lonceng notifikasi di topbar dengan badge dot merah untuk alert aktif
/// (anggaran menipis/habis, saldo akun rendah, dan langganan jatuh tempo).
/// Saat panel dibuka, seluruh alert aktif otomatis ditandai sudah dibaca.
class NotificationsButton extends ConsumerWidget {
  const NotificationsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = _collectAlerts(ref);
    final readIds = ref.watch(_readAlertIdsProvider);
    final hasUnread = alerts.any((a) => !readIds.contains(a.id));

    return IconButton(
      tooltip: 'Notifikasi',
      onPressed: () {
        if (alerts.isNotEmpty) {
          ref
              .read(_readAlertIdsProvider.notifier)
              .markAllRead(alerts.map((a) => a.id));
        }
        _showNotificationsPanel(context, alerts);
      },
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(
            Icons.notifications_none_rounded,
            color: AppColors.onSurfaceVariant,
          ),
          if (hasUnread)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: AppColors.googleRed,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.surfaceLowest,
                    width: 1.5,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<_AlertItem> _collectAlerts(WidgetRef ref) {
    final items = <_AlertItem>[];

    final budgetSummary = ref.watch(budgetsPeriodSummaryProvider);
    final categoriesById =
        ref.watch(transactionsControllerProvider).categoriesById;
    for (final eval in budgetSummary.alertEvaluations) {
      final pct = eval.percentageRounded;
      final isOver = eval.ratio >= 1.0;
      final catName =
          categoriesById[eval.budget.categoryId]?.name ?? 'Kategori';
      items.add(
        _AlertItem(
          id: 'budget:${eval.budget.id}:$pct',
          title: isOver
              ? 'Anggaran $catName terlampaui ($pct%)'
              : 'Anggaran $catName menipis ($pct%)',
          subtitle:
              'Terpakai ${CurrencyFormatter.formatIdr(eval.spentAmount)} dari ${CurrencyFormatter.formatIdr(eval.budget.limitAmount)}',
          icon: Icons.pie_chart_outline_rounded,
          color: isOver ? AppColors.googleRedDark : AppColors.googleYellowDark,
          tintColor:
              isOver ? AppColors.googleRedTint : AppColors.googleYellowTint,
          routePath: '/anggaran',
        ),
      );
    }

    final accountsState = ref.watch(accountsControllerProvider);
    for (final acc in accountsState.summary.lowBalanceAccounts) {
      items.add(
        _AlertItem(
          id: 'account:${acc.id}:${acc.balance}',
          title: 'Saldo ${acc.name} rendah',
          subtitle: 'Sisa saldo ${CurrencyFormatter.formatIdr(acc.balance)}',
          icon: Icons.account_balance_wallet_outlined,
          color: AppColors.googleRedDark,
          tintColor: AppColors.googleRedTint,
          routePath: '/saldo',
        ),
      );
    }

    final dueSubs = ref.watch(dueSubscriptionsAlertsProvider);
    for (final sub in dueSubs) {
      items.add(
        _AlertItem(
          id: 'sub:${sub.subscription.id}:${sub.daysUntilDue}',
          title: 'Tagihan ${sub.subscription.serviceName} jatuh tempo',
          subtitle: sub.daysUntilDue <= 0
              ? 'Jatuh tempo hari ini • ${CurrencyFormatter.formatIdr(sub.subscription.amount)}'
              : 'Dalam ${sub.daysUntilDue} hari • ${CurrencyFormatter.formatIdr(sub.subscription.amount)}',
          icon: Icons.event_repeat_rounded,
          color: AppColors.googleBlueDark,
          tintColor: AppColors.googleBlueTint,
          routePath: '/langganan',
        ),
      );
    }

    return items;
  }

  void _showNotificationsPanel(BuildContext context, List<_AlertItem> alerts) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceLowest,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.notifications_active_outlined,
                color: AppColors.googleBlueDark,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Text(
                'Notifikasi',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurface,
                ),
              ),
              const Spacer(),
              Text(
                '${alerts.length} aktif',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: alerts.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 40,
                          color: AppColors.googleGreen,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Semua aman! Tidak ada peringatan aktif.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: alerts.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final item = alerts[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          Navigator.of(dialogContext).pop();
                          context.go(item.routePath);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: item.tintColor.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: item.color.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceLowest,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  item.icon,
                                  size: 18,
                                  color: item.color,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.subtitle,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }
}
