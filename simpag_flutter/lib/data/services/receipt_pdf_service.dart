import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../domain/entities/transaksi_entity.dart';

class ReceiptPdfService {
  Future<Uint8List> buildReceiptPdf(TransaksiEntity trx) async {
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(10),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Center(
                child: pw.Text(
                  AppConstants.storeName,
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Center(
                child: pw.Text(
                  AppConstants.storeTagline,
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Divider(thickness: 0.8),
              _infoRow('No. Transaksi', trx.idTransaksi),
              _infoRow('Tanggal', DateFormatter.formatDateTime(trx.tglWaktu)),
              _infoRow('Kasir', trx.namaKasir),
              _infoRow('Metode', trx.metodeBayar.label),
              _infoRow('Status', trx.statusTrx.label.toUpperCase()),
              pw.Divider(thickness: 0.8),
              ...trx.details.map(
                (item) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        item.namaProdukSnapshot,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            '${item.jumlahBeli} x ${CurrencyFormatter.formatRupiah(item.hargaSatuan)}',
                            style: const pw.TextStyle(fontSize: 8.5),
                          ),
                          pw.Text(
                            CurrencyFormatter.formatRupiah(item.subtotal),
                            style: const pw.TextStyle(fontSize: 8.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              pw.Divider(thickness: 0.8),
              _totalRow('Total', CurrencyFormatter.formatRupiah(trx.totalOmset),
                  isBold: true),
              _totalRow('Bayar', CurrencyFormatter.formatRupiah(trx.jumlahBayar)),
              _totalRow('Kembalian', CurrencyFormatter.formatRupiah(trx.kembalian)),
              if (trx.isBatal && (trx.alasanBatal?.isNotEmpty ?? false)) ...[
                pw.SizedBox(height: 6),
                pw.Container(
                  padding: const pw.EdgeInsets.all(4),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(width: 0.6),
                  ),
                  child: pw.Text(
                    'DIBATALKAN: ${trx.alasanBatal}',
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ],
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Text(
                  'Terima kasih atas kunjungan Anda!',
                  style: const pw.TextStyle(fontSize: 8.5),
                ),
              ),
              pw.Center(
                child: pw.Text(
                  'Status Sync: ${trx.sync.syncStatus.label}',
                  style: const pw.TextStyle(fontSize: 7),
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  Future<void> printReceipt(TransaksiEntity trx) async {
    final bytes = await buildReceiptPdf(trx);
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'Struk_${trx.idTransaksi}.pdf',
    );
  }

  Future<void> shareReceiptPdf(TransaksiEntity trx) async {
    final bytes = await buildReceiptPdf(trx);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Struk_${trx.idTransaksi}.pdf',
    );
  }

  Future<void> shareReceiptText(TransaksiEntity trx) async {
    final buffer = StringBuffer()
      ..writeln('*${AppConstants.storeName}*')
      ..writeln('No: ${trx.idTransaksi}')
      ..writeln('Tanggal: ${DateFormatter.formatDateTime(trx.tglWaktu)}')
      ..writeln('Kasir: ${trx.namaKasir}')
      ..writeln('--------------------------------');
    for (final d in trx.details) {
      buffer.writeln(
          '${d.namaProdukSnapshot}\n  ${d.jumlahBeli} x ${CurrencyFormatter.formatRupiah(d.hargaSatuan)} = ${CurrencyFormatter.formatRupiah(d.subtotal)}');
    }
    buffer
      ..writeln('--------------------------------')
      ..writeln('Total: *${CurrencyFormatter.formatRupiah(trx.totalOmset)}*')
      ..writeln(
          'Bayar (${trx.metodeBayar.label}): ${CurrencyFormatter.formatRupiah(trx.jumlahBayar)}')
      ..writeln('Kembalian: ${CurrencyFormatter.formatRupiah(trx.kembalian)}')
      ..writeln('Status: ${trx.statusTrx.label.toUpperCase()}');

    await Share.share(buffer.toString(), subject: 'Struk ${trx.idTransaksi}');
  }

  pw.Widget _infoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
          pw.Text(value, style: const pw.TextStyle(fontSize: 8)),
        ],
      ),
    );
  }

  pw.Widget _totalRow(String label, String value, {bool isBold = false}) {
    final style = pw.TextStyle(
      fontSize: isBold ? 10 : 8.5,
      fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: style),
          pw.Text(value, style: style),
        ],
      ),
    );
  }
}
