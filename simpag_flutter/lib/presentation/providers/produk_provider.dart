import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/produk_repository.dart';
import '../../domain/entities/kategori_entity.dart';
import '../../domain/entities/produk_entity.dart';
import 'core_providers.dart';

final produkRepositoryProvider = Provider<ProdukRepository>((ref) {
  return ProdukRepository(
    db: ref.watch(appDatabaseProvider),
    sessionService: ref.watch(secureSessionServiceProvider),
    syncEngine: ref.watch(syncEngineProvider),
  );
});

final kategoriListProvider = StreamProvider<List<KategoriEntity>>((ref) {
  return ref.watch(produkRepositoryProvider).watchKategori();
});

final produkListProvider = StreamProvider<List<ProdukEntity>>((ref) {
  return ref.watch(produkRepositoryProvider).watchProduk();
});
