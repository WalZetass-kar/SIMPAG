import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_roles.dart';
import '../../core/errors/app_exception.dart';
import '../../domain/entities/cart_item.dart';
import '../../domain/entities/produk_entity.dart';
import '../../domain/entities/transaksi_entity.dart';
import 'auth_provider.dart';
import 'produk_provider.dart';
import 'transaksi_provider.dart';

final kasirSearchProvider = StateProvider<String>((ref) => '');
final kasirCategoryFilterProvider = StateProvider<String?>((ref) => null);

final filteredKasirProdukProvider = Provider<AsyncValue<List<ProdukEntity>>>((ref) {
  final produkAsync = ref.watch(produkListProvider);
  final query = ref.watch(kasirSearchProvider).trim().toLowerCase();
  final selectedCategory = ref.watch(kasirCategoryFilterProvider);

  return produkAsync.whenData((list) {
    return list.where((p) {
      if (p.statusProduk == ProductStatus.nonaktif) return false;
      if (selectedCategory != null && p.idKategori != selectedCategory) {
        return false;
      }
      if (query.isNotEmpty &&
          !p.namaProduk.toLowerCase().contains(query) &&
          !p.namaKategori.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
  });
});

class CartNotifier extends Notifier<List<CartItem>> {
  @override
  List<CartItem> build() => [];

  void addProduct(ProdukEntity produk) {
    if (!produk.isTersedia) {
      throw BusinessRuleException('${produk.namaProduk} sedang habis / tidak tersedia.');
    }
    final idx = state.indexWhere((e) => e.produk.idProduk == produk.idProduk);
    if (idx == -1) {
      state = [...state, CartItem(produk: produk, quantity: 1)];
    } else {
      final current = state[idx];
      if (current.quantity + 1 > produk.stokProduk) {
        throw BusinessRuleException(
          'Stok ${produk.namaProduk} tersisa ${produk.stokProduk}.',
        );
      }
      final updated = [...state];
      updated[idx] = current.copyWith(quantity: current.quantity + 1);
      state = updated;
    }
  }

  void increment(String idProduk) {
    final idx = state.indexWhere((e) => e.produk.idProduk == idProduk);
    if (idx == -1) return;
    final current = state[idx];
    if (current.quantity + 1 > current.produk.stokProduk) {
      throw BusinessRuleException(
        'Stok ${current.produk.namaProduk} maksimal ${current.produk.stokProduk}.',
      );
    }
    final updated = [...state];
    updated[idx] = current.copyWith(quantity: current.quantity + 1);
    state = updated;
  }

  void decrement(String idProduk) {
    final idx = state.indexWhere((e) => e.produk.idProduk == idProduk);
    if (idx == -1) return;
    final current = state[idx];
    if (current.quantity <= 1) {
      removeProduct(idProduk);
      return;
    }
    final updated = [...state];
    updated[idx] = current.copyWith(quantity: current.quantity - 1);
    state = updated;
  }

  void removeProduct(String idProduk) {
    state = state.where((e) => e.produk.idProduk != idProduk).toList();
  }

  void clear() {
    state = [];
  }
}

final cartProvider = NotifierProvider<CartNotifier, List<CartItem>>(
  CartNotifier.new,
);

final cartTotalOmsetProvider = Provider<int>((ref) {
  final cart = ref.watch(cartProvider);
  return cart.fold<int>(0, (sum, item) => sum + item.subtotal);
});

final cartTotalQtyProvider = Provider<int>((ref) {
  final cart = ref.watch(cartProvider);
  return cart.fold<int>(0, (sum, item) => sum + item.quantity);
});

class CheckoutController extends AutoDisposeAsyncNotifier<TransaksiEntity?> {
  @override
  Future<TransaksiEntity?> build() async => null;

  Future<TransaksiEntity> submitPayment({
    required PaymentMethod metodeBayar,
    required int jumlahBayar,
  }) async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) {
      throw AuthException('Sesi pengguna tidak aktif.');
    }
    final items = ref.read(cartProvider);

    state = const AsyncValue.loading();
    try {
      final trx = await ref.read(transaksiRepositoryProvider).createTransaction(
            items: items,
            metodeBayar: metodeBayar,
            jumlahBayar: jumlahBayar,
            actorUid: user.idPengguna,
            actorName: user.namaPengguna,
          );
      ref.read(cartProvider.notifier).clear();
      state = AsyncValue.data(trx);
      return trx;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

final checkoutControllerProvider =
    AutoDisposeAsyncNotifierProvider<CheckoutController, TransaksiEntity?>(
  CheckoutController.new,
);
