import 'dart:convert';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/network/connectivity_service.dart';
import '../local/app_database.dart';

class BackupResult {
  const BackupResult({
    required this.localFilePath,
    required this.uploadedToCloud,
    required this.recordCount,
  });

  final String localFilePath;
  final bool uploadedToCloud;
  final int recordCount;
}

class BackupService {
  BackupService({
    required AppDatabase db,
    required ConnectivityService connectivity,
    FirebaseStorage? storage,
  })  : _db = db,
        _connectivity = connectivity,
        _storage = storage;

  final AppDatabase _db;
  final ConnectivityService _connectivity;
  final FirebaseStorage? _storage;

  Future<BackupResult> createAndExportBackup({required String adminUid}) async {
    final pengguna = await _db.select(_db.penggunaTable).get();
    final kategori = await _db.select(_db.kategoriTable).get();
    final produk = await _db.select(_db.produkTable).get();
    final transaksi = await _db.select(_db.transaksiTable).get();
    final detail = await _db.select(_db.detailTransaksiTable).get();
    final persediaan = await _db.select(_db.persediaanBahanTable).get();
    final mutasi = await _db.select(_db.mutasiPersediaanTable).get();
    final audits = await _db.select(_db.auditLogTable).get();

    final now = DateTime.now();
    final snapshot = {
      'schema_version': 1,
      'exported_at': now.toIso8601String(),
      'exported_by': adminUid,
      'entities': {
        'pengguna': pengguna
            .map((e) => {
                  'id_pengguna': e.idPengguna,
                  'nama_pengguna': e.namaPengguna,
                  'username': e.username,
                  'email': e.email,
                  'peran': e.peran,
                  'status_akun': e.statusAkun,
                })
            .toList(),
        'kategori': kategori
            .map((e) => {
                  'id_kategori': e.idKategori,
                  'nama_kategori': e.namaKategori,
                  'keterangan': e.keterangan,
                })
            .toList(),
        'produk': produk
            .map((e) => {
                  'id_produk': e.idProduk,
                  'id_kategori': e.idKategori,
                  'nama_produk': e.namaProduk,
                  'harga_jual': e.hargaJual,
                  'stok_produk': e.stokProduk,
                  'status_produk': e.statusProduk,
                })
            .toList(),
        'transaksi': transaksi
            .map((e) => {
                  'id_transaksi': e.idTransaksi,
                  'id_pengguna': e.idPengguna,
                  'nama_kasir': e.namaKasir,
                  'tgl_waktu': e.tglWaktu.toIso8601String(),
                  'total_omset': e.totalOmset,
                  'metode_bayar': e.metodeBayar,
                  'jumlah_bayar': e.jumlahBayar,
                  'kembalian': e.kembalian,
                  'status_trx': e.statusTrx,
                  'alasan_batal': e.alasanBatal,
                })
            .toList(),
        'detail_transaksi': detail
            .map((e) => {
                  'id_detail': e.idDetail,
                  'id_transaksi': e.idTransaksi,
                  'id_produk': e.idProduk,
                  'nama_produk_snapshot': e.namaProdukSnapshot,
                  'jumlah_beli': e.jumlahBeli,
                  'harga_satuan': e.hargaSatuan,
                  'subtotal': e.subtotal,
                })
            .toList(),
        'persediaan_bahan': persediaan
            .map((e) => {
                  'id_bahan': e.idBahan,
                  'nama_bahan': e.namaBahan,
                  'jumlah': e.jumlah,
                  'satuan': e.satuan,
                  'stok_minimum': e.stokMinimum,
                  'harga_modal': e.hargaModal,
                })
            .toList(),
        'mutasi_persediaan': mutasi
            .map((e) => {
                  'id_mutasi': e.idMutasi,
                  'id_bahan': e.idBahan,
                  'nama_bahan': e.namaBahan,
                  'jumlah_mutasi': e.jumlahMutasi,
                  'jenis_mutasi': e.jenisMutasi,
                  'harga_modal': e.hargaModal,
                  'tgl_pencatatan': e.tglPencatatan.toIso8601String(),
                })
            .toList(),
        'audit_logs': audits
            .map((e) => {
                  'log_id': e.logId,
                  'aksi': e.aksi,
                  'entitas': e.entitas,
                  'entitas_id': e.entitasId,
                  'detail': e.detail,
                  'created_at': e.createdAt.toIso8601String(),
                })
            .toList(),
      },
    };

    final jsonString = const JsonEncoder.withIndent('  ').convert(snapshot);
    final dir = await getApplicationDocumentsDirectory();
    final filename = 'simpag_backup_${now.millisecondsSinceEpoch}.json';
    final filePath = p.join(dir.path, filename);
    final file = File(filePath);
    await file.writeAsString(jsonString, flush: true);

    bool uploaded = false;
    if (await _connectivity.isOnline() && _storage != null) {
      try {
        final ref = _storage.ref('backups/$adminUid/$filename');
        await ref.putFile(file);
        uploaded = true;
      } catch (_) {
        uploaded = false;
      }
    }

    await Share.shareXFiles(
      [XFile(filePath)],
      subject: 'Backup Basis Data SIMPAG',
    );

    final totalCount = pengguna.length +
        kategori.length +
        produk.length +
        transaksi.length +
        detail.length +
        persediaan.length;

    return BackupResult(
      localFilePath: filePath,
      uploadedToCloud: uploaded,
      recordCount: totalCount,
    );
  }
}
