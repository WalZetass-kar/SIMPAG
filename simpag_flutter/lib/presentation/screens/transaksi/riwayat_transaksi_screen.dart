import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_roles.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../domain/entities/transaksi_entity.dart';
import '../../providers/auth_provider.dart';
import '../../providers/transaksi_provider.dart';
import '../../widgets/empty_state_view.dart';

class RiwayatTransaksiScreen extends ConsumerStatefulWidget {
  const RiwayatTransaksiScreen({super.key});

  @override
  ConsumerState<RiwayatTransaksiScreen> createState() =>
      _RiwayatTransaksiScreenState();
}

class _RiwayatTransaksiScreenState
    extends ConsumerState<RiwayatTransaksiScreen> {
  String _searchQuery = '';
  DateTime? _selectedDate;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _showCancelDialog(TransaksiEntity trx) async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;

    final formKey = GlobalKey<FormState>();
    final reasonCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Batalkan ${trx.idTransaksi}'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pembatalan akan mengecualikan transaksi ini dari omzet penjualan dan mengembalikan stok produk secara otomatis.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Alasan Pembatalan (Wajib)',
                  hintText: 'Contoh: Salah input jumlah item / pelanggan batal',
                ),
                validator: (v) => (v == null || v.trim().length < 5)
                    ? 'Alasan wajib diisi minimal 5 karakter'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Tutup'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              try {
                await ref.read(transaksiRepositoryProvider).cancelTransaction(
                      idTransaksi: trx.idTransaksi,
                      alasanBatal: reasonCtrl.text,
                      actorUid: user.idPengguna,
                      actorName: user.namaPengguna,
                      actorRole: user.peran,
                    );
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'Transaksi berhasil dibatalkan & stok dikembalikan.'),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString())),
                  );
                }
              }
            },
            child: const Text('Konfirmasi Batal'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trxAsync = ref.watch(transaksiListProvider);
    final currentUser = ref.watch(authControllerProvider).user;

    return Column(
      children: [
        Container(
          color: AppColors.white,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Cari ID transaksi (TRX-...) atau kasir',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) =>
                      setState(() => _searchQuery = v.trim().toLowerCase()),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 17),
                label: Text(
                  _selectedDate == null
                      ? 'Tanggal'
                      : DateFormatter.formatShortDate(_selectedDate!),
                ),
              ),
              if (_selectedDate != null)
                IconButton(
                  tooltip: 'Reset tanggal',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _selectedDate = null),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: trxAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e')),
            data: (list) {
              final filtered = list.where((t) {
                if (_searchQuery.isNotEmpty &&
                    !t.idTransaksi.toLowerCase().contains(_searchQuery) &&
                    !t.namaKasir.toLowerCase().contains(_searchQuery)) {
                  return false;
                }
                if (_selectedDate != null) {
                  final start = DateFormatter.startOfDay(_selectedDate!);
                  final end = DateFormatter.endOfDay(_selectedDate!);
                  if (t.tglWaktu.isBefore(start) || t.tglWaktu.isAfter(end)) {
                    return false;
                  }
                }
                return true;
              }).toList();

              if (filtered.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.receipt_long_outlined,
                  title: 'Tidak Ada Transaksi',
                  message:
                      'Belum ada transaksi yang sesuai filter pencarian atau tanggal.',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final trx = filtered[index];
                  final canCancel = trx.isLunas &&
                      currentUser != null &&
                      (currentUser.peran == UserRole.admin ||
                          (currentUser.peran == UserRole.kasir &&
                              trx.idPengguna == currentUser.idPengguna));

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
                                  trx.idTransaksi,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: trx.isLunas
                                      ? AppColors.successBg
                                      : AppColors.errorBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  trx.statusTrx.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: trx.isLunas
                                        ? AppColors.success
                                        : AppColors.error,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${DateFormatter.formatDateTime(trx.tglWaktu)} • Kasir: ${trx.namaKasir}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${trx.metodeBayar.label} • Sync: ${trx.sync.syncStatus.label}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSubtle,
                                ),
                              ),
                              Text(
                                CurrencyFormatter.formatRupiah(trx.totalOmset),
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: trx.isBatal
                                      ? AppColors.textMuted
                                      : AppColors.maroon,
                                  decoration: trx.isBatal
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ],
                          ),
                          if (trx.isBatal &&
                              (trx.alasanBatal?.isNotEmpty ?? false)) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Alasan batal: ${trx.alasanBatal}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: () =>
                                    context.go('/struk/${trx.idTransaksi}'),
                                icon: const Icon(Icons.receipt_outlined,
                                    size: 17),
                                label: const Text('Detail & Struk'),
                              ),
                              if (canCancel) ...[
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                  ),
                                  onPressed: () => _showCancelDialog(trx),
                                  icon:
                                      const Icon(Icons.cancel_outlined, size: 17),
                                  label: const Text('Batalkan'),
                                ),
                              ],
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
        ),
      ],
    );
  }
}
