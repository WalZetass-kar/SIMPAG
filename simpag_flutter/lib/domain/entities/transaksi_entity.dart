import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_roles.dart';
import 'detail_transaksi_entity.dart';
import 'sync_metadata.dart';

class TransaksiEntity {
  const TransaksiEntity({
    required this.idTransaksi,
    required this.idPengguna,
    required this.namaKasir,
    required this.tglWaktu,
    required this.totalOmset,
    required this.metodeBayar,
    required this.jumlahBayar,
    required this.kembalian,
    required this.statusTrx,
    required this.sync,
    this.alasanBatal,
    this.dibatalkanOleh,
    this.dibatalkanPada,
    this.details = const [],
  });

  final String idTransaksi;
  final String idPengguna;
  final String namaKasir;
  final DateTime tglWaktu;
  final int totalOmset;
  final PaymentMethod metodeBayar;
  final int jumlahBayar;
  final int kembalian;
  final TransactionStatus statusTrx;
  final String? alasanBatal;
  final String? dibatalkanOleh;
  final DateTime? dibatalkanPada;
  final SyncMetadata sync;
  final List<DetailTransaksiEntity> details;

  bool get isLunas => statusTrx == TransactionStatus.lunas;
  bool get isBatal => statusTrx == TransactionStatus.batal;

  TransaksiEntity copyWith({
    String? idTransaksi,
    String? idPengguna,
    String? namaKasir,
    DateTime? tglWaktu,
    int? totalOmset,
    PaymentMethod? metodeBayar,
    int? jumlahBayar,
    int? kembalian,
    TransactionStatus? statusTrx,
    String? alasanBatal,
    String? dibatalkanOleh,
    DateTime? dibatalkanPada,
    SyncMetadata? sync,
    List<DetailTransaksiEntity>? details,
  }) {
    return TransaksiEntity(
      idTransaksi: idTransaksi ?? this.idTransaksi,
      idPengguna: idPengguna ?? this.idPengguna,
      namaKasir: namaKasir ?? this.namaKasir,
      tglWaktu: tglWaktu ?? this.tglWaktu,
      totalOmset: totalOmset ?? this.totalOmset,
      metodeBayar: metodeBayar ?? this.metodeBayar,
      jumlahBayar: jumlahBayar ?? this.jumlahBayar,
      kembalian: kembalian ?? this.kembalian,
      statusTrx: statusTrx ?? this.statusTrx,
      alasanBatal: alasanBatal ?? this.alasanBatal,
      dibatalkanOleh: dibatalkanOleh ?? this.dibatalkanOleh,
      dibatalkanPada: dibatalkanPada ?? this.dibatalkanPada,
      sync: sync ?? this.sync,
      details: details ?? this.details,
    );
  }

  Map<String, dynamic> toFirestore({bool useServerTimestamp = true}) {
    return {
      'id_transaksi': idTransaksi,
      'id_pengguna': idPengguna,
      'nama_kasir': namaKasir,
      'tgl_waktu': Timestamp.fromDate(tglWaktu),
      'total_omset': totalOmset,
      'metode_bayar': metodeBayar.value,
      'jumlah_bayar': jumlahBayar,
      'kembalian': kembalian,
      'status_trx': statusTrx.value,
      if (alasanBatal != null) 'alasan_batal': alasanBatal,
      if (dibatalkanOleh != null) 'dibatalkan_oleh': dibatalkanOleh,
      if (dibatalkanPada != null)
        'dibatalkan_pada': Timestamp.fromDate(dibatalkanPada!),
      ...sync.toFirestore(useServerTimestampForUpdate: useServerTimestamp),
    };
  }

  factory TransaksiEntity.fromFirestore(Map<String, dynamic> data, String docId) {
    return TransaksiEntity(
      idTransaksi: (data['id_transaksi'] as String?) ?? docId,
      idPengguna: (data['id_pengguna'] as String?) ?? '',
      namaKasir: (data['nama_kasir'] as String?) ?? '-',
      tglWaktu: SyncMetadata.parseTimestamp(data['tgl_waktu']),
      totalOmset: (data['total_omset'] as num?)?.toInt() ?? 0,
      metodeBayar: PaymentMethod.fromValue((data['metode_bayar'] as String?) ?? 'tunai'),
      jumlahBayar: (data['jumlah_bayar'] as num?)?.toInt() ?? 0,
      kembalian: (data['kembalian'] as num?)?.toInt() ?? 0,
      statusTrx: TransactionStatus.fromValue((data['status_trx'] as String?) ?? 'lunas'),
      alasanBatal: data['alasan_batal'] as String?,
      dibatalkanOleh: data['dibatalkan_oleh'] as String?,
      dibatalkanPada: data['dibatalkan_pada'] != null
          ? SyncMetadata.parseTimestamp(data['dibatalkan_pada'])
          : null,
      sync: SyncMetadata.fromFirestore(data),
    );
  }
}
