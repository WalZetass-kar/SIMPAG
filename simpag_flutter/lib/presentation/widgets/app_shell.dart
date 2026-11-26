import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_roles.dart';
import '../../core/theme/app_colors.dart';
import '../providers/auth_provider.dart';
import '../providers/kasir_provider.dart';
import 'sync_status_badge.dart';

class _NavDest {
  const _NavDest({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.route,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
  final int badgeCount;
}

class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.child,
    required this.currentLocation,
  });

  final Widget child;
  final String currentLocation;

  List<_NavDest> _destinationsForRole(UserRole role, int cartCount) {
    switch (role) {
      case UserRole.admin:
        return [
          const _NavDest(
            label: 'Dashboard',
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard,
            route: '/admin/dashboard',
          ),
          const _NavDest(
            label: 'Kasir',
            icon: Icons.point_of_sale_outlined,
            selectedIcon: Icons.point_of_sale,
            route: '/kasir',
          ),
          const _NavDest(
            label: 'Produk',
            icon: Icons.restaurant_menu_outlined,
            selectedIcon: Icons.restaurant_menu,
            route: '/produk',
          ),
          const _NavDest(
            label: 'Stok',
            icon: Icons.inventory_2_outlined,
            selectedIcon: Icons.inventory_2,
            route: '/persediaan',
          ),
          const _NavDest(
            label: 'Laporan',
            icon: Icons.assessment_outlined,
            selectedIcon: Icons.assessment,
            route: '/laporan',
          ),
        ];
      case UserRole.kasir:
        return [
          const _NavDest(
            label: 'Dashboard',
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard,
            route: '/kasir/dashboard',
          ),
          const _NavDest(
            label: 'Kasir',
            icon: Icons.point_of_sale_outlined,
            selectedIcon: Icons.point_of_sale,
            route: '/kasir',
          ),
          _NavDest(
            label: 'Keranjang',
            icon: Icons.shopping_cart_outlined,
            selectedIcon: Icons.shopping_cart,
            route: '/keranjang',
            badgeCount: cartCount,
          ),
          const _NavDest(
            label: 'Riwayat',
            icon: Icons.receipt_long_outlined,
            selectedIcon: Icons.receipt_long,
            route: '/riwayat',
          ),
          const _NavDest(
            label: 'Profil',
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            route: '/profil',
          ),
        ];
      case UserRole.persediaan:
        return [
          const _NavDest(
            label: 'Dashboard',
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard,
            route: '/persediaan/dashboard',
          ),
          const _NavDest(
            label: 'Bahan Baku',
            icon: Icons.inventory_2_outlined,
            selectedIcon: Icons.inventory_2,
            route: '/persediaan',
          ),
          const _NavDest(
            label: 'Profil',
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            route: '/profil',
          ),
        ];
    }
  }

  int _selectedIndex(List<_NavDest> dests) {
    final idx = dests.indexWhere((d) => currentLocation.startsWith(d.route));
    return idx == -1 ? 0 : idx;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    if (user == null) return child;

    final cartCount = ref.watch(cartTotalQtyProvider);
    final dests = _destinationsForRole(user.peran, cartCount);
    final selectedIdx = _selectedIndex(dests);
    final isWide = MediaQuery.sizeOf(context).width >= 720;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.maroon,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'SIMPAG',
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.namaPengguna,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    user.peran.label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 6),
            child: SyncStatusBadge(compact: true),
          ),
          IconButton(
            tooltip: 'Asisten AI',
            icon: const Icon(Icons.auto_awesome_outlined, color: AppColors.maroon),
            onPressed: () => context.go('/ai-assistant'),
          ),
          if (user.peran == UserRole.admin)
            PopupMenuButton<String>(
              tooltip: 'Menu Administrasi',
              icon: const Icon(Icons.more_vert),
              onSelected: (route) => context.go(route),
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: '/kategori',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.category_outlined),
                    title: Text('Manajemen Kategori'),
                  ),
                ),
                PopupMenuItem(
                  value: '/riwayat',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.receipt_long_outlined),
                    title: Text('Riwayat Transaksi'),
                  ),
                ),
                PopupMenuItem(
                  value: '/pengguna',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.manage_accounts_outlined),
                    title: Text('Manajemen Pengguna'),
                  ),
                ),
                PopupMenuItem(
                  value: '/profil',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.settings_outlined),
                    title: Text('Profil, Backup & Pengaturan'),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: selectedIdx,
                  onDestinationSelected: (i) => context.go(dests[i].route),
                  labelType: NavigationRailLabelType.all,
                  destinations: dests
                      .map(
                        (d) => NavigationRailDestination(
                          icon: _badgeIcon(d.icon, d.badgeCount),
                          selectedIcon: _badgeIcon(d.selectedIcon, d.badgeCount),
                          label: Text(d.label),
                        ),
                      )
                      .toList(),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: child),
              ],
            )
          : child,
      bottomNavigationBar: isWide
          ? null
          : Container(
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppColors.borderLight, width: 1),
                ),
              ),
              child: NavigationBar(
                selectedIndex: selectedIdx,
                onDestinationSelected: (i) => context.go(dests[i].route),
                destinations: dests
                    .map(
                      (d) => NavigationDestination(
                        icon: _badgeIcon(d.icon, d.badgeCount),
                        selectedIcon: _badgeIcon(d.selectedIcon, d.badgeCount),
                        label: d.label,
                      ),
                    )
                    .toList(),
              ),
            ),
    );
  }

  Widget _badgeIcon(IconData icon, int count) {
    if (count <= 0) return Icon(icon);
    return Badge(
      label: Text('$count'),
      backgroundColor: AppColors.maroon,
      child: Icon(icon),
    );
  }
}
