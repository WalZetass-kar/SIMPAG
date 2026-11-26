import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/kasir_provider.dart';
import '../../widgets/empty_state_view.dart';

class KeranjangScreen extends ConsumerWidget {
  const KeranjangScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final totalOmset = ref.watch(cartTotalOmsetProvider);

    if (cart.isEmpty) {
      return EmptyStateView(
        icon: Icons.shopping_cart_outlined,
        title: 'Keranjang Kosong',
        message: 'Tambahkan produk dari halaman kasir untuk memulai transaksi.',
        actionLabel: 'Buka Halaman Kasir',
        onAction: () => context.go('/kasir'),
      );
    }

    return Column(
      children: [
        Container(
          color: AppColors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Keranjang Belanja (${cart.length} item)',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextButton.icon(
                onPressed: () => ref.read(cartProvider.notifier).clear(),
                icon: const Icon(Icons.delete_sweep_outlined,
                    color: AppColors.error),
                label: const Text('Hapus Semua',
                    style: TextStyle(color: AppColors.error)),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: cart.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = cart[index];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.produk.namaProduk,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Harga: ${CurrencyFormatter.formatRupiah(item.produk.hargaJual)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Subtotal: ${CurrencyFormatter.formatRupiah(item.subtotal)}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.maroon,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Kurangi',
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () => ref
                                .read(cartProvider.notifier)
                                .decrement(item.produk.idProduk),
                          ),
                          Text(
                            '${item.quantity}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Tambah',
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: () {
                              try {
                                ref
                                    .read(cartProvider.notifier)
                                    .increment(item.produk.idProduk);
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.toString())),
                                );
                              }
                            },
                          ),
                          IconButton(
                            tooltip: 'Hapus item',
                            icon: const Icon(Icons.delete_outline,
                                color: AppColors.error),
                            onPressed: () => ref
                                .read(cartProvider.notifier)
                                .removeProduct(item.produk.idProduk),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          color: AppColors.white,
          padding: const EdgeInsets.all(16),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Pembayaran',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      CurrencyFormatter.formatRupiah(totalOmset),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppColors.maroon,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.go('/kasir'),
                        child: const Text('Tambah Menu'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: () => context.go('/pembayaran'),
                        child: const Text('Lanjut Pembayaran'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
