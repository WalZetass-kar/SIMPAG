import 'sync_metadata.dart';

class KategoriEntity {
  const KategoriEntity({
    required this.idKategori,
    required this.namaKategori,
    required this.keterangan,
    required this.sync,
  });

  final String idKategori;
  final String namaKategori;
  final String keterangan;
  final SyncMetadata sync;

  KategoriEntity copyWith({
    String? idKategori,
    String? namaKategori,
    String? keterangan,
    SyncMetadata? sync,
  }) {
    return KategoriEntity(
      idKategori: idKategori ?? this.idKategori,
      namaKategori: namaKategori ?? this.namaKategori,
      keterangan: keterangan ?? this.keterangan,
      sync: sync ?? this.sync,
    );
  }

  Map<String, dynamic> toFirestore({bool useServerTimestamp = true}) {
    return {
      'id_kategori': idKategori,
      'nama_kategori': namaKategori,
      'keterangan': keterangan,
      ...sync.toFirestore(useServerTimestampForUpdate: useServerTimestamp),
    };
  }

  factory KategoriEntity.fromFirestore(Map<String, dynamic> data, String docId) {
    return KategoriEntity(
      idKategori: (data['id_kategori'] as String?) ?? docId,
      namaKategori: (data['nama_kategori'] as String?) ?? '',
      keterangan: (data['keterangan'] as String?) ?? '',
      sync: SyncMetadata.fromFirestore(data),
    );
  }
}
