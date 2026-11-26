import 'transaksi_entity.dart';

class DailySalesPoint {
  const DailySalesPoint({
    required this.date,
    required this.omzet,
    required this.modal,
    required this.transactionCount,
  });

  final DateTime date;
  final int omzet;
  final int modal;
  final int transactionCount;
}

class LaporanSummary {
  const LaporanSummary({
    required this.startDate,
    required this.endDate,
    required this.totalOmzetSah,
    required this.totalModalPersediaan,
    required this.jumlahTransaksiSah,
    required this.jumlahTransaksiBatal,
    required this.totalProdukTerjual,
    required this.transaksiSahList,
    required this.dailySeries,
  });

  final DateTime startDate;
  final DateTime endDate;
  final int totalOmzetSah;
  final int totalModalPersediaan;
  final int jumlahTransaksiSah;
  final int jumlahTransaksiBatal;
  final int totalProdukTerjual;
  final List<TransaksiEntity> transaksiSahList;
  final List<DailySalesPoint> dailySeries;

  /// BR-06: Estimasi Laba = Total Omzet Penjualan Sah - Total Modal Persediaan
  int get estimasiLaba => totalOmzetSah - totalModalPersediaan;

  static const String estimationDisclaimer =
      'Estimasi laba dihitung dari Total Omzet Penjualan Sah dikurangi Total Modal Persediaan bahan baku yang tercatat pada periode terpilih. Angka ini merupakan estimasi operasional dan bukan laporan laba rugi bersih akuntansi penuh (tidak mencakup beban tetap seperti sewa, listrik, atau gaji).';
}
