import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../domain/entities/produk_entity.dart';
import '../../providers/kasir_provider.dart';
import '../../providers/produk_provider.dart';
import '../../widgets/empty_state_view.dart';

class KasirScreen extends ConsumerWidget {
  const KasirScreen({super.key});

  void _addProduct(BuildContext context, WidgetRef ref, ProdukEntity p) {
    try {
      ref.read(cartProvider.notifier).addProduct(p);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final produkAsync = ref.watch(filteredKasirProdukProvider);
    final kategoriList = ref.watch(kategoriListProvider).valueOrNull ?? [];
    final selectedKat = ref.watch(kasirCategoryFilterProvider);
    final cart = ref.watch(cartProvider);
    final totalOmset = ref.watch(cartTotalOmsetProvider);
    final totalQty = ref.watch(cartTotalQtyProvider);

    final isWide = MediaQuery.sizeOf(context).width >= 820;

    final productPanel = Column(
      children: [
        Container(
          color: AppColors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Cari menu ayam goreng, paket, minuman...',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
                onChanged: (val) =>
                    ref.read(kasirSearchProvider.notifier).state = val,
              ),
              if (kategoriList.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      FilterChip(
                        label: const Text('Semua Menu'),
                        selected: selectedKat == null,
                        onSelected: (_) => ref
                            .read(kasirCategoryFilterProvider.notifier)
                            .state = null,
                      ),
                      const SizedBox(width: 8),
                      ...kategoriList.map(
                        (k) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(k.namaKategori),
                            selected: selectedKat == k.idKategori,
                            onSelected: (_) => ref
                                .read(kasirCategoryFilterProvider.notifier)
                                .state = k.idKategori,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: produkAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Gagal memuat menu: $e')),
            data: (products) {
              if (products.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.fastfood_outlined,
                  title: 'Produk Tidak Tersedia',
                  message:
                      'Belum ada produk aktif yang sesuai filter pencarian atau kategori.',
                );
              }

              return LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 650
                      ? 3
                      : (constraints.maxWidth >= 340 ? 2 : 1);
                  return GridView.builder(
                    padding: const EdgeInsets.all(14),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.92,
                    ),
                    itemCount: products.length,
                    itemBuilder: (context, index) {
                      final p = products[index];
                      final qtyInCart = cart
                          .where((c) => c.produk.idProduk == p.idProduk)
                          .fold<int>(0, (s, c) => s + c.quantity);

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.namaKategori,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textMuted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (qtyInCart > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.maroon,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'x$qtyInCart',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: Text(
                                  p.namaProduk,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ),
                              Text(
                                CurrencyFormatter.formatRupiah(p.hargaJual),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.maroon,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Stok: ${p.stokProduk}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: p.isTersedia
                                      ? AppColors.textMuted
                                      : AppColors.error,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                height: 38,
                                child: FilledButton(
                                  onPressed: p.isTersedia
                                      ? () => _addProduct(context, ref, p)
                                      : null,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 38),
                                    padding: EdgeInsets.zero,
                                  ),
                                  child: Text(p.isTersedia ? 'Tambah' : 'Habis'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );

    if (!isWide) {
      return Column(
        children: [
          Expanded(child: productPanel),
          if (cart.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: AppColors.white,
                border: Border(
                  top: BorderSide(color: AppColors.borderLight, width: 1),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$totalQty item di keranjang',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                          Text(
                            CurrencyFormatter.formatRupiah(totalOmset),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.maroon,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => context.go('/keranjang'),
                      child: const Text('Keranjang'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => context.go('/pembayaran'),
                      child: const Text('Bayar'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    }

    // Tablet/Wide Split POS Layout matching SRS 12.3 & 12.4
    return Row(
      children: [
        Expanded(flex: 7, child: productPanel),
        const VerticalDivider(width: 1),
        Expanded(
          flex: 4,
          child: Container(
            color: AppColors.white,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Keranjang Pesanan',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    if (cart.isNotEmpty)
                      TextButton(
                        onPressed: () => ref.read(cartProvider.notifier).clear(),
                        child: const Text('Kosongkan'),
                      ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: cart.isEmpty
                      ? const Center(
                          child: Text(
                            'Pilih menu di sebelah kiri untuk ditambahkan ke keranjang.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        )
                      : ListView.separated(
                          itemCount: cart.length,
                          separatorBuilder: (_, __) => const Divider(),
                          itemBuilder: (_, idx) {
                            final item = cart[idx];
                            return Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.produk.namaProduk,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700),
                                      ),
                                      Text(
                                        '${CurrencyFormatter.formatRupiah(item.produk.hargaJual)} x ${item.quantity}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () => ref
                                      .read(cartProvider.notifier)
                                      .decrement(item.produk.idProduk),
                                ),
                                Text(
                                  '${item.quantity}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: () {
                                    try {
                                      ref
                                          .read(cartProvider.notifier)
                                          .increment(item.produk.idProduk);
                                    } catch (e) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(content: Text(e.toString())),
                                      );
                                    }
                                  },
                                ),
                                SizedBox(
                                  width: 84,
                                  child: Text(
                                    CurrencyFormatter.formatRupiah(
                                        item.subtotal),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Tagihan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      CurrencyFormatter.formatRupiah(totalOmset),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.maroon,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed:
                      cart.isEmpty ? null : () => context.go('/pembayaran'),
                  child: const Text('Selesaikan Transaksi'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
