import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/entities/kategori_entity.dart';
import '../../providers/auth_provider.dart';
import '../../providers/produk_provider.dart';
import '../../widgets/empty_state_view.dart';

class KategoriManagementScreen extends ConsumerWidget {
  const KategoriManagementScreen({super.key});

  Future<void> _showKategoriDialog(
    BuildContext context,
    WidgetRef ref, {
    KategoriEntity? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final namaCtrl = TextEditingController(text: existing?.namaKategori ?? '');
    final ketCtrl = TextEditingController(text: existing?.keterangan ?? '');

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(existing == null ? 'Tambah Kategori' : 'Edit Kategori'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: namaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Kategori',
                  hintText: 'Ayam Goreng / Paket / Minuman / Pelengkap',
                ),
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'Minimal 2 karakter'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: ketCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Keterangan',
                ),
              ),
            ],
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
                await ref.read(produkRepositoryProvider).saveKategori(
                      idKategori: existing?.idKategori,
                      namaKategori: namaCtrl.text,
                      keterangan: ketCtrl.text,
                      actorUid: actor.idPengguna,
                    );
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
              } catch (e) {
                if (context.mounted) {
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
    );
  }

  Future<void> _deleteKategori(
    BuildContext context,
    WidgetRef ref,
    KategoriEntity item,
  ) async {
    try {
      await ref.read(produkRepositoryProvider).deleteKategori(item.idKategori);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kategoriAsync = ref.watch(kategoriListProvider);

    return Scaffold(
      backgroundColor: AppColors.offWhite,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.maroon,
        foregroundColor: AppColors.white,
        onPressed: () => _showKategoriDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Kategori'),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Kembali ke Produk',
                  onPressed: () => context.go('/produk'),
                  icon: const Icon(Icons.arrow_back),
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Manajemen Kategori Menu',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: kategoriAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (list) {
                if (list.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.category_outlined,
                    title: 'Belum Ada Kategori',
                    message:
                        'Buat kategori seperti Ayam Goreng, Paket Nasi, Minuman, dan Sambal/Pelengkap.',
                    actionLabel: 'Tambah Kategori',
                    onAction: () => _showKategoriDialog(context, ref),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = list[index];
                    return Card(
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.maroonSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.category_outlined,
                              color: AppColors.maroon),
                        ),
                        title: Text(
                          item.namaKategori,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          item.keterangan.isEmpty
                              ? 'Tidak ada keterangan'
                              : item.keterangan,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit kategori',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _showKategoriDialog(
                                context,
                                ref,
                                existing: item,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Hapus kategori',
                              icon: const Icon(Icons.delete_outline,
                                  color: AppColors.error),
                              onPressed: () =>
                                  _deleteKategori(context, ref, item),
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
