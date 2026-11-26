import '../../core/constants/app_roles.dart';
import '../../core/utils/date_formatter.dart';
import '../../domain/entities/laporan_summary.dart';
import '../../domain/entities/transaksi_entity.dart';
import '../local/app_database.dart';

class LaporanRepository {
  LaporanRepository({required AppDatabase db}) : _db = db;

  final AppDatabase _db;

  Future<LaporanSummary> getLaporanByRange({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final start = DateFormatter.startOfDay(startDate);
    final end = DateFormatter.endOfDay(endDate);

    final allTrx = await _db.select(_db.transaksiTable).get();
    final filteredTrx = allTrx
        .where((t) => !t.tglWaktu.isBefore(start) && !t.tglWaktu.isAfter(end))
        .toList();

    final sahRows = filteredTrx
        .where((t) => t.statusTrx == TransactionStatus.lunas.value)
        .toList()
      ..sort((a, b) => b.tglWaktu.compareTo(a.tglWaktu));
    final batalCount = filteredTrx
        .where((t) => t.statusTrx == TransactionStatus.batal.value)
        .length;

    int totalOmzet = 0;
    int totalProdukTerjual = 0;
    final sahEntities = <TransaksiEntity>[];

    for (final row in sahRows) {
      totalOmzet += row.totalOmset;
      final full = await _db.getTransaksiWithDetails(row.idTransaksi);
      if (full != null) {
        sahEntities.add(full);
        for (final d in full.details) {
          totalProdukTerjual += d.jumlahBeli;
        }
      }
    }

    // Capital cost from inventory stock-in mutations in the date range (BR-03, BR-06)
    final allMutasi = await _db.select(_db.mutasiPersediaanTable).get();
    final stockInMutasi = allMutasi.where((m) =>
        m.jenisMutasi == MutationType.stokMasuk.value &&
        !m.tglPencatatan.isBefore(start) &&
        !m.tglPencatatan.isAfter(end));

    int totalModal = 0;
    for (final m in stockInMutasi) {
      totalModal += m.hargaModal;
    }

    // Build daily series across date range
    final Map<DateTime, ({int omzet, int modal, int count})> dayBuckets = {};
    var cursor = start;
    while (!cursor.isAfter(end)) {
      dayBuckets[DateFormatter.startOfDay(cursor)] =
          (omzet: 0, modal: 0, count: 0);
      cursor = cursor.add(const Duration(days: 1));
    }

    for (final trx in sahRows) {
      final dayKey = DateFormatter.startOfDay(trx.tglWaktu);
      final prev = dayBuckets[dayKey] ?? (omzet: 0, modal: 0, count: 0);
      dayBuckets[dayKey] = (
        omzet: prev.omzet + trx.totalOmset,
        modal: prev.modal,
        count: prev.count + 1,
      );
    }

    for (final m in stockInMutasi) {
      final dayKey = DateFormatter.startOfDay(m.tglPencatatan);
      final prev = dayBuckets[dayKey] ?? (omzet: 0, modal: 0, count: 0);
      dayBuckets[dayKey] = (
        omzet: prev.omzet,
        modal: prev.modal + m.hargaModal,
        count: prev.count,
      );
    }

    final series = dayBuckets.entries
        .map((e) => DailySalesPoint(
              date: e.key,
              omzet: e.value.omzet,
              modal: e.value.modal,
              transactionCount: e.value.count,
            ))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    return LaporanSummary(
      startDate: start,
      endDate: end,
      totalOmzetSah: totalOmzet,
      totalModalPersediaan: totalModal,
      jumlahTransaksiSah: sahRows.length,
      jumlahTransaksiBatal: batalCount,
      totalProdukTerjual: totalProdukTerjual,
      transaksiSahList: sahEntities,
      dailySeries: series,
    );
  }
}
