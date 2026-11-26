import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../domain/entities/laporan_summary.dart';

class ReportExportService {
  Future<Uint8List> buildReportPdf(LaporanSummary summary) async {
    final doc = pw.Document();
    final maroon = PdfColor.fromHex('#781F35');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            color: maroon,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'LAPORAN KEUANGAN ${AppConstants.appName}',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      AppConstants.appTitle,
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
                pw.Text(
                  'Periode:\n${DateFormatter.formatShortDate(summary.startDate)} - ${DateFormatter.formatShortDate(summary.endDate)}',
                  textAlign: pw.TextAlign.right,
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            children: [
              _summaryRow('Total Omzet Penjualan Sah',
                  CurrencyFormatter.formatRupiah(summary.totalOmzetSah)),
              _summaryRow('Total Modal Pembelian Persediaan',
                  CurrencyFormatter.formatRupiah(summary.totalModalPersediaan)),
              _summaryRow(
                'Estimasi Laba (Omzet - Modal Persediaan)',
                CurrencyFormatter.formatRupiah(summary.estimasiLaba),
                bold: true,
              ),
              _summaryRow(
                  'Jumlah Transaksi Sah', '${summary.jumlahTransaksiSah}'),
              _summaryRow(
                  'Jumlah Transaksi Batal', '${summary.jumlahTransaksiBatal}'),
              _summaryRow(
                  'Total Produk Terjual', '${summary.totalProdukTerjual} item'),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F7F5F2'),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Text(
              'Catatan: ${LaporanSummary.estimationDisclaimer}',
              style: const pw.TextStyle(fontSize: 8),
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Rincian Transaksi Penjualan Sah',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            headerDecoration: pw.BoxDecoration(color: maroon),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headers: ['ID Transaksi', 'Tanggal', 'Kasir', 'Metode', 'Total'],
            data: summary.transaksiSahList
                .map((t) => [
                      t.idTransaksi,
                      DateFormatter.formatDateTime(t.tglWaktu),
                      t.namaKasir,
                      t.metodeBayar.label,
                      CurrencyFormatter.formatRupiah(t.totalOmset),
                    ])
                .toList(),
          ),
        ],
      ),
    );

    return doc.save();
  }

  Future<void> exportAndSharePdf(LaporanSummary summary) async {
    final bytes = await buildReportPdf(summary);
    final rangeTag =
        '${DateFormatter.formatShortDate(summary.startDate).replaceAll('/', '')}_${DateFormatter.formatShortDate(summary.endDate).replaceAll('/', '')}';
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Laporan_SIMPAG_$rangeTag.pdf',
    );
  }

  Future<String> exportAndShareExcel(LaporanSummary summary) async {
    final excel = Excel.createExcel();
    final sheetRingkasan = excel['Ringkasan'];
    excel.delete('Sheet1');

    sheetRingkasan.appendRow([
      TextCellValue('LAPORAN KEUANGAN SIMPAG'),
    ]);
    sheetRingkasan.appendRow([
      TextCellValue('Periode'),
      TextCellValue(
          '${DateFormatter.formatShortDate(summary.startDate)} - ${DateFormatter.formatShortDate(summary.endDate)}'),
    ]);
    sheetRingkasan.appendRow([
      TextCellValue('Total Omzet Penjualan Sah'),
      IntCellValue(summary.totalOmzetSah),
    ]);
    sheetRingkasan.appendRow([
      TextCellValue('Total Modal Pembelian Persediaan'),
      IntCellValue(summary.totalModalPersediaan),
    ]);
    sheetRingkasan.appendRow([
      TextCellValue('Estimasi Laba'),
      IntCellValue(summary.estimasiLaba),
    ]);
    sheetRingkasan.appendRow([
      TextCellValue('Jumlah Transaksi Sah'),
      IntCellValue(summary.jumlahTransaksiSah),
    ]);
    sheetRingkasan.appendRow([
      TextCellValue('Total Produk Terjual'),
      IntCellValue(summary.totalProdukTerjual),
    ]);
    sheetRingkasan.appendRow([
      TextCellValue('Keterangan'),
      TextCellValue(LaporanSummary.estimationDisclaimer),
    ]);

    final sheetTransaksi = excel['Rincian Transaksi'];
    sheetTransaksi.appendRow([
      TextCellValue('ID Transaksi'),
      TextCellValue('Waktu'),
      TextCellValue('Kasir'),
      TextCellValue('Metode Bayar'),
      TextCellValue('Total Omzet'),
      TextCellValue('Jumlah Bayar'),
      TextCellValue('Kembalian'),
      TextCellValue('Status'),
    ]);

    for (final trx in summary.transaksiSahList) {
      sheetTransaksi.appendRow([
        TextCellValue(trx.idTransaksi),
        TextCellValue(DateFormatter.formatDateTime(trx.tglWaktu)),
        TextCellValue(trx.namaKasir),
        TextCellValue(trx.metodeBayar.label),
        IntCellValue(trx.totalOmset),
        IntCellValue(trx.jumlahBayar),
        IntCellValue(trx.kembalian),
        TextCellValue(trx.statusTrx.label),
      ]);
    }

    final encoded = excel.encode();
    if (encoded == null) {
      throw Exception('Gagal membuat file Excel.');
    }

    final dir = await getTemporaryDirectory();
    final rangeTag =
        '${DateFormatter.formatShortDate(summary.startDate).replaceAll('/', '')}_${DateFormatter.formatShortDate(summary.endDate).replaceAll('/', '')}';
    final filePath = p.join(dir.path, 'Laporan_SIMPAG_$rangeTag.xlsx');
    final file = File(filePath);
    await file.writeAsBytes(encoded, flush: true);

    await Share.shareXFiles(
      [XFile(filePath)],
      subject: 'Laporan Keuangan SIMPAG ($rangeTag)',
    );
    return filePath;
  }

  pw.TableRow _summaryRow(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(
      fontSize: 10,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Text(label, style: style),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Text(value, style: style, textAlign: pw.TextAlign.right),
        ),
      ],
    );
  }
}
