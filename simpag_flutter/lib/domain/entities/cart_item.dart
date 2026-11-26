import 'produk_entity.dart';

class CartItem {
  const CartItem({
    required this.produk,
    required this.quantity,
  });

  final ProdukEntity produk;
  final int quantity;

  /// BR-02: subtotal = jumlah_beli * harga_satuan (integer arithmetic, no rounding error)
  int get subtotal => quantity * produk.hargaJual;

  CartItem copyWith({
    ProdukEntity? produk,
    int? quantity,
  }) {
    return CartItem(
      produk: produk ?? this.produk,
      quantity: quantity ?? this.quantity,
    );
  }
}
