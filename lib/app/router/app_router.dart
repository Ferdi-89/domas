import '../../features/friends/social.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/accounts/presentation/accounts_page.dart';
import '../../features/auth/application/auth_providers.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/profile_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/budgets/presentation/anggaran_belanja_page.dart';
import '../../features/reports/presentation/dashboard_overview_page.dart';
import '../../features/reports/presentation/langganan_laporan_page.dart';
import '../../features/split_bills/presentation/guest_bill_page.dart';
import '../../features/split_bills/presentation/split_bill_page.dart';
import '../../features/transactions/presentation/transactions_page.dart';
import '../shell/inisiator_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ref.watch(authRouterNotifierProvider);

  String? pending;
  return GoRouter(
    initialLocation: '/beranda',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final path = state.uri.path;

      // Route publik Guest Webview selalu dapat diakses tanpa sesi login.
      if (path.startsWith('/guest/bill/')) {
        return null;
      }

      final isAuthenticated = ref.read(authControllerProvider).isAuthenticated;
      final isAuthRoute = path == '/login' || path == '/register';

      if (!isAuthenticated && !isAuthRoute) {
        if (path.startsWith('/teman/')) pending = path;
        return '/login';
      }
      if (isAuthenticated &&
          (isAuthRoute || (pending != null && path == '/beranda'))) {
        final next = pending;
        pending = null;
        return next ?? '/beranda';
      }
      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) {
          return UsernameGate(
            child: InisiatorShell(currentPath: state.uri.path, child: child),
          );
        },
        routes: [
          GoRoute(path: '/teman', builder: (_, _) => const FriendsPage()),
          GoRoute(
            path: '/teman/:token',
            builder: (_, s) => FriendsPage(token: s.pathParameters['token']),
          ),
          GoRoute(
            path: '/pengingat/:id',
            builder: (_, s) => ReminderPage(id: s.pathParameters['id']!),
          ),
          GoRoute(
            path: '/beranda',
            builder: (context, state) => const DashboardOverviewPage(),
          ),
          GoRoute(
            path: '/saldo',
            builder: (context, state) => const AccountsPage(),
          ),
          GoRoute(
            path: '/transaksi',
            builder: (context, state) => const TransactionsPage(),
          ),
          GoRoute(
            path: '/anggaran',
            builder: (context, state) => const AnggaranBelanjaPage(),
          ),
          GoRoute(
            path: '/split-bill',
            builder: (context, state) => const SplitBillPage(),
          ),
          GoRoute(
            path: '/langganan',
            builder: (context, state) => const LanggananLaporanPage(
              initialTab: LanggananLaporanTab.combined,
            ),
          ),
          GoRoute(
            path: '/laporan',
            builder: (context, state) => const LanggananLaporanPage(
              initialTab: LanggananLaporanTab.reports,
            ),
          ),
          GoRoute(
            path: '/profil',
            builder: (context, state) => const ProfilePage(),
          ),
        ],
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: '/guest/bill/:token',
        builder: (context, state) {
          final token = state.pathParameters['token'] ?? '';
          return GuestBillPage(guestToken: token);
        },
      ),
    ],
  );
});
