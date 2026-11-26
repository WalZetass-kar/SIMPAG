import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/transaksi_repository.dart';
import '../../domain/entities/transaksi_entity.dart';
import 'core_providers.dart';

final transaksiRepositoryProvider = Provider<TransaksiRepository>((ref) {
  return TransaksiRepository(
    db: ref.watch(appDatabaseProvider),
    sessionService: ref.watch(secureSessionServiceProvider),
    syncEngine: ref.watch(syncEngineProvider),
  );
});

final transaksiListProvider = StreamProvider<List<TransaksiEntity>>((ref) {
  return ref.watch(transaksiRepositoryProvider).watchAllTransaksi();
});

final transaksiDetailProvider =
    FutureProvider.family<TransaksiEntity?, String>((ref, idTransaksi) {
  return ref.watch(transaksiRepositoryProvider).getById(idTransaksi);
});
