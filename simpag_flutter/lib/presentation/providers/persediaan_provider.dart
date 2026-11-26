import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/persediaan_repository.dart';
import '../../domain/entities/persediaan_bahan_entity.dart';
import 'core_providers.dart';

final persediaanRepositoryProvider = Provider<PersediaanRepository>((ref) {
  return PersediaanRepository(
    db: ref.watch(appDatabaseProvider),
    sessionService: ref.watch(secureSessionServiceProvider),
    syncEngine: ref.watch(syncEngineProvider),
  );
});

final persediaanListProvider =
    StreamProvider<List<PersediaanBahanEntity>>((ref) {
  return ref.watch(persediaanRepositoryProvider).watchAllPersediaan();
});

final mutasiListProvider =
    StreamProvider<List<MutasiPersediaanEntity>>((ref) {
  return ref.watch(persediaanRepositoryProvider).watchAllMutasi();
});

final lowStockBahanProvider = Provider<List<PersediaanBahanEntity>>((ref) {
  final list = ref.watch(persediaanListProvider).valueOrNull ?? [];
  return list.where((b) => b.isMenipis).toList();
});
