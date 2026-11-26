import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_roles.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../domain/entities/kategori_entity.dart';
import '../../../domain/entities/produk_entity.dart';
import '../../providers/auth_provider.dart';
import '../../providers/produk_provider.dart';
import '../../widgets/empty_state_view.dart';

class ProdukManagementScreen extends ConsumerStatefulWidget {
  const ProdukManagementScreen({super.key});

  @override
  ConsumerState<ProdukManagementScreen> createState() =>
      _ProdukManagementScreenState();
}

class _ProdukManagementScreenState
    extends ConsumerState<ProdukManagementScreen> {
  String _search = '';
  String? _filterKategoriId;

  Future<void> _showProdukDialog({ProdukEntity? existing}) async {
    final kategoriList = ref.read(kategoriListProvider).valueOrNull ?? [];
    if (kategoriList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Buat kategori menu terlebih dahulu.'),
          action: SnackBarAction(
            label: 'Kategori',
            onPressed: () => context.go('/kategori'),
          ),
        ),
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    final namaCtrl = TextEditingController(text: existing?.namaProduk ?? '');
    final hargaCtrl = TextEditingController(
      text: existing != null ? existing.hargaJual.toString() : '',
    );
    final stokCtrl = TextEditingController(
      text: existing != null ? existing.stokProduk.toString() : '0',
    );
    String selectedKategoriId =
        existing?.idKategori ?? kategoriList.first.idKategori;
    ProductStatus selectedStatus =
        existing?.statusProduk ?? ProductStatus.tersedia;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Tambah Produk' : 'Edit Produk'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: kategoriList.any((k) => k.idKategori == selectedKategoriId)
                        ? selectedKategoriId
                        : kategoriList.first.idKategori,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: kategoriList
                        .map((k) => DropdownMenuItem(
                              value: k.idKategori,
                              child: Text(k.namaKategori),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedKategoriId = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: namaCtrl,
                    decoration: const InputDecoration(labelText: 'Nama Produk'),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Minimal 2 karakter'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: hargaCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Harga Jual (Rp)',
                      prefixText: 'Rp ',
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '') ?? 0;
                      return n <= 0 ? 'Harga harus > 0' : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: stokCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Stok Produk'),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return (n == null || n < 0)
                          ? 'Stok tidak boleh negatif'
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ProductStatus>(
                    value: selectedStatus,
                    decoration:
                        const InputDecoration(labelText: 'Status Ketersediaan'),
                    items: ProductStatus.values
                        .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(s.label),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedStatus = val);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                if (!(formKey.currentState?.validate() ?? false)) return;
                final actor = ref.read(authControllerProvider).user;
                if (actor == null) return;
                try {
                  await ref.read(produkRepositoryProvider).saveProduk(
                        idProduk: existing?.idProduk,
                        idKategori: selectedKategoriId,
                        namaProduk: namaCtrl.text,
                        hargaJual: int.parse(hargaCtrl.text),
                        stokProduk: int.parse(stokCtrl.text),
                        statusProduk: selectedStatus,
                        actorUid: actor.idPengguna,
                      );
                  if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.toString())),
                    );
                  }
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(ProdukEntity produk) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Produk'),
        content: Text('Hapus "${produk.namaProduk}" dari daftar produk?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(produkRepositoryProvider).deleteProduk(produk.idProduk);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final produkAsync = ref.watch(produkListProvider);
    final kategoriList = ref.watch(kategoriListProvider).valueOrNull ?? [];

    return Scaffold(
      backgroundColor: AppColors.offWhite,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.maroon,
        foregroundColor: AppColors.white,
        onPressed: () => _showProdukDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Produk'),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'Cari nama produk...',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/kategori'),
                      icon: const Icon(Icons.category_outlined, size: 18),
                      label: const Text('Kategori'),
                    ),
                  ],
                ),
                if (kategoriList.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        FilterChip(
                          label: const Text('Semua'),
                          selected: _filterKategoriId == null,
                          onSelected: (_) =>
                              setState(() => _filterKategoriId = null),
                        ),
                        const SizedBox(width: 8),
                        ...kategoriList.map(
                          (KategoriEntity k) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(k.namaKategori),
                              selected: _filterKategoriId == k.idKategori,
                              onSelected: (_) => setState(
                                  () => _filterKategoriId = k.idKategori),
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
              error: (e, _) => Center(child: Text('Gagal memuat produk: $e')),
              data: (list) {
                final filtered = list.where((p) {
                  if (_filterKategoriId != null &&
                      p.idKategori != _filterKategoriId) {
                    return false;
                  }
                  if (_search.isNotEmpty &&
                      !p.namaProduk.toLowerCase().contains(_search)) {
                    return false;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.restaurant_menu_outlined,
                    title: 'Belum Ada Produk',
                    message:
                        'Tambahkan menu ayam goreng, paket, minuman, atau pelengkap agar kasir dapat melayani pesanan.',
                    actionLabel: 'Tambah Produk',
                    onAction: () => _showProdukDialog(),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.namaProduk,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: item.isTersedia
                                    ? AppColors.successBg
                                    : AppColors.errorBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                item.statusProduk.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: item.isTersedia
                                      ? AppColors.success
                                      : AppColors.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${item.namaKategori} • ${CurrencyFormatter.formatRupiah(item.hargaJual)} • Stok: ${item.stokProduk}',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) {
                            if (action == 'edit') {
                              _showProdukDialog(existing: item);
                            } else if (action == 'delete') {
                              _confirmDelete(item);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus',
                                  style: TextStyle(color: AppColors.error)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
