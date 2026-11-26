import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_roles.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../domain/entities/persediaan_bahan_entity.dart';
import '../../providers/auth_provider.dart';
import '../../providers/persediaan_provider.dart';
import '../../widgets/empty_state_view.dart';

class PersediaanBahanScreen extends ConsumerStatefulWidget {
  const PersediaanBahanScreen({super.key});

  @override
  ConsumerState<PersediaanBahanScreen> createState() =>
      _PersediaanBahanScreenState();
}

class _PersediaanBahanScreenState extends ConsumerState<PersediaanBahanScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _showBahanMasterDialog({PersediaanBahanEntity? existing}) async {
    final formKey = GlobalKey<FormState>();
    final namaCtrl = TextEditingController(text: existing?.namaBahan ?? '');
    final satuanCtrl = TextEditingController(text: existing?.satuan ?? 'kg');
    final minCtrl = TextEditingController(
        text: existing != null ? existing.stokMinimum.toString() : '5');
    final awalCtrl = TextEditingController(text: '0');
    final modalCtrl = TextEditingController(text: '0');

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(existing == null ? 'Tambah Bahan Baku' : 'Edit Bahan Baku'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: namaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Bahan Baku',
                    hintText: 'Ayam Segar / Cabe Rawit / Minyak Goreng / Bumbu',
                  ),
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'Minimal 2 karakter'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: satuanCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Satuan',
                    hintText: 'kg / liter / ekor / bungkus',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Satuan wajib diisi'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: minCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Batas Stok Minimum',
                  ),
                  validator: (v) {
                    final n = double.tryParse(v ?? '');
                    return (n == null || n < 0)
                        ? 'Tidak boleh negatif'
                        : null;
                  },
                ),
                if (existing == null) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: awalCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Stok Awal (Opsional)',
                    ),
                    validator: (v) {
                      final n = double.tryParse(v ?? '');
                      return (n == null || n < 0)
                          ? 'Tidak boleh negatif'
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: modalCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Biaya Modal Stok Awal (Rp)',
                      prefixText: 'Rp ',
                    ),
                  ),
                ],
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
              final user = ref.read(authControllerProvider).user;
              if (user == null) return;
              try {
                await ref.read(persediaanRepositoryProvider).saveBahanMaster(
                      idBahan: existing?.idBahan,
                      namaBahan: namaCtrl.text,
                      satuan: satuanCtrl.text,
                      stokMinimum: double.parse(minCtrl.text),
                      initialJumlah:
                          existing == null ? double.parse(awalCtrl.text) : 0.0,
                      initialHargaModal: existing == null
                          ? (int.tryParse(modalCtrl.text) ?? 0)
                          : 0,
                      actorUid: user.idPengguna,
                      actorName: user.namaPengguna,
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
    );
  }

  Future<void> _showMutationDialog({
    required PersediaanBahanEntity bahan,
    required MutationType type,
  }) async {
    final formKey = GlobalKey<FormState>();
    final qtyCtrl = TextEditingController();
    final modalCtrl = TextEditingController();
    final catatanCtrl = TextEditingController();

    final isStockIn = type == MutationType.stokMasuk;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(
          isStockIn
              ? 'Stok Masuk: ${bahan.namaBahan}'
              : 'Pemakaian: ${bahan.namaBahan}',
        ),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Saldo saat ini: ${bahan.jumlah} ${bahan.satuan}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: qtyCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Jumlah (${bahan.satuan})',
                  ),
                  validator: (v) {
                    final n = double.tryParse(v ?? '');
                    if (n == null || n <= 0) return 'Harus > 0';
                    if (!isStockIn && n > bahan.jumlah) {
                      return 'Melebihi saldo (${bahan.jumlah} ${bahan.satuan})';
                    }
                    return null;
                  },
                ),
                if (isStockIn) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: modalCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Biaya Modal Pembelian (Rp)',
                      prefixText: 'Rp ',
                      hintText: 'Wajib dicatat sesuai BR-03',
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '') ?? 0;
                      return n <= 0
                          ? 'Stok masuk wajib mencatat biaya modal > 0'
                          : null;
                    },
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: catatanCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (Opsional)',
                    hintText: 'Supplier / Keperluan produksi',
                  ),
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
              final user = ref.read(authControllerProvider).user;
              if (user == null) return;
              try {
                await ref.read(persediaanRepositoryProvider).recordMutation(
                      idBahan: bahan.idBahan,
                      jenisMutasi: type,
                      jumlahMutasi: double.parse(qtyCtrl.text),
                      hargaModal:
                          isStockIn ? int.parse(modalCtrl.text) : 0,
                      catatan: catatanCtrl.text,
                      actorUid: user.idPengguna,
                      actorName: user.namaPengguna,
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
            child: Text(isStockIn ? 'Catat Stok Masuk' : 'Catat Pemakaian'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bahanAsync = ref.watch(persediaanListProvider);
    final mutasiAsync = ref.watch(mutasiListProvider);

    return Scaffold(
      backgroundColor: AppColors.offWhite,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.maroon,
        foregroundColor: AppColors.white,
        onPressed: () => _showBahanMasterDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Bahan'),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.white,
            child: TabBar(
              controller: _tabCtrl,
              labelColor: AppColors.maroon,
              unselectedLabelColor: AppColors.textMuted,
              indicatorColor: AppColors.maroon,
              tabs: const [
                Tab(text: 'Stok Bahan Baku'),
                Tab(text: 'Riwayat Mutasi'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                bahanAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Error: $e')),
                  data: (list) {
                    if (list.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.inventory_2_outlined,
                        title: 'Belum Ada Data Bahan Baku',
                        message:
                            'Tambahkan bahan pokok seperti Ayam, Cabe, Minyak Goreng, Bumbu, dan Tepung.',
                        actionLabel: 'Tambah Bahan',
                        onAction: () => _showBahanMasterDialog(),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final b = list[index];
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        b.namaBahan,
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: b.isMenipis
                                            ? AppColors.errorBg
                                            : AppColors.successBg,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '${b.jumlah} ${b.satuan}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                          color: b.isMenipis
                                              ? AppColors.error
                                              : AppColors.success,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Edit bahan',
                                      icon: const Icon(Icons.edit_outlined,
                                          size: 20),
                                      onPressed: () => _showBahanMasterDialog(
                                          existing: b),
                                    ),
                                  ],
                                ),
                                Text(
                                  'Min. stok: ${b.stokMinimum} ${b.satuan} • Update: ${DateFormatter.formatDateTime(b.tglPencatatan)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () => _showMutationDialog(
                                          bahan: b,
                                          type: MutationType.stokMasuk,
                                        ),
                                        icon: const Icon(
                                            Icons.add_circle_outline,
                                            size: 18,
                                            color: AppColors.success),
                                        label: const Text('Stok Masuk'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: b.jumlah <= 0
                                            ? null
                                            : () => _showMutationDialog(
                                                  bahan: b,
                                                  type: MutationType.pemakaian,
                                                ),
                                        icon: const Icon(
                                            Icons.remove_circle_outline,
                                            size: 18,
                                            color: AppColors.warning),
                                        label: const Text('Pemakaian'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
                mutasiAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Error: $e')),
                  data: (list) {
                    if (list.isEmpty) {
                      return const EmptyStateView(
                        icon: Icons.history_outlined,
                        title: 'Belum Ada Mutasi',
                        message:
                            'Riwayat stok masuk dan pemakaian bahan baku akan tercatat secara otomatis di sini.',
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final m = list[index];
                        final isMasuk = m.jenisMutasi == MutationType.stokMasuk;
                        return Card(
                          child: ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isMasuk
                                    ? AppColors.successBg
                                    : AppColors.warningBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                isMasuk
                                    ? Icons.arrow_downward
                                    : Icons.arrow_upward,
                                color: isMasuk
                                    ? AppColors.success
                                    : AppColors.warning,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              '${m.namaBahan} (${isMasuk ? '+' : '-'}${m.jumlahMutasi} ${m.satuan})',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${m.jenisMutasi.label} • ${DateFormatter.formatDateTime(m.tglPencatatan)}\nSaldo: ${m.saldoSebelum} → ${m.saldoSesudah} ${m.satuan} • Oleh: ${m.namaPengguna}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: isMasuk
                                ? Text(
                                    CurrencyFormatter.formatRupiah(
                                        m.hargaModal),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.maroon,
                                    ),
                                  )
                                : null,
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
