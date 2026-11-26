import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/app_roles.dart';
import '../presentation/providers/auth_provider.dart';
import '../presentation/screens/ai/ai_assistant_screen.dart';
import '../presentation/screens/auth/login_screen.dart';
import '../presentation/screens/dashboard/admin_dashboard_screen.dart';
import '../presentation/screens/dashboard/kasir_dashboard_screen.dart';
import '../presentation/screens/dashboard/persediaan_dashboard_screen.dart';
import '../presentation/screens/kasir/kasir_screen.dart';
import '../presentation/screens/kasir/keranjang_screen.dart';
import '../presentation/screens/kasir/pembayaran_screen.dart';
import '../presentation/screens/kasir/struk_screen.dart';
import '../presentation/screens/kategori/kategori_management_screen.dart';
import '../presentation/screens/laporan/laporan_keuangan_screen.dart';
import '../presentation/screens/pengguna/manajemen_pengguna_screen.dart';
import '../presentation/screens/persediaan/persediaan_bahan_screen.dart';
import '../presentation/screens/produk/produk_management_screen.dart';
import '../presentation/screens/profil/profil_pengaturan_screen.dart';
import '../presentation/screens/splash/splash_screen.dart';
import '../presentation/screens/transaksi/riwayat_transaksi_screen.dart';
import '../presentation/widgets/app_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

String defaultHomeForRole(UserRole role) {
  switch (role) {
    case UserRole.admin:
      return '/admin/dashboard';
    case UserRole.kasir:
      return '/kasir/dashboard';
    case UserRole.persediaan:
      return '/persediaan/dashboard';
  }
}

bool _isRouteAllowedForRole(String location, UserRole role) {
  if (location.startsWith('/profil') || location.startsWith('/ai-assistant')) {
    return true;
  }

  switch (role) {
    case UserRole.admin:
      return true;
    case UserRole.kasir:
      return location.startsWith('/kasir') ||
          location.startsWith('/keranjang') ||
          location.startsWith('/pembayaran') ||
          location.startsWith('/struk') ||
          location.startsWith('/riwayat');
    case UserRole.persediaan:
      return location.startsWith('/persediaan');
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final authCtrl = ref.read(authControllerProvider.notifier);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: authCtrl.routerRefreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (authState.status == AuthStatus.initializing) {
        return loc == '/splash' ? null : '/splash';
      }

      if (authState.status == AuthStatus.unauthenticated) {
        return loc == '/login' ? null : '/login';
      }

      final user = authState.user!;
      if (loc == '/splash' || loc == '/login') {
        return defaultHomeForRole(user.peran);
      }

      // Strict RBAC route protection
      if (!_isRouteAllowedForRole(loc, user.peran)) {
        return defaultHomeForRole(user.peran);
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) => AppShell(
          currentLocation: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/admin/dashboard',
            builder: (_, __) => const AdminDashboardScreen(),
          ),
          GoRoute(
            path: '/kasir/dashboard',
            builder: (_, __) => const KasirDashboardScreen(),
          ),
          GoRoute(
            path: '/persediaan/dashboard',
            builder: (_, __) => const PersediaanDashboardScreen(),
          ),
          GoRoute(
            path: '/produk',
            builder: (_, __) => const ProdukManagementScreen(),
          ),
          GoRoute(
            path: '/kategori',
            builder: (_, __) => const KategoriManagementScreen(),
          ),
          GoRoute(
            path: '/kasir',
            builder: (_, __) => const KasirScreen(),
          ),
          GoRoute(
            path: '/keranjang',
            builder: (_, __) => const KeranjangScreen(),
          ),
          GoRoute(
            path: '/pembayaran',
            builder: (_, __) => const PembayaranScreen(),
          ),
          GoRoute(
            path: '/struk/:idTransaksi',
            builder: (_, state) => StrukScreen(
              idTransaksi: state.pathParameters['idTransaksi'] ?? '',
            ),
          ),
          GoRoute(
            path: '/persediaan',
            builder: (_, __) => const PersediaanBahanScreen(),
          ),
          GoRoute(
            path: '/riwayat',
            builder: (_, __) => const RiwayatTransaksiScreen(),
          ),
          GoRoute(
            path: '/laporan',
            builder: (_, __) => const LaporanKeuanganScreen(),
          ),
          GoRoute(
            path: '/pengguna',
            builder: (_, __) => const ManajemenPenggunaScreen(),
          ),
          GoRoute(
            path: '/profil',
            builder: (_, __) => const ProfilPengaturanScreen(),
          ),
          GoRoute(
            path: '/ai-assistant',
            builder: (_, __) => const AiAssistantScreen(),
          ),
        ],
      ),
    ],
  );
});
