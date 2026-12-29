import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/providers/period_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../features/auth/application/auth_providers.dart';
import '../../features/auth/domain/user_profile.dart';
import '../../features/notifications/application/auto_capture_controller.dart';
import '../../features/transactions/presentation/widgets/transaction_drawer.dart';
import 'notifications_button.dart';

class NavDestinationItem {
  const NavDestinationItem({
    required this.routePath,
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.activeIcon,
    required this.accentColor,
  });

  final String routePath;
  final String label;
  final String shortLabel;
  final IconData icon;
  final IconData activeIcon;
  final Color accentColor;
}

const List<NavDestinationItem> kInisiatorDestinations = <NavDestinationItem>[
  NavDestinationItem(
    routePath: '/beranda',
    label: 'Dashboard',
    shortLabel: 'Dashboard',
    icon: Icons.dashboard_outlined,
    activeIcon: Icons.dashboard,
    accentColor: AppColors.primary,
  ),
  NavDestinationItem(
    routePath: '/saldo',
    label: 'Saldo',
    shortLabel: 'Saldo',
    icon: Icons.account_balance_wallet_outlined,
    activeIcon: Icons.account_balance_wallet,
    accentColor: AppColors.onTintGreen,
  ),
  NavDestinationItem(
    routePath: '/transaksi',
    label: 'Transaksi',
    shortLabel: 'Transaksi',
    icon: Icons.receipt_long_outlined,
    activeIcon: Icons.receipt_long,
    accentColor: AppColors.onTintRed,
  ),
  NavDestinationItem(
    routePath: '/anggaran',
    label: 'Anggaran',
    shortLabel: 'Anggaran',
    icon: Icons.pie_chart_outline,
    activeIcon: Icons.pie_chart,
    accentColor: AppColors.onTintYellow,
  ),
  NavDestinationItem(
    routePath: '/split-bill',
    label: 'Split Bill',
    shortLabel: 'Split Bill',
    icon: Icons.group_outlined,
    activeIcon: Icons.group,
    accentColor: AppColors.primary,
  ),
  NavDestinationItem(
    routePath: '/laporan',
    label: 'Laporan',
    shortLabel: 'Laporan',
    icon: Icons.analytics_outlined,
    activeIcon: Icons.analytics,
    accentColor: AppColors.onTintBlue,
  ),
];

