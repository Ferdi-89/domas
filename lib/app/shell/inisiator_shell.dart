import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/providers/period_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/mascot_widget.dart';
import '../../features/auth/application/auth_providers.dart';
import '../../features/transactions/presentation/widgets/transaction_drawer.dart';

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
    icon: Icons.grid_view_sharp,
  ),
  NavDestinationItem(
    routePath: '/saldo',
    label: 'Saldo & Akun Kas',
    shortLabel: 'Saldo',
    icon: Icons.account_balance_outlined,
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
    icon: Icons.account_balance_wallet_outlined,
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

/// Shell navigasi adaptif INISIATOR sesuai referensi Stitch `01_beranda_overview`:
/// - Desktop (`>= 1024px`): Sidebar tetap 240px + Topbar 64px
/// - Mobile/Tablet (`< 1024px`): AppBar ringkas + BottomBar 4 tab + Menu Lainnya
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

    if (isDesktop) {
      return Scaffold(
        backgroundColor: AppColors.surfaceLowest,
        body: Row(
          children: [
            _DesktopSidebar(
              currentPath: currentPath,
              onSelectRoute: (path) => context.go(path),
              onQuickRecord: handleQuickRecord,
            ),
            Expanded(
              child: Column(
                children: [
                  _DesktopTopBar(
                    period: period,
                    onPrevMonth: () => ref
                        .read(ledgerPeriodProvider.notifier)
                        .goToPreviousMonth(),
                    onNextMonth: () =>
                        ref.read(ledgerPeriodProvider.notifier).goToNextMonth(),
                    onOpenProfile: () => context.go('/profil'),
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.surfaceLowest,
      appBar: _MobileAppBar(
        period: period,
        onPrevMonth: () =>
            ref.read(ledgerPeriodProvider.notifier).goToPreviousMonth(),
        onNextMonth: () =>
            ref.read(ledgerPeriodProvider.notifier).goToNextMonth(),
        onQuickRecord: handleQuickRecord,
      ),
      drawer: Drawer(
        backgroundColor: AppColors.surface,
        shape: AppBorders.zeroShape,
        child: SafeArea(
          child: _SidebarContent(
            currentPath: currentPath,
            onSelectRoute: (path) {
              Navigator.of(context).pop();
              context.go(path);
            },
            onQuickRecord: () {
              Navigator.of(context).pop();
              handleQuickRecord();
            },
          ),
        ),
      ),
      body: child,
      bottomNavigationBar: _MobileBottomBar(
        currentPath: currentPath,
        onSelectRoute: (path) => context.go(path),
        onOpenMore: () => _showMoreModulesSheet(context, currentPath),
      ),
    );
  }

  void _showMoreModulesSheet(BuildContext context, String activePath) {
    final extraRoutes = kInisiatorDestinations
        .where((item) =>
            item.routePath == '/saldo' ||
            item.routePath == '/langganan' ||
            item.routePath == '/laporan')
        .toList(growable: false);

    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(
                    bottom: BorderSide(color: AppColors.border, width: 1),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('MODUL LAINNYA', style: AppTypography.labelLg()),
                    InkWell(
                      onTap: () => Navigator.of(sheetContext).pop(),
                      child: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),
              ...extraRoutes.map((item) {
                final isActive = activePath.startsWith(item.routePath);
                return ListTile(
                  leading: Icon(
                    item.icon,
                    size: 18,
                    color: isActive ? AppColors.onPrimary : AppColors.primary,
                  ),
                  title: Text(
                    item.label,
                    style: AppTypography.labelLg(
                      color: isActive ? AppColors.onPrimary : AppColors.primary,
                    ),
                  ),
                  tileColor:
                      isActive ? AppColors.primary : AppColors.surfaceLowest,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.go(item.routePath);
                  },
                );
              }),
              ListTile(
                leading: Icon(
                  Icons.person_outline,
                  size: 18,
                  color: activePath.startsWith('/profil')
                      ? AppColors.onPrimary
                      : AppColors.primary,
                ),
                title: Text(
                  'Profil & Akun',
                  style: AppTypography.labelLg(
                    color: activePath.startsWith('/profil')
                        ? AppColors.onPrimary
                        : AppColors.primary,
                  ),
                ),
                tileColor: activePath.startsWith('/profil')
                    ? AppColors.primary
                    : AppColors.surfaceLowest,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.go('/profil');
                },
              ),
            ],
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
  });

  final String currentPath;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onQuickRecord;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSpacing.sidebarWidth,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          right: BorderSide(color: AppColors.outlineVariant, width: 1),
        ),
      ),
      child: _SidebarContent(
        currentPath: currentPath,
        onSelectRoute: onSelectRoute,
        onQuickRecord: onQuickRecord,
      ),
    );
  }
}

