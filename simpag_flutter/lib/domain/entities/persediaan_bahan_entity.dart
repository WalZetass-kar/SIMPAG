import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_roles.dart';
import 'sync_metadata.dart';

class PersediaanBahanEntity {
  const PersediaanBahanEntity({
    required this.idBahan,
    required this.idPengguna,
    required this.namaBahan,
    required this.jumlah,
    required this.satuan,
    required this.stokMinimum,
    required this.jenisMutasi,
    required this.tglPencatatan,
    required this.hargaModal,
    required this.sync,
  });

  final String idBahan;
  final String idPengguna;
  final String namaBahan;
  final double jumlah;
  final String satuan;
  final double stokMinimum;
  final MutationType jenisMutasi;
  final DateTime tglPencatatan;
  final int hargaModal;
  final SyncMetadata sync;

  bool get isMenipis => jumlah <= stokMinimum;

  PersediaanBahanEntity copyWith({
    String? idBahan,
    String? idPengguna,
    String? namaBahan,
    double? jumlah,
    String? satuan,
    double? stokMinimum,
    MutationType? jenisMutasi,
    DateTime? tglPencatatan,
    int? hargaModal,
    SyncMetadata? sync,
  }) {
    return PersediaanBahanEntity(
      idBahan: idBahan ?? this.idBahan,
      idPengguna: idPengguna ?? this.idPengguna,
      namaBahan: namaBahan ?? this.namaBahan,
      jumlah: jumlah ?? this.jumlah,
      satuan: satuan ?? this.satuan,
      stokMinimum: stokMinimum ?? this.stokMinimum,
      jenisMutasi: jenisMutasi ?? this.jenisMutasi,
      tglPencatatan: tglPencatatan ?? this.tglPencatatan,
      hargaModal: hargaModal ?? this.hargaModal,
      sync: sync ?? this.sync,
    );
  }

  Map<String, dynamic> toFirestore({bool useServerTimestamp = true}) {
    return {
      'id_bahan': idBahan,
      'id_pengguna': idPengguna,
      'nama_bahan': namaBahan,
      'jumlah': jumlah,
      'satuan': satuan,
      'stok_minimum': stokMinimum,
      'jenis_mutasi': jenisMutasi.value,
      'tgl_pencatatan': Timestamp.fromDate(tglPencatatan),
      'harga_modal': hargaModal,
      ...sync.toFirestore(useServerTimestampForUpdate: useServerTimestamp),
    };
  }

  factory PersediaanBahanEntity.fromFirestore(
      Map<String, dynamic> data, String docId) {
    return PersediaanBahanEntity(
      idBahan: (data['id_bahan'] as String?) ?? docId,
      idPengguna: (data['id_pengguna'] as String?) ?? '',
      namaBahan: (data['nama_bahan'] as String?) ?? '',
      jumlah: (data['jumlah'] as num?)?.toDouble() ?? 0.0,
      satuan: (data['satuan'] as String?) ?? 'kg',
      stokMinimum: (data['stok_minimum'] as num?)?.toDouble() ?? 5.0,
      jenisMutasi: MutationType.fromValue((data['jenis_mutasi'] as String?) ?? 'master'),
      tglPencatatan: SyncMetadata.parseTimestamp(data['tgl_pencatatan']),
      hargaModal: (data['harga_modal'] as num?)?.toInt() ?? 0,
      sync: SyncMetadata.fromFirestore(data),
    );
  }
}

class MutasiPersediaanEntity {
  const MutasiPersediaanEntity({
    required this.idMutasi,
    required this.idBahan,
    required this.idPengguna,
    required this.namaPengguna,
    required this.namaBahan,
    required this.jumlahMutasi,
    required this.saldoSebelum,
    required this.saldoSesudah,
    required this.satuan,
    required this.jenisMutasi,
    required this.tglPencatatan,
    required this.hargaModal,
    required this.catatan,
    required this.sync,
  });

  final String idMutasi;
  final String idBahan;
  final String idPengguna;
  final String namaPengguna;
  final String namaBahan;
  final double jumlahMutasi;
  final double saldoSebelum;
  final double saldoSesudah;
  final String satuan;
  final MutationType jenisMutasi;
  final DateTime tglPencatatan;
  final int hargaModal;
  final String catatan;
  final SyncMetadata sync;

  Map<String, dynamic> toFirestore({bool useServerTimestamp = true}) {
    return {
      'id_mutasi': idMutasi,
      'id_bahan': idBahan,
      'id_pengguna': idPengguna,
      'nama_pengguna': namaPengguna,
      'nama_bahan': namaBahan,
      'jumlah_mutasi': jumlahMutasi,
      'saldo_sebelum': saldoSebelum,
      'saldo_sesudah': saldoSesudah,
      'satuan': satuan,
      'jenis_mutasi': jenisMutasi.value,
      'tgl_pencatatan': Timestamp.fromDate(tglPencatatan),
      'harga_modal': hargaModal,
      'catatan': catatan,
      ...sync.toFirestore(useServerTimestampForUpdate: useServerTimestamp),
    };
  }

  factory MutasiPersediaanEntity.fromFirestore(
      Map<String, dynamic> data, String docId) {
    return MutasiPersediaanEntity(
      idMutasi: (data['id_mutasi'] as String?) ?? docId,
      idBahan: (data['id_bahan'] as String?) ?? '',
      idPengguna: (data['id_pengguna'] as String?) ?? '',
      namaPengguna: (data['nama_pengguna'] as String?) ?? '-',
      namaBahan: (data['nama_bahan'] as String?) ?? '',
      jumlahMutasi: (data['jumlah_mutasi'] as num?)?.toDouble() ?? 0.0,
      saldoSebelum: (data['saldo_sebelum'] as num?)?.toDouble() ?? 0.0,
      saldoSesudah: (data['saldo_sesudah'] as num?)?.toDouble() ?? 0.0,
      satuan: (data['satuan'] as String?) ?? 'kg',
      jenisMutasi: MutationType.fromValue((data['jenis_mutasi'] as String?) ?? 'stok_masuk'),
      tglPencatatan: SyncMetadata.parseTimestamp(data['tgl_pencatatan']),
      hargaModal: (data['harga_modal'] as num?)?.toInt() ?? 0,
      catatan: (data['catatan'] as String?) ?? '',
      sync: SyncMetadata.fromFirestore(data),
    );
  }
}