/// Shell navigasi adaptif DOMAS sesuai Google Stitch (`dashboard.html`):
/// - Desktop (`>= 1024px`): Sidebar kiri 256px putih + Topbar 64px + Floating + Catat
/// - Mobile/Tablet (`< 1024px`): Topbar DOMAS + Bottom Navigation 6 menu + Floating + Catat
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
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    // Mengaktifkan auto-catat notifikasi Android selama shell aktif:
    // memasang live listener dan mengantrekan drain saat app resume.
    ref.watch(autoCaptureControllerProvider);

    void handleQuickRecord() {
      if (onQuickRecordTransaction != null) {
        onQuickRecordTransaction!();
        return;
      }
      showTransactionDrawer(context);
    }

    void prevMonth() =>
        ref.read(ledgerPeriodProvider.notifier).goToPreviousMonth();
    void nextMonth() => ref.read(ledgerPeriodProvider.notifier).goToNextMonth();
    void selectPeriod(int year, int month) =>
        ref.read(ledgerPeriodProvider.notifier).setPeriod(year, month);

    if (isDesktop) {
      return Scaffold(
        backgroundColor: AppColors.background,
        floatingActionButton: Padding(
          padding: const EdgeInsets.only(right: 8, bottom: 8),
          child: _FloatingRecordButton(onPressed: handleQuickRecord),
        ),
        body: Row(
          children: [
            _DesktopSidebar(
              currentPath: currentPath,
              user: user,
              onSelectRoute: (path) => context.go(path),
              onOpenProfile: () => context.go('/profil'),
              onSignOut: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
            ),
            Expanded(
              child: Column(
                children: [
                  _DesktopTopBar(
                    title: _titleForPath(currentPath),
                    period: period,
                    onPrevMonth: prevMonth,
                    onNextMonth: nextMonth,
                    onSelectPeriod: selectPeriod,
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      );
    }

    const mobileFabRoutes = <String>{
      '/beranda',
      '/saldo',
      '/transaksi',
      '/anggaran',
    };
    final showMobileFab = mobileFabRoutes.contains(currentPath);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(AppSpacing.mobileTopbarHeight),
        child: _MobileTopBar(
          period: period,
          user: user,
          currentPath: currentPath,
          onLogoTap: () => context.go('/beranda'),
          onOpenProfile: () => context.go('/profil'),
          onPrevMonth: prevMonth,
          onNextMonth: nextMonth,
          onSelectPeriod: selectPeriod,
        ),
      ),
      body: child,
      floatingActionButton: showMobileFab
          ? _FloatingRecordButton(
              onPressed: handleQuickRecord,
              extendedFabStyle: true,
            )
          : null,
      bottomNavigationBar: _MobileBottomNav(
        currentPath: currentPath,
        onSelectRoute: (path) => context.go(path),
      ),
    );
  }

  String _titleForPath(String path) {
    if (path == '/langganan') return 'Langganan';
    if (path.startsWith('/teman')) return 'Teman';
    if (path.startsWith('/pengingat')) return 'Rincian tagihan';
    if (path == '/profil') return 'Profil';
    for (final item in kInisiatorDestinations) {
      if (item.routePath == path) return item.shortLabel;
    }
    return AppConfig.appName;
  }
}

class _BrandLogo extends StatelessWidget {
  const _BrandLogo({required this.onTap, this.compact = false, this.subtitle});

  final VoidCallback onTap;
  final bool compact;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final boxSize = compact ? 32.0 : 36.0;
    final iconSize = compact ? 18.0 : 20.0;

    return InkWell(
      onTap: onTap,
      borderRadius: AppBorders.controlRadius,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: boxSize,
              height: boxSize,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(compact ? 10 : 12),
              ),
              child: Icon(
                Icons.account_balance_wallet,
                color: AppColors.onPrimary,
                size: iconSize,
              ),
            ),
            SizedBox(width: compact ? 8 : 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppConfig.appName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: compact
                        ? AppTypography.titleMd(color: AppColors.onSurface)
                        : AppTypography.headlineSm(color: AppColors.onSurface),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm(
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
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.currentPath,
    required this.user,
    required this.onSelectRoute,
    required this.onOpenProfile,
    required this.onSignOut,
  });

  final String currentPath;
  final UserProfile? user;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onOpenProfile;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final displayName = (user?.name ?? '').trim().isNotEmpty
        ? user!.name
        : 'Pengguna DOMAS';
    final displaySubtitle = (user?.email ?? '').trim().isNotEmpty
        ? user!.email
        : 'Akun Mahasiswa';
    final initials = user?.initials ?? 'DM';

    return Container(
      width: AppSpacing.sidebarWidth,
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BrandLogo(
            onTap: () => onSelectRoute('/beranda'),
            subtitle: 'Keuangan Mahasiswa',
          ),
          const SizedBox(height: 24),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final item in kInisiatorDestinations)
                  _SidebarNavItem(
                    item: item,
                    selected: _isSelected(item.routePath, currentPath),
                    onTap: () => onSelectRoute(item.routePath),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Material(
            color: AppColors.surface,
            borderRadius: AppBorders.controlRadius,
            child: InkWell(
              onTap: onOpenProfile,
              borderRadius: AppBorders.controlRadius,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: AppBorders.controlRadius,
                  border: Border.all(
                    color: currentPath == '/profil'
                        ? AppColors.primary
                        : AppColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.tintBlue,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initials,
                        style: AppTypography.labelMd(
                          color: AppColors.onTintBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.titleSm(),
                          ),
                          Text(
                            displaySubtitle,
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
          ),
          const SizedBox(height: 8),
          Material(
            color: Colors.transparent,
            borderRadius: AppBorders.controlRadius,
            child: InkWell(
              onTap: onSignOut,
              borderRadius: AppBorders.controlRadius,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: AppColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Keluar',
                      style: AppTypography.labelLg(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _isSelected(String routePath, String activePath) {
    if (routePath == '/laporan' && activePath == '/langganan') return true;
    return routePath == activePath;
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
      child: Material(
        color: selected ? AppColors.surfaceSubtle : Colors.transparent,
        borderRadius: AppBorders.controlRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppBorders.controlRadius,
          hoverColor: AppColors.surfaceSubtle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(
                  selected ? item.activeIcon : item.icon,
                  size: 20,
                  color: item.accentColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLg(
                      color: selected
                          ? AppColors.onSurface
                          : AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({
    required this.title,
    required this.period,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onSelectPeriod,
  });

  final String title;
  final LedgerPeriod period;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final void Function(int year, int month) onSelectPeriod;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppSpacing.topbarHeight,
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1152),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.labelLg(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              _PeriodChip(
                period: period,
                onPrev: onPrevMonth,
                onNext: onNextMonth,
                onSelectPeriod: onSelectPeriod,
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Teman',
                onPressed: () => context.go('/teman'),
                icon: const Icon(Icons.people_outline),
              ),
              const NotificationsButton(),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileTopBar extends StatelessWidget {
  const _MobileTopBar({
    required this.period,
    required this.user,
    required this.currentPath,
    required this.onLogoTap,
    required this.onOpenProfile,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onSelectPeriod,
  });

  final LedgerPeriod period;
  final UserProfile? user;
  final String currentPath;
  final VoidCallback onLogoTap;
  final VoidCallback onOpenProfile;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final void Function(int year, int month) onSelectPeriod;

  @override
  Widget build(BuildContext context) {
    final initials = user?.initials ?? 'DM';
    final isProfileActive = currentPath == '/profil';
    final label = DateFormatter.formatMonthYearShort(period.year, period.month);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: AppSpacing.mobileTopbarHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: _BrandLogo(onTap: onLogoTap, compact: true),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  flex: 0,
                  child: PopupMenuButton<String>(
                    tooltip: 'Pilih periode bulan',
                    offset: const Offset(0, 40),
                    color: AppColors.surfaceLowest,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppBorders.controlRadius,
                      side: const BorderSide(color: AppColors.border),
                    ),
                    onSelected: (value) {
                      if (value == 'prev') {
                        onPrevMonth();
                      } else if (value == 'next') {
                        onNextMonth();
                      } else {
                        final parts = value.split('-');
                        if (parts.length == 2) {
                          final y = int.tryParse(parts[0]);
                          final m = int.tryParse(parts[1]);
                          if (y != null && m != null) {
                            onSelectPeriod(y, m);
                          }
                        }
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        value: 'prev',
                        child: Row(
                          children: [
                            const Icon(Icons.chevron_left_rounded, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'Bulan Sebelumnya',
                              style: AppTypography.labelMd(
                                color: AppColors.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'next',
                        child: Row(
                          children: [
                            const Icon(Icons.chevron_right_rounded, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'Bulan Berikutnya',
                              style: AppTypography.labelMd(
                                color: AppColors.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(),
                      for (var i = -4; i <= 2; i++)
                        () {
                          final dt = DateTime(period.year, period.month + i, 1);
                          final p = LedgerPeriod(
                            year: dt.year,
                            month: dt.month,
                          );
                          final isCurrent =
                              p.year == period.year && p.month == period.month;
                          return PopupMenuItem<String>(
                            value: '${p.year}-${p.month}',
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    DateFormatter.formatMonthYearShort(
                                      p.year,
                                      p.month,
                                    ),
                                    style: AppTypography.labelLg(
                                      color: isCurrent
                                          ? AppColors.primary
                                          : AppColors.onSurface,
                                    ),
                                  ),
                                ),
                                if (isCurrent)
                                  const Icon(
                                    Icons.check,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                              ],
                            ),
                          );
                        }(),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 13,
                              color: AppColors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              label,
                              maxLines: 1,
                              softWrap: false,
                              style: AppTypography.labelSm(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.expand_more_rounded,
                              size: 14,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Teman',
                  onPressed: () => context.go('/teman'),
                  icon: const Icon(Icons.people_outline),
                ),
                const NotificationsButton(compact: true),
                const SizedBox(width: 4),
                Tooltip(
                  message: 'Pengaturan Profil',
                  child: Material(
                    color: AppColors.tintBlue,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: onOpenProfile,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isProfileActive
                                ? AppColors.primary
                                : AppColors.border,
                            width: isProfileActive ? 1.5 : 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials,
                          style: AppTypography.labelSm(
                            color: AppColors.onTintBlue,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.period,
    required this.onPrev,
    required this.onNext,
    required this.onSelectPeriod,
  });

  final LedgerPeriod period;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final void Function(int year, int month) onSelectPeriod;

  @override
  Widget build(BuildContext context) {
    final label = DateFormatter.formatMonthYearShort(period.year, period.month);

    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: AppBorders.controlRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onPrev,
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(11),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(
                height: 38,
                child: Icon(
                  Icons.chevron_left_rounded,
                  size: 18,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          PopupMenuButton<LedgerPeriod>(
            tooltip: 'Pilih periode bulan',
            offset: const Offset(0, 44),
            color: AppColors.surfaceLowest,
            shape: RoundedRectangleBorder(
              borderRadius: AppBorders.controlRadius,
              side: const BorderSide(color: AppColors.border),
            ),
            onSelected: (selected) =>
                onSelectPeriod(selected.year, selected.month),
            itemBuilder: (context) {
              return [
                for (var i = -5; i <= 2; i++)
                  () {
                    final dt = DateTime(period.year, period.month + i, 1);
                    final p = LedgerPeriod(year: dt.year, month: dt.month);
                    final isCurrent =
                        p.year == period.year && p.month == period.month;
                    return PopupMenuItem<LedgerPeriod>(
                      value: p,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              DateFormatter.formatMonthYearShort(
                                p.year,
                                p.month,
                              ),
                              style: AppTypography.labelLg(
                                color: isCurrent
                                    ? AppColors.primary
                                    : AppColors.onSurface,
                              ),
                            ),
                          ),
                          if (isCurrent)
                            const Icon(
                              Icons.check,
                              size: 16,
                              color: AppColors.primary,
                            ),
                        ],
                      ),
                    );
                  }(),
              ];
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: AppColors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: AppTypography.labelMd(color: AppColors.onSurface),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.expand_more_rounded,
                    size: 16,
                    color: AppColors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          InkWell(
            onTap: onNext,
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(11),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(
                height: 38,
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileBottomNav extends StatelessWidget {
  const _MobileBottomNav({
    required this.currentPath,
    required this.onSelectRoute,
  });

  final String currentPath;
  final ValueChanged<String> onSelectRoute;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              for (final item in kInisiatorDestinations)
                Expanded(
                  child: _MobileNavItem(
                    item: item,
                    selected:
                        item.routePath == currentPath ||
                        (item.routePath == '/laporan' &&
                            currentPath == '/langganan'),
                    onTap: () => onSelectRoute(item.routePath),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileNavItem extends StatelessWidget {
  const _MobileNavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final NavDestinationItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppBorders.controlRadius,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? AppColors.tintBlue : Colors.transparent,
                borderRadius: BorderRadius.circular(9999),
              ),
              child: Icon(
                selected ? item.activeIcon : item.icon,
                size: 20,
                color: item.accentColor,
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.shortLabel,
                maxLines: 1,
                softWrap: false,
                style:
                    AppTypography.labelSm(
                      color: selected
                          ? AppColors.primary
                          : AppColors.onSurfaceVariant,
                    ).copyWith(
                      fontSize: 10,
                      height: 1.2,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingRecordButton extends StatelessWidget {
  const _FloatingRecordButton({
    required this.onPressed,
    this.extendedFabStyle = false,
  });

  final VoidCallback onPressed;
  final bool extendedFabStyle;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(extendedFabStyle ? 16 : 12);
    return Container(
      decoration: extendedFabStyle
          ? BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: AppColors.onSurface.withValues(alpha: 0.16),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            )
          : null,
      child: Material(
        color: AppColors.primary,
        borderRadius: radius,
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: extendedFabStyle ? 16 : 20,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: AppColors.primary),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.add, size: 20, color: AppColors.onPrimary),
                const SizedBox(width: 8),
                Text(
                  'Catat',
                  style: AppTypography.labelLg(color: AppColors.onPrimary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
