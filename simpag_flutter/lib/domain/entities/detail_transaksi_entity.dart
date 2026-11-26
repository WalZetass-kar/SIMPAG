import 'sync_metadata.dart';

class DetailTransaksiEntity {
  const DetailTransaksiEntity({
    required this.idDetail,
    required this.idTransaksi,
    required this.idProduk,
    required this.namaProdukSnapshot,
    required this.jumlahBeli,
    required this.hargaSatuan,
    required this.subtotal,
    required this.sync,
  });

  final String idDetail;
  final String idTransaksi;
  final String idProduk;
  final String namaProdukSnapshot;
  final int jumlahBeli;
  final int hargaSatuan;
  final int subtotal;
  final SyncMetadata sync;

  Map<String, dynamic> toFirestore({bool useServerTimestamp = true}) {
    return {
      'id_detail': idDetail,
      'id_transaksi': idTransaksi,
      'id_produk': idProduk,
      'nama_produk_snapshot': namaProdukSnapshot,
      'jumlah_beli': jumlahBeli,
      'harga_satuan': hargaSatuan,
      'subtotal': subtotal,
      ...sync.toFirestore(useServerTimestampForUpdate: useServerTimestamp),
    };
  }

  factory DetailTransaksiEntity.fromFirestore(
      Map<String, dynamic> data, String docId) {
    final qty = (data['jumlah_beli'] as num?)?.toInt() ?? 0;
    final price = (data['harga_satuan'] as num?)?.toInt() ?? 0;
    return DetailTransaksiEntity(
      idDetail: (data['id_detail'] as String?) ?? docId,
      idTransaksi: (data['id_transaksi'] as String?) ?? '',
      idProduk: (data['id_produk'] as String?) ?? '',
      namaProdukSnapshot: (data['nama_produk_snapshot'] as String?) ?? 'Produk',
      jumlahBeli: qty,
      hargaSatuan: price,
      subtotal: (data['subtotal'] as num?)?.toInt() ?? (qty * price),
      sync: SyncMetadata.fromFirestore(data),
    );
  }
}
