import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_roles.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../providers/laporan_provider.dart';
import '../../providers/persediaan_provider.dart';
import '../../providers/transaksi_provider.dart';
import '../../widgets/sales_chart.dart';
import '../../widgets/stat_card.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final todayStart = DateFormatter.startOfDay(now);

    final trxAsync = ref.watch(transaksiListProvider);
    final mutasiAsync = ref.watch(mutasiListProvider);
    final lowStock = ref.watch(lowStockBahanProvider);
    final laporanAsync = ref.watch(laporanSummaryProvider);

    final allTrx = trxAsync.valueOrNull ?? [];
    final todaySah = allTrx
        .where((t) => t.isLunas && !t.tglWaktu.isBefore(todayStart))
        .toList();
    final todayOmzet = todaySah.fold<int>(0, (sum, t) => sum + t.totalOmset);
    final todayProdukTerjual = todaySah.fold<int>(
      0,
      (sum, t) => sum + t.details.fold<int>(0, (s, d) => s + d.jumlahBeli),
    );

    final allMutasi = mutasiAsync.valueOrNull ?? [];
    final todayModal = allMutasi
        .where((m) =>
            m.jenisMutasi == MutationType.stokMasuk &&
            !m.tglPencatatan.isBefore(todayStart))
        .fold<int>(0, (sum, m) => sum + m.hargaModal);
    final todayEstimasiLaba = todayOmzet - todayModal;

    final recentTrx = allTrx.take(5).toList();

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(laporanSummaryProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Dashboard Admin / Pemilik',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormatter.formatFullDayDate(now),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => context.go('/kasir'),
                icon: const Icon(Icons.point_of_sale, size: 18),
                label: const Text('Buka Kasir'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // KPI Grid (Actual DB statistics)
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 700 ? 3 : 2;
              return GridView.count(
                crossAxisCount: cols,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: constraints.maxWidth >= 700 ? 1.85 : 1.38,
                children: [
                  StatCard(
                    title: 'Omzet Hari Ini',
                    value: CurrencyFormatter.formatRupiah(todayOmzet),
                    subtitle: '${todaySah.length} transaksi sah',
                    icon: Icons.payments_outlined,
                    accentColor: AppColors.maroon,
                    onTap: () => context.go('/laporan'),
                  ),
                  StatCard(
                    title: 'Modal Persediaan Hari Ini',
                    value: CurrencyFormatter.formatRupiah(todayModal),
                    subtitle: 'Belanja bahan baku',
                    icon: Icons.shopping_bag_outlined,
                    accentColor: AppColors.warning,
                    onTap: () => context.go('/persediaan'),
                  ),
                  StatCard(
                    title: 'Estimasi Laba Hari Ini',
                    value: CurrencyFormatter.formatRupiah(todayEstimasiLaba),
                    subtitle: 'Omzet - Modal bahan',
                    icon: Icons.trending_up_outlined,
                    accentColor: todayEstimasiLaba >= 0
                        ? AppColors.success
                        : AppColors.error,
                    onTap: () => context.go('/laporan'),
                  ),
                  StatCard(
                    title: 'Produk Terjual Hari Ini',
                    value: '$todayProdukTerjual item',
                    subtitle: 'Dari transaksi lunas',
                    icon: Icons.fastfood_outlined,
                    accentColor: AppColors.info,
                  ),
                  StatCard(
                    title: 'Stok Bahan Menipis',
                    value: '${lowStock.length} bahan',
                    subtitle: lowStock.isEmpty
                        ? 'Semua stok aman'
                        : 'Perlu restok segera',
                    icon: Icons.warning_amber_outlined,
                    accentColor:
                        lowStock.isEmpty ? AppColors.success : AppColors.error,
                    onTap: () => context.go('/persediaan'),
                  ),
                  StatCard(
                    title: 'Total Transaksi Tercatat',
                    value: '${allTrx.length}',
                    subtitle: 'Semua riwayat lokal',
                    icon: Icons.receipt_long_outlined,
                    accentColor: AppColors.darkMaroon,
                    onTap: () => context.go('/riwayat'),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 16),

          // Quick Actions Row
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/produk'),
                    icon: const Icon(Icons.restaurant_menu_outlined, size: 18),
                    label: const Text('Kelola Produk'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/kategori'),
                    icon: const Icon(Icons.category_outlined, size: 18),
                    label: const Text('Kelola Kategori'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/persediaan'),
                    icon: const Icon(Icons.inventory_2_outlined, size: 18),
                    label: const Text('Catat Stok Bahan'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/pengguna'),
                    icon: const Icon(Icons.manage_accounts_outlined, size: 18),
                    label: const Text('Kelola Pengguna'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/ai-assistant'),
                    icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                    label: const Text('Asisten AI Bisnis'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Sales vs Capital Chart (last 7 days)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Grafik Penjualan & Modal (7 Hari)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/laporan'),
                        child: const Text('Lihat Laporan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  laporanAsync.when(
                    loading: () => const SizedBox(
                      height: 180,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => Text('Gagal memuat grafik: $e'),
                    data: (summary) => SalesChart(series: summary.dailySeries),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Low stock alert list
          if (lowStock.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Peringatan Stok Bahan Menipis',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.error,
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/persediaan'),
                          child: const Text('Kelola Stok'),
                        ),
                      ],
                    ),
                    const Divider(),
                    ...lowStock.map(
                      (b) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.warning_amber_rounded,
                            color: AppColors.warning),
                        title: Text(
                          b.namaBahan,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                            'Batas minimum: ${b.stokMinimum} ${b.satuan}'),
                        trailing: Text(
                          '${b.jumlah} ${b.satuan}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Recent Transactions
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Transaksi Terbaru',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/riwayat'),
                        child: const Text('Semua Riwayat'),
                      ),
                    ],
                  ),
                  const Divider(),
                  if (recentTrx.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          'Belum ada transaksi penjualan tercatat.',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      ),
                    )
                  else
                    ...recentTrx.map(
                      (trx) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        onTap: () => context.go('/struk/${trx.idTransaksi}'),
                        title: Text(
                          trx.idTransaksi,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle: Text(
                          '${DateFormatter.formatDateTime(trx.tglWaktu)} • ${trx.namaKasir} • ${trx.metodeBayar.label}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              CurrencyFormatter.formatRupiah(trx.totalOmset),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                decoration: trx.isBatal
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: trx.isBatal
                                    ? AppColors.textMuted
                                    : AppColors.charcoal,
                              ),
                            ),
                            Text(
                              trx.statusTrx.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: trx.isLunas
                                    ? AppColors.success
                                    : AppColors.error,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
