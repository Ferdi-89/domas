import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/mascot_widget.dart';
import '../../core/widgets/module_placeholder_page.dart';
import '../../features/accounts/presentation/accounts_page.dart';
import '../../features/auth/application/auth_providers.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/profile_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/budgets/presentation/anggaran_belanja_page.dart';
import '../../features/reports/presentation/dashboard_overview_page.dart';
import '../../features/transactions/presentation/transactions_page.dart';
import '../shell/inisiator_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ref.watch(authRouterNotifierProvider);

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
        return '/login';
      }
      if (isAuthenticated && isAuthRoute) {
        return '/beranda';
      }
      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) {
          return InisiatorShell(
            currentPath: state.uri.path,
            child: child,
          );
        },
        routes: [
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
            builder: (context, state) => const ModulePlaceholderPage(
              moduleCode: 'MODUL 04 // SPLIT BILL & PIUTANG',
              title: 'Split Bill & Penagihan',
              subtitle:
                  'Pembagian tagihan itemized, proporsi pajak/diskon, dan penagihan WhatsApp.',
              planPartLabel: 'Siap di Bagian 6 (UC-21 - UC-27)',
              mascot: InisiatorMascot.pegangKoin,
              highlights: [
                'Kalkulasi proporsional item, pajak, dan diskon tepat 100%',
                'Tautan Struk Digital Tamu & tombol pengingat wa.me',
              ],
            ),
          ),
          GoRoute(
            path: '/langganan',
            builder: (context, state) => const ModulePlaceholderPage(
              moduleCode: 'MODUL 05 // LANGGANAN BERKALA',
              title: 'Langganan & Jatuh Tempo H-3',
              subtitle:
                  'Pantau tagihan rutin bulanan/mingguan/tahunan dengan pengingat H-3.',
              planPartLabel: 'Siap di Bagian 8 (UC-28 - UC-34)',
              mascot: InisiatorMascot.tidur,
              highlights: [
                'Deteksi jatuh tempo H-3 otomatis',
                'Konfirmasi bayar otomatis mencatat pengeluaran & memajukan tanggal siklus',
              ],
            ),
          ),
          GoRoute(
            path: '/laporan',
            builder: (context, state) => const ModulePlaceholderPage(
              moduleCode: 'MODUL 06 // LAPORAN & ANALITIK',
              title: 'Laporan Keuangan Bulanan',
              subtitle:
                  'Grafik arus kas mingguan, porsi pengeluaran per kategori, dan ekspor CSV.',
              planPartLabel: 'Siap di Bagian 8 (UC-35)',
              mascot: InisiatorMascot.hitamPetak,
              highlights: [
                'Chart Arus Kas Mingguan (Pemasukan vs Pengeluaran)',
                'Distribusi porsi kategori & perbandingan bulan sebelumnya',
              ],
            ),
          ),
          GoRoute(
            path: '/profil',
            builder: (context, state) => const ProfilePage(),
          ),
        ],
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: '/guest/bill/:token',
        builder: (context, state) {
          final token = state.pathParameters['token'] ?? '';
          return Scaffold(
            body: ModulePlaceholderPage(
              moduleCode: 'PUBLIC GUEST WEBVIEW',
              title: 'Struk Digital Tamu (Read-Only)',
              subtitle: 'Token struk: $token',
              planPartLabel: 'Siap di Bagian 7 (UC-23)',
              mascot: InisiatorMascot.peeking,
            ),
          );
        },
      ),
    ],
  );
});
