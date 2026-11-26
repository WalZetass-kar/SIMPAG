import '../../core/constants/app_roles.dart';
import 'sync_metadata.dart';

class ProdukEntity {
  const ProdukEntity({
    required this.idProduk,
    required this.idKategori,
    required this.namaProduk,
    required this.hargaJual,
    required this.stokProduk,
    required this.statusProduk,
    required this.sync,
    this.namaKategori = '',
  });

  final String idProduk;
  final String idKategori;
  final String namaProduk;
  final int hargaJual;
  final int stokProduk;
  final ProductStatus statusProduk;
  final SyncMetadata sync;
  final String namaKategori;

  bool get isTersedia =>
      statusProduk == ProductStatus.tersedia && stokProduk > 0;

  ProdukEntity copyWith({
    String? idProduk,
    String? idKategori,
    String? namaProduk,
    int? hargaJual,
    int? stokProduk,
    ProductStatus? statusProduk,
    SyncMetadata? sync,
    String? namaKategori,
  }) {
    return ProdukEntity(
      idProduk: idProduk ?? this.idProduk,
      idKategori: idKategori ?? this.idKategori,
      namaProduk: namaProduk ?? this.namaProduk,
      hargaJual: hargaJual ?? this.hargaJual,
      stokProduk: stokProduk ?? this.stokProduk,
      statusProduk: statusProduk ?? this.statusProduk,
      sync: sync ?? this.sync,
      namaKategori: namaKategori ?? this.namaKategori,
    );
  }

  Map<String, dynamic> toFirestore({bool useServerTimestamp = true}) {
    return {
      'id_produk': idProduk,
      'id_kategori': idKategori,
      'nama_produk': namaProduk,
      'harga_jual': hargaJual,
      'stok_produk': stokProduk,
      'status_produk': statusProduk.value,
      ...sync.toFirestore(useServerTimestampForUpdate: useServerTimestamp),
    };
  }

  factory ProdukEntity.fromFirestore(Map<String, dynamic> data, String docId) {
    return ProdukEntity(
      idProduk: (data['id_produk'] as String?) ?? docId,
      idKategori: (data['id_kategori'] as String?) ?? '',
      namaProduk: (data['nama_produk'] as String?) ?? '',
      hargaJual: (data['harga_jual'] as num?)?.toInt() ?? 0,
      stokProduk: (data['stok_produk'] as num?)?.toInt() ?? 0,
      statusProduk: ProductStatus.fromValue((data['status_produk'] as String?) ?? 'tersedia'),
      sync: SyncMetadata.fromFirestore(data),
    );
  }
}
