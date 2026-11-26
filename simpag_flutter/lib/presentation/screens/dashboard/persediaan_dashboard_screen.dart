import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_roles.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../providers/persediaan_provider.dart';
import '../../widgets/stat_card.dart';

class PersediaanDashboardScreen extends ConsumerWidget {
  const PersediaanDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bahanList = ref.watch(persediaanListProvider).valueOrNull ?? [];
    final mutasiList = ref.watch(mutasiListProvider).valueOrNull ?? [];
    final lowStock = ref.watch(lowStockBahanProvider);

    final stokMasuk = mutasiList
        .where((m) => m.jenisMutasi == MutationType.stokMasuk)
        .toList();
    final pemakaian = mutasiList
        .where((m) => m.jenisMutasi == MutationType.pemakaian)
        .toList();
    final totalModal =
        stokMasuk.fold<int>(0, (sum, m) => sum + m.hargaModal);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Dashboard Persediaan Bahan',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.charcoal,
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: () => context.go('/persediaan'),
              icon: const Icon(Icons.inventory_2_outlined, size: 18),
              label: const Text('Kelola Bahan'),
            ),
          ],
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
                  title: 'Total Bahan Baku',
                  value: '${bahanList.length} jenis',
                  subtitle: 'Terdaftar di gudang',
                  icon: Icons.kitchen_outlined,
                  onTap: () => context.go('/persediaan'),
                ),
                StatCard(
                  title: 'Stok Menipis',
                  value: '${lowStock.length} bahan',
                  subtitle: lowStock.isEmpty
                      ? 'Saldo aman'
                      : 'Segera lakukan pembelian',
                  icon: Icons.warning_amber_outlined,
                  accentColor:
                      lowStock.isEmpty ? AppColors.success : AppColors.error,
                ),
                StatCard(
                  title: 'Total Modal Pembelian',
                  value: CurrencyFormatter.formatRupiah(totalModal),
                  subtitle: '${stokMasuk.length} catatan stok masuk',
                  icon: Icons.account_balance_wallet_outlined,
                  accentColor: AppColors.warning,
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
                const Text(
                  'Riwayat Stok Masuk Terbaru',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const Divider(),
                if (stokMasuk.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Belum ada catatan stok masuk.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  )
                else
                  ...stokMasuk.take(5).map(
                        (m) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.add_circle_outline,
                              color: AppColors.success),
                          title: Text(
                            '${m.namaBahan} (+${m.jumlahMutasi} ${m.satuan})',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                              DateFormatter.formatDateTime(m.tglPencatatan)),
                          trailing: Text(
                            CurrencyFormatter.formatRupiah(m.hargaModal),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.maroon,
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Riwayat Pemakaian Bahan Terbaru',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const Divider(),
                if (pemakaian.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Belum ada catatan pemakaian bahan.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  )
                else
                  ...pemakaian.take(5).map(
                        (m) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.remove_circle_outline,
                              color: AppColors.warning),
                          title: Text(
                            '${m.namaBahan} (-${m.jumlahMutasi} ${m.satuan})',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                              '${DateFormatter.formatDateTime(m.tglPencatatan)} • Sisa: ${m.saldoSesudah} ${m.satuan}'),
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
