import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../providers/produk_provider.dart';
import '../../providers/transaksi_provider.dart';
import '../../widgets/stat_card.dart';

class KasirDashboardScreen extends ConsumerWidget {
  const KasirDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final todayStart = DateFormatter.startOfDay(now);

    final trxList = ref.watch(transaksiListProvider).valueOrNull ?? [];
    final produkList = ref.watch(produkListProvider).valueOrNull ?? [];

    final todaySah = trxList
        .where((t) => t.isLunas && !t.tglWaktu.isBefore(todayStart))
        .toList();
    final todaySales = todaySah.fold<int>(0, (sum, t) => sum + t.totalOmset);
    final availableProducts = produkList.where((p) => p.isTersedia).length;
    final recentTrx = trxList.take(5).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: AppColors.maroon,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kasir Operasional',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        DateFormatter.formatFullDayDate(now),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFFECDDE0),
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.white,
                    foregroundColor: AppColors.maroon,
                  ),
                  onPressed: () => context.go('/kasir'),
                  icon: const Icon(Icons.add_shopping_cart),
                  label: const Text('Transaksi Baru'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 680 ? 3 : 2;
            return GridView.count(
              crossAxisCount: cols,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.45,
              children: [
                StatCard(
                  title: 'Transaksi Hari Ini',
                  value: '${todaySah.length}',
                  subtitle: 'Berstatus lunas',
                  icon: Icons.receipt_outlined,
                  onTap: () => context.go('/riwayat'),
                ),
                StatCard(
                  title: 'Total Penjualan',
                  value: CurrencyFormatter.formatRupiah(todaySales),
                  subtitle: 'Omzet hari ini',
                  icon: Icons.payments_outlined,
                  accentColor: AppColors.success,
                ),
                StatCard(
                  title: 'Produk Tersedia',
                  value: '$availableProducts menu',
                  subtitle: 'Siap dijual di kasir',
                  icon: Icons.fastfood_outlined,
                  accentColor: AppColors.info,
                  onTap: () => context.go('/kasir'),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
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
                      'Transaksi Terakhir',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/riwayat'),
                      child: const Text('Lihat Semua'),
                    ),
                  ],
                ),
                const Divider(),
                if (recentTrx.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'Belum ada transaksi hari ini.',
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
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${DateFormatter.formatDateTime(trx.tglWaktu)} • ${trx.metodeBayar.label}',
                      ),
                      trailing: Text(
                        CurrencyFormatter.formatRupiah(trx.totalOmset),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: trx.isBatal
                              ? AppColors.error
                              : AppColors.charcoal,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
