import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../domain/entities/laporan_summary.dart';
import '../../providers/core_providers.dart';
import '../../providers/laporan_provider.dart';
import '../../providers/persediaan_provider.dart';
import '../../widgets/sales_chart.dart';
import '../../widgets/stat_card.dart';

class LaporanKeuanganScreen extends ConsumerStatefulWidget {
  const LaporanKeuanganScreen({super.key});

  @override
  ConsumerState<LaporanKeuanganScreen> createState() =>
      _LaporanKeuanganScreenState();
}

class _LaporanKeuanganScreenState extends ConsumerState<LaporanKeuanganScreen> {
  bool _isExporting = false;
  bool _isAnalyzingAi = false;
  String? _aiAnalysisText;

  Future<void> _pickRange() async {
    final current = ref.read(laporanRangeProvider);
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: current,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      ref.read(laporanRangeProvider.notifier).state = picked;
      setState(() => _aiAnalysisText = null);
    }
  }

  Future<void> _exportPdf(LaporanSummary summary) async {
    setState(() => _isExporting = true);
    try {
      await ref.read(reportExportServiceProvider).exportAndSharePdf(summary);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal ekspor PDF: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportExcel(LaporanSummary summary) async {
    setState(() => _isExporting = true);
    try {
      await ref.read(reportExportServiceProvider).exportAndShareExcel(summary);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal ekspor Excel: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _runAiAnalysis(LaporanSummary summary) async {
    setState(() => _isAnalyzingAi = true);
    try {
      final lowStock = ref.read(lowStockBahanProvider);
      final text = await ref
          .read(aiAssistantServiceProvider)
          .analyzeFinancialReport(summary: summary, lowStockItems: lowStock);
      if (mounted) {
        setState(() => _aiAnalysisText = text);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _isAnalyzingAi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = ref.watch(laporanRangeProvider);
    final laporanAsync = ref.watch(laporanSummaryProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Periode Laporan Keuangan',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${DateFormatter.formatShortDate(range.start)} - ${DateFormatter.formatShortDate(range.end)}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: _pickRange,
                  icon: const Icon(Icons.date_range_outlined, size: 18),
                  label: const Text('Pilih Tanggal'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        laporanAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Center(child: Text('Gagal memuat laporan: $e')),
          data: (summary) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                        title: 'Total Omzet Sah',
                        value: CurrencyFormatter.formatRupiah(
                            summary.totalOmzetSah),
                        subtitle:
                            '${summary.jumlahTransaksiSah} transaksi lunas',
                        icon: Icons.payments_outlined,
                      ),
                      StatCard(
                        title: 'Total Modal Persediaan',
                        value: CurrencyFormatter.formatRupiah(
                            summary.totalModalPersediaan),
                        subtitle: 'Biaya stok masuk periode ini',
                        icon: Icons.shopping_bag_outlined,
                        accentColor: AppColors.warning,
                      ),
                      StatCard(
                        title: 'Estimasi Laba',
                        value: CurrencyFormatter.formatRupiah(
                            summary.estimasiLaba),
                        subtitle: 'Omzet - Modal Persediaan',
                        icon: Icons.trending_up_outlined,
                        accentColor: summary.estimasiLaba >= 0
                            ? AppColors.success
                            : AppColors.error,
                      ),
                      StatCard(
                        title: 'Produk Terjual',
                        value: '${summary.totalProdukTerjual} item',
                        subtitle: 'Dari transaksi sah',
                        icon: Icons.fastfood_outlined,
                        accentColor: AppColors.info,
                      ),
                      StatCard(
                        title: 'Transaksi Batal',
                        value: '${summary.jumlahTransaksiBatal}',
                        subtitle: 'Dikecualikan dari omzet',
                        icon: Icons.cancel_outlined,
                        accentColor: AppColors.error,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.maroonSoft,
                  borderRadius: BorderRadius.circular(10),
                  border:
                      Border.all(color: AppColors.maroon.withValues(alpha: 0.2)),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 18, color: AppColors.maroon),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        LaporanSummary.estimationDisclaimer,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Export & AI Analysis buttons
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed:
                        _isExporting ? null : () => _exportPdf(summary),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Ekspor PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        _isExporting ? null : () => _exportExcel(summary),
                    icon: const Icon(Icons.table_chart_outlined, size: 18),
                    label: const Text('Ekspor Excel (.xlsx)'),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        _isAnalyzingAi ? null : () => _runAiAnalysis(summary),
                    icon: _isAnalyzingAi
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.psychology_outlined, size: 18),
                    label: const Text('Analisis AI (Deep Thinking)'),
                  ),
                ],
              ),

              if (_aiAnalysisText != null) ...[
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.auto_awesome,
                                size: 18, color: AppColors.maroon),
                            SizedBox(width: 6),
                            Text(
                              'Analisis Keuangan AI (Gemini High Thinking)',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.maroon,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        SelectableText(
                          _aiAnalysisText!,
                          style: const TextStyle(fontSize: 13, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Grafik Omzet vs Modal Periode',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SalesChart(series: summary.dailySeries),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Rincian Transaksi Penjualan Sah',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Divider(),
                      if (summary.transaksiSahList.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            'Belum ada transaksi sah pada rentang tanggal ini.',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        )
                      else
                        ...summary.transaksiSahList.map(
                          (t) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            onTap: () =>
                                context.go('/struk/${t.idTransaksi}'),
                            title: Text(
                              t.idTransaksi,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${DateFormatter.formatDateTime(t.tglWaktu)} • ${t.namaKasir} • ${t.metodeBayar.label}',
                            ),
                            trailing: Text(
                              CurrencyFormatter.formatRupiah(t.totalOmset),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.maroon,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
