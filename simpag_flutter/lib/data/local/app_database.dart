import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/constants/app_roles.dart';
import '../../domain/entities/detail_transaksi_entity.dart';
import '../../domain/entities/kategori_entity.dart';
import '../../domain/entities/pengguna_entity.dart';
import '../../domain/entities/persediaan_bahan_entity.dart';
import '../../domain/entities/produk_entity.dart';
import '../../domain/entities/sync_metadata.dart';
import '../../domain/entities/transaksi_entity.dart';
import 'tables/detail_transaksi_table.dart';
import 'tables/kategori_table.dart';
import 'tables/pengguna_table.dart';
import 'tables/persediaan_bahan_table.dart';
import 'tables/produk_table.dart';
import 'tables/sync_queue_table.dart';
import 'tables/transaksi_table.dart';

part 'app_database.g.dart';

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'simpag_offline.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

@DriftDatabase(
  tables: [
    PenggunaTable,
    KategoriTable,
    ProdukTable,
    TransaksiTable,
    DetailTransaksiTable,
    PersediaanBahanTable,
    MutasiPersediaanTable,
    SyncQueueTable,
    AuditLogTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  // ===========================================================================
  // REACTIVE STREAMS FOR UI (0ms offline-first reads)
  // ===========================================================================

  Stream<List<KategoriEntity>> watchAllKategori() {
    return (select(kategoriTable)
          ..orderBy([(t) => OrderingTerm.asc(t.namaKategori)]))
        .watch()
        .map((rows) => rows.map(_mapKategori).toList());
  }

  Stream<List<ProdukEntity>> watchAllProduk() {
    final query = select(produkTable).join([
      leftOuterJoin(
        kategoriTable,
        kategoriTable.idKategori.equalsExp(produkTable.idKategori),
      ),
    ])
      ..orderBy([OrderingTerm.asc(produkTable.namaProduk)]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final pRow = row.readTable(produkTable);
        final kRow = row.readTableOrNull(kategoriTable);
        return _mapProduk(pRow, namaKategori: kRow?.namaKategori ?? '-');
      }).toList();
    });
  }

  Stream<List<PersediaanBahanEntity>> watchAllPersediaan() {
    return (select(persediaanBahanTable)
          ..orderBy([(t) => OrderingTerm.asc(t.namaBahan)]))
        .watch()
        .map((rows) => rows.map(_mapPersediaan).toList());
  }

  Stream<List<MutasiPersediaanEntity>> watchAllMutasi({String? idBahan}) {
    final q = select(mutasiPersediaanTable)
      ..orderBy([(t) => OrderingTerm.desc(t.tglPencatatan)]);
    if (idBahan != null) {
      q.where((t) => t.idBahan.equals(idBahan));
    }
    return q.watch().map((rows) => rows.map(_mapMutasi).toList());
  }

  Stream<List<TransaksiEntity>> watchAllTransaksi() {
    return (select(transaksiTable)
          ..orderBy([(t) => OrderingTerm.desc(t.tglWaktu)]))
        .watch()
        .asyncMap((rows) async {
      final result = <TransaksiEntity>[];
      for (final row in rows) {
        final details = await (select(detailTransaksiTable)
              ..where((d) => d.idTransaksi.equals(row.idTransaksi)))
            .get();
        result.add(_mapTransaksi(row, details.map(_mapDetail).toList()));
      }
      return result;
    });
  }

  Stream<List<PenggunaEntity>> watchAllPengguna() {
    return (select(penggunaTable)
          ..orderBy([(t) => OrderingTerm.asc(t.namaPengguna)]))
        .watch()
        .map((rows) => rows.map(_mapPengguna).toList());
  }

  Stream<int> watchPendingSyncCount() {
    final query = select(syncQueueTable);
    return query.watch().map((rows) => rows.length);
  }

  Future<List<SyncQueueTableData>> getPendingQueueItems() {
    return (select(syncQueueTable)
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<TransaksiEntity?> getTransaksiWithDetails(String idTransaksi) async {
    final row = await (select(transaksiTable)
          ..where((t) => t.idTransaksi.equals(idTransaksi)))
        .getSingleOrNull();
    if (row == null) return null;
    final details = await (select(detailTransaksiTable)
          ..where((d) => d.idTransaksi.equals(idTransaksi)))
        .get();
    return _mapTransaksi(row, details.map(_mapDetail).toList());
  }

  // ===========================================================================
  // ROW MAPPERS
  // ===========================================================================

  PenggunaEntity _mapPengguna(PenggunaTableData row) {
    return PenggunaEntity(
      idPengguna: row.idPengguna,
      namaPengguna: row.namaPengguna,
      username: row.username,
      email: row.email,
      peran: UserRole.fromValue(row.peran),
      statusAkun: AccountStatus.fromValue(row.statusAkun),
      sync: SyncMetadata(
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        createdBy: row.createdBy,
        syncStatus: SyncStatus.fromValue(row.syncStatus),
        deviceId: row.deviceId,
        operationId: row.operationId,
      ),
    );
  }

  KategoriEntity _mapKategori(KategoriTableData row) {
    return KategoriEntity(
      idKategori: row.idKategori,
      namaKategori: row.namaKategori,
      keterangan: row.keterangan,
      sync: SyncMetadata(
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        createdBy: row.createdBy,
        syncStatus: SyncStatus.fromValue(row.syncStatus),
        deviceId: row.deviceId,
        operationId: row.operationId,
      ),
    );
  }

  ProdukEntity _mapProduk(ProdukTableData row, {String namaKategori = ''}) {
    return ProdukEntity(
      idProduk: row.idProduk,
      idKategori: row.idKategori,
      namaProduk: row.namaProduk,
      hargaJual: row.hargaJual,
      stokProduk: row.stokProduk,
      statusProduk: ProductStatus.fromValue(row.statusProduk),
      namaKategori: namaKategori,
      sync: SyncMetadata(
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        createdBy: row.createdBy,
        syncStatus: SyncStatus.fromValue(row.syncStatus),
        deviceId: row.deviceId,
        operationId: row.operationId,
      ),
    );
  }

  TransaksiEntity _mapTransaksi(
    TransaksiTableData row,
    List<DetailTransaksiEntity> details,
  ) {
    return TransaksiEntity(
      idTransaksi: row.idTransaksi,
      idPengguna: row.idPengguna,
      namaKasir: row.namaKasir,
      tglWaktu: row.tglWaktu,
      totalOmset: row.totalOmset,
      metodeBayar: PaymentMethod.fromValue(row.metodeBayar),
      jumlahBayar: row.jumlahBayar,
      kembalian: row.kembalian,
      statusTrx: TransactionStatus.fromValue(row.statusTrx),
      alasanBatal: row.alasanBatal,
      dibatalkanOleh: row.dibatalkanOleh,
      dibatalkanPada: row.dibatalkanPada,
      details: details,
      sync: SyncMetadata(
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        createdBy: row.createdBy,
        syncStatus: SyncStatus.fromValue(row.syncStatus),
        deviceId: row.deviceId,
        operationId: row.operationId,
      ),
    );
  }

  DetailTransaksiEntity _mapDetail(DetailTransaksiTableData row) {
    return DetailTransaksiEntity(
      idDetail: row.idDetail,
      idTransaksi: row.idTransaksi,
      idProduk: row.idProduk,
      namaProdukSnapshot: row.namaProdukSnapshot,
      jumlahBeli: row.jumlahBeli,
      hargaSatuan: row.hargaSatuan,
      subtotal: row.subtotal,
      sync: SyncMetadata(
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        createdBy: row.createdBy,
        syncStatus: SyncStatus.fromValue(row.syncStatus),
        deviceId: row.deviceId,
        operationId: row.operationId,
      ),
    );
  }

  PersediaanBahanEntity _mapPersediaan(PersediaanBahanTableData row) {
    return PersediaanBahanEntity(
      idBahan: row.idBahan,
      idPengguna: row.idPengguna,
      namaBahan: row.namaBahan,
      jumlah: row.jumlah,
      satuan: row.satuan,
      stokMinimum: row.stokMinimum,
      jenisMutasi: MutationType.fromValue(row.jenisMutasi),
      tglPencatatan: row.tglPencatatan,
      hargaModal: row.hargaModal,
      sync: SyncMetadata(
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        createdBy: row.createdBy,
        syncStatus: SyncStatus.fromValue(row.syncStatus),
        deviceId: row.deviceId,
        operationId: row.operationId,
      ),
    );
  }

  MutasiPersediaanEntity _mapMutasi(MutasiPersediaanTableData row) {
    return MutasiPersediaanEntity(
      idMutasi: row.idMutasi,
      idBahan: row.idBahan,
      idPengguna: row.idPengguna,
      namaPengguna: row.namaPengguna,
      namaBahan: row.namaBahan,
      jumlahMutasi: row.jumlahMutasi,
      saldoSebelum: row.saldoSebelum,
      saldoSesudah: row.saldoSesudah,
      satuan: row.satuan,
      jenisMutasi: MutationType.fromValue(row.jenisMutasi),
      tglPencatatan: row.tglPencatatan,
      hargaModal: row.hargaModal,
      catatan: row.catatan,
      sync: SyncMetadata(
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        createdBy: row.createdBy,
        syncStatus: SyncStatus.fromValue(row.syncStatus),
        deviceId: row.deviceId,
        operationId: row.operationId,
      ),
    );
  }
}
