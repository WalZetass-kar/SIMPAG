import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../providers/core_providers.dart';
import '../../providers/transaksi_provider.dart';

class StrukScreen extends ConsumerWidget {
  const StrukScreen({super.key, required this.idTransaksi});

  final String idTransaksi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trxAsync = ref.watch(transaksiDetailProvider(idTransaksi));

    return trxAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Gagal memuat struk: $e')),
      data: (trx) {
        if (trx == null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Transaksi tidak ditemukan.'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => context.go('/riwayat'),
                  child: const Text('Ke Riwayat'),
                ),
              ],
            ),
          );
        }

        final pdfService = ref.read(receiptPdfServiceProvider);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Column(
                              children: [
                                Icon(
                                  trx.isLunas
                                      ? Icons.check_circle_outline
                                      : Icons.cancel_outlined,
                                  size: 42,
                                  color: trx.isLunas
                                      ? AppColors.success
                                      : AppColors.error,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  AppConstants.storeName,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  trx.isLunas
                                      ? 'Transaksi Lunas'
                                      : 'Transaksi Dibatalkan',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: trx.isLunas
                                        ? AppColors.success
                                        : AppColors.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 24),
                          _metaRow('No. Transaksi', trx.idTransaksi),
                          _metaRow('Waktu',
                              DateFormatter.formatDateTime(trx.tglWaktu)),
                          _metaRow('Kasir', trx.namaKasir),
                          _metaRow('Metode Bayar', trx.metodeBayar.label),
                          _metaRow('Status Sync', trx.sync.syncStatus.label),
                          const Divider(height: 24),
                          ...trx.details.map(
                            (d) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          d.namaProdukSnapshot,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600),
                                        ),
                                        Text(
                                          '${d.jumlahBeli} x ${CurrencyFormatter.formatRupiah(d.hargaSatuan)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    CurrencyFormatter.formatRupiah(d.subtotal),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Divider(height: 24),
                          _totalRow(
                            'Total',
                            CurrencyFormatter.formatRupiah(trx.totalOmset),
                            highlight: true,
                          ),
                          _totalRow(
                            'Dibayar',
                            CurrencyFormatter.formatRupiah(trx.jumlahBayar),
                          ),
                          _totalRow(
                            'Kembalian',
                            CurrencyFormatter.formatRupiah(trx.kembalian),
                          ),
                          if (trx.isBatal &&
                              (trx.alasanBatal?.isNotEmpty ?? false)) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.errorBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Alasan Pembatalan: ${trx.alasanBatal}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => pdfService.printReceipt(trx),
                          icon: const Icon(Icons.print_outlined, size: 18),
                          label: const Text('Cetak Struk'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => pdfService.shareReceiptPdf(trx),
                          icon: const Icon(Icons.picture_as_pdf_outlined,
                              size: 18),
                          label: const Text('Bagikan PDF'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => pdfService.shareReceiptText(trx),
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: const Text('Bagikan Teks Struk'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => context.go('/kasir'),
                    child: const Text('Kembali ke Kasir (Transaksi Baru)'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _metaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
          Text(value,
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _totalRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: highlight ? 15 : 13.5,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: highlight ? 17 : 13.5,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
              color: highlight ? AppColors.maroon : AppColors.charcoal,
            ),
          ),
        ],
      ),
    );
  }
}
