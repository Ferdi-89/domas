import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/providers/period_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../features/auth/application/auth_providers.dart';
import '../../features/transactions/presentation/widgets/transaction_drawer.dart';
import 'notifications_button.dart';

class NavDestinationItem {
  const NavDestinationItem({
    required this.routePath,
    required this.label,
    required this.shortLabel,
    required this.icon,
  });

  final String routePath;
  final String label;
  final String shortLabel;
  final IconData icon;
}

const List<NavDestinationItem> kInisiatorDestinations = <NavDestinationItem>[
  NavDestinationItem(
    routePath: '/beranda',
    label: 'Beranda',
    shortLabel: 'Beranda',
    icon: Icons.home_outlined,
  ),
  NavDestinationItem(
    routePath: '/saldo',
    label: 'Saldo & Akun Kas',
    shortLabel: 'Saldo',
    icon: Icons.account_balance_wallet_outlined,
  ),
  NavDestinationItem(
    routePath: '/transaksi',
    label: 'Transaksi',
    shortLabel: 'Transaksi',
    icon: Icons.receipt_long_outlined,
  ),
  NavDestinationItem(
    routePath: '/anggaran',
    label: 'Anggaran & Belanja',
    shortLabel: 'Anggaran',
    icon: Icons.pie_chart_outline,
  ),
  NavDestinationItem(
    routePath: '/split-bill',
    label: 'Split Bill',
    shortLabel: 'Split Bill',
    icon: Icons.call_split_outlined,
  ),
  NavDestinationItem(
    routePath: '/langganan',
    label: 'Langganan',
    shortLabel: 'Langganan',
    icon: Icons.event_repeat_outlined,
  ),
  NavDestinationItem(
    routePath: '/laporan',
    label: 'Laporan',
    shortLabel: 'Laporan',
    icon: Icons.insights_outlined,
  ),
];

/// Shell navigasi adaptif Material 3:
/// - Desktop (`>= 1024px`): Sidebar ringkas + Topbar bersih
/// - Mobile/Tablet (`< 1024px`): AppBar ringkas + NavigationBar 4 tab + Menu Lainnya
class InisiatorShell extends ConsumerWidget {
  const InisiatorShell({
    super.key,
    required this.currentPath,
    required this.child,
    this.onQuickRecordTransaction,
  });

  final String currentPath;
  final Widget child;
  final VoidCallback? onQuickRecordTransaction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;
    final period = ref.watch(ledgerPeriodProvider);

    void handleQuickRecord() {
      if (onQuickRecordTransaction != null) {
        onQuickRecordTransaction!();
        return;
      }
      showTransactionDrawer(context);
    }

    void prevMonth() =>
        ref.read(ledgerPeriodProvider.notifier).goToPreviousMonth();
    void nextMonth() =>
        ref.read(ledgerPeriodProvider.notifier).goToNextMonth();

    if (isDesktop) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Row(
          children: [
            _DesktopSidebar(
              currentPath: currentPath,
              onSelectRoute: (path) => context.go(path),
              onQuickRecord: handleQuickRecord,
              onSignOut: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
            ),
            Expanded(
              child: Column(
                children: [
                  _DesktopTopBar(
                    period: period,
                    onPrevMonth: prevMonth,
                    onNextMonth: nextMonth,
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final mobilePrimaryRoutes = ['/beranda', '/saldo', '/transaksi'];
    final selectedIndex = mobilePrimaryRoutes.indexOf(currentPath);
    final navIndex = selectedIndex >= 0 ? selectedIndex : 3;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 16,
        title: Text(
          _titleForPath(currentPath),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.onSurface,
          ),
        ),
        actions: [
          _PeriodChip(
            period: period,
            onPrev: prevMonth,
            onNext: nextMonth,
          ),
          const SizedBox(width: 4),
          const NotificationsButton(),
          const SizedBox(width: 8),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
      ),
      body: child,
      bottomNavigationBar: NavigationBar(
        backgroundColor: AppColors.surfaceLowest,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.primaryContainer,
        selectedIndex: navIndex,
        onDestinationSelected: (index) {
          if (index < 3) {
            context.go(mobilePrimaryRoutes[index]);
          } else {
            _showMoreMenu(context, ref, currentPath);
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.primary),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon:
                Icon(Icons.account_balance_wallet, color: AppColors.primary),
            label: 'Saldo',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long, color: AppColors.primary),
            label: 'Transaksi',
          ),
          NavigationDestination(
            icon: Icon(Icons.apps_outlined),
            selectedIcon: Icon(Icons.apps, color: AppColors.primary),
            label: 'Lainnya',
          ),
        ],
      ),
    );
  }

  String _titleForPath(String path) {
    for (final item in kInisiatorDestinations) {
      if (item.routePath == path) return item.shortLabel;
    }
    return AppConfig.appName;
  }

  void _showMoreMenu(
      BuildContext context, WidgetRef ref, String currentPath) {
    final extraItems = kInisiatorDestinations.skip(3).toList();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                for (final item in extraItems)
                  ListTile(
                    leading: Icon(
                      item.icon,
                      color: currentPath == item.routePath
                          ? AppColors.primary
                          : AppColors.onSurfaceVariant,
                    ),
                    title: Text(
                      item.label,
                      style: TextStyle(
                        fontWeight: currentPath == item.routePath
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: currentPath == item.routePath
                            ? AppColors.primary
                            : AppColors.onSurface,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      context.go(item.routePath);
                    },
                  ),
                const Divider(height: 16, color: AppColors.border),
                ListTile(
                  leading: const Icon(Icons.logout, color: AppColors.dangerRed),
                  title: const Text(
                    'Keluar',
                    style: TextStyle(
                      color: AppColors.dangerRed,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    ref.read(authControllerProvider.notifier).signOut();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.currentPath,
    required this.onSelectRoute,
    required this.onQuickRecord,
    required this.onSignOut,
  });

  final String currentPath;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onQuickRecord;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet,
                    color: AppColors.onPrimary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  AppConfig.appName,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: FilledButton.icon(
              onPressed: onQuickRecord,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Catat Transaksi'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final item in kInisiatorDestinations)
                  _SidebarNavItem(
                    item: item,
                    selected: currentPath == item.routePath,
                    onTap: () => onSelectRoute(item.routePath),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.all(12),
            child: ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              leading: const Icon(
                Icons.logout,
                size: 20,
                color: AppColors.inkMuted,
              ),
              title: const Text(
                'Keluar',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: onSignOut,
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final NavDestinationItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        dense: true,
        selected: selected,
        selectedTileColor: AppColors.primaryContainer.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: Icon(
          item.icon,
          size: 20,
          color: selected ? AppColors.primary : AppColors.onSurfaceVariant,
        ),
        title: Text(
          item.label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppColors.primary : AppColors.onSurface,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({
    required this.period,
    required this.onPrevMonth,
    required this.onNextMonth,
  });

  final LedgerPeriod period;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          _PeriodChip(
            period: period,
            onPrev: onPrevMonth,
            onNext: onNextMonth,
          ),
          const SizedBox(width: 12),
          const NotificationsButton(),
        ],
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.period,
    required this.onPrev,
    required this.onNext,
  });

  final LedgerPeriod period;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onPrev,
            icon: const Icon(Icons.chevron_left, size: 18),
            visualDensity: VisualDensity.compact,
            tooltip: 'Bulan sebelumnya',
          ),
          Text(
            DateFormatter.formatMonthYearUpper(period.year, period.month),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurface,
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right, size: 18),
            visualDensity: VisualDensity.compact,
            tooltip: 'Bulan berikutnya',
          ),
        ],
      ),
    );
  }
}