class _SidebarContent extends ConsumerWidget {
  const _SidebarContent({
    required this.currentPath,
    required this.onSelectRoute,
    required this.onQuickRecord,
  });

  final String currentPath;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onQuickRecord;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: AppSpacing.topbarHeight,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.outlineVariant, width: 1),
            ),
          ),
          child: Row(
            children: [
              const MascotWidget(
                mascot: InisiatorMascot.hitamPetak,
                width: 32,
                height: 32,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'INISIATOR',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headlineMd().copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.outlineVariant, width: 1),
            ),
          ),
          child: BrutalistButton(
            label: '+ CATAT TRANSAKSI',
            trailingTag: '[N]',
            expand: true,
            onPressed: onQuickRecord,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            children: kInisiatorDestinations.map((item) {
              final isSelected = currentPath.startsWith(item.routePath);
              return _SidebarNavItem(
                item: item,
                isSelected: isSelected,
                onTap: () => onSelectRoute(item.routePath),
              );
            }).toList(growable: false),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(
              top: BorderSide(color: AppColors.outlineVariant, width: 1),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => onSelectRoute('/profil'),
                  borderRadius: AppBorders.zeroRadius,
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        color: AppColors.primary,
                        alignment: Alignment.center,
                        child: Text(
                          user?.initials ?? 'IN',
                          style: AppTypography.labelSm(
                            color: AppColors.onPrimary,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              user?.name ?? 'Pengguna',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelLg(),
                            ),
                            Text(
                              user?.email ?? '-',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySm(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
                tooltip: 'Keluar',
                icon: const Icon(
                  Icons.logout_outlined,
                  size: 18,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final NavDestinationItem item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppBorders.zeroRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 11,
        ),
        color: isSelected ? AppColors.primary : Colors.transparent,
        child: Row(
          children: [
            Icon(
              item.icon,
              size: 18,
              color:
                  isSelected ? AppColors.onPrimary : AppColors.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelLg(
                  color: isSelected
                      ? AppColors.onPrimary
                      : AppColors.onSurfaceVariant,
                ).copyWith(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({
    required this.period,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onOpenProfile,
  });

  final LedgerPeriod period;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final periodText = DateFormatter.formatMonthYearUpper(
      period.year,
      period.month,
    );

    return Container(
      height: AppSpacing.topbarHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(
          bottom: BorderSide(color: AppColors.outlineVariant, width: 1),
        ),
      ),
      child: Row(
        children: [
          _PeriodSelector(
            label: periodText,
            onPrev: onPrevMonth,
            onNext: onNextMonth,
          ),
          const SizedBox(width: AppSpacing.lg),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                color: AppConfig.isSupabaseConfigured
                    ? AppColors.safeGreen
                    : AppColors.warningAmber,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                AppConfig.isSupabaseConfigured
                    ? 'LEDGER STATUS: SYNCHRONIZED'
                    : 'LEDGER STATUS: STANDBY',
                style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.outlineVariant, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.search,
                  size: 14,
                  color: AppColors.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'Cari entri...',
                  style: AppTypography.labelSm(color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton(
            onPressed: () {},
            tooltip: 'Notifikasi',
            icon: const Icon(
              Icons.notifications_none_outlined,
              size: 20,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          InkWell(
            onTap: onOpenProfile,
            borderRadius: AppBorders.zeroRadius,
            child: Container(
              width: 32,
              height: 32,
              color: AppColors.primary,
              alignment: Alignment.center,
              child: const Icon(
                Icons.person_outline,
                size: 18,
                color: AppColors.onPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _MobileAppBar({
    required this.period,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onQuickRecord,
  });

  final LedgerPeriod period;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onQuickRecord;

  @override
  Size get preferredSize => const Size.fromHeight(AppSpacing.topbarHeight);

  @override
  Widget build(BuildContext context) {
    final periodText = DateFormatter.formatMonthYearUpper(
      period.year,
      period.month,
    );

    return AppBar(
      titleSpacing: 0,
      title: Row(
        children: [
          const MascotWidget(
            mascot: InisiatorMascot.hitamPetak,
            width: 24,
            height: 24,
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              'INISIATOR',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.headlineSm().copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: _PeriodSelector(
            label: periodText,
            onPrev: onPrevMonth,
            onNext: onNextMonth,
            compact: true,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        IconButton(
          onPressed: onQuickRecord,
          tooltip: 'Catat Transaksi',
          icon: const Icon(Icons.add_box_outlined, size: 22),
        ),
      ],
    );
  }
}

class _MobileBottomBar extends StatelessWidget {
  const _MobileBottomBar({
    required this.currentPath,
    required this.onSelectRoute,
    required this.onOpenMore,
  });

  final String currentPath;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onOpenMore;

  @override
  Widget build(BuildContext context) {
    final primaryTabs = <NavDestinationItem>[
      kInisiatorDestinations[0], // Beranda
      kInisiatorDestinations[2], // Transaksi
      kInisiatorDestinations[3], // Anggaran
      kInisiatorDestinations[4], // Split Bill
    ];

    final isMoreActive = currentPath.startsWith('/saldo') ||
        currentPath.startsWith('/langganan') ||
        currentPath.startsWith('/laporan');

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              ...primaryTabs.map((item) {
                final isSelected = currentPath.startsWith(item.routePath);
                return _BottomTabItem(
                  icon: item.icon,
                  label: item.shortLabel,
                  isSelected: isSelected,
                  onTap: () => onSelectRoute(item.routePath),
                );
              }),
              _BottomTabItem(
                icon: Icons.more_horiz,
                label: 'Lainnya',
                isSelected: isMoreActive,
                onTap: onOpenMore,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomTabItem extends StatelessWidget {
  const _BottomTabItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: AppBorders.zeroRadius,
        child: Container(
          color: isSelected ? AppColors.primary : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? AppColors.onPrimary : AppColors.inkMuted,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelSm(
                  color: isSelected ? AppColors.onPrimary : AppColors.inkMuted,
                ).copyWith(fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({
    required this.label,
    required this.onPrev,
    required this.onNext,
    this.compact = false,
  });

  final String label;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: compact ? 32 : 34,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.outlineVariant, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onPrev,
            child: Container(
              width: compact ? 26 : 32,
              height: double.infinity,
              decoration: const BoxDecoration(
                border: Border(
                  right: BorderSide(color: AppColors.outlineVariant, width: 1),
                ),
              ),
              child: const Icon(Icons.chevron_left, size: 16),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? AppSpacing.sm : AppSpacing.md,
            ),
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: AppTypography.labelSm(color: AppColors.primary).copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          InkWell(
            onTap: onNext,
            child: Container(
              width: compact ? 26 : 32,
              height: double.infinity,
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: AppColors.outlineVariant, width: 1),
                ),
              ),
              child: const Icon(Icons.chevron_right, size: 16),
            ),
          ),
        ],
      ),
    );
  }
}
