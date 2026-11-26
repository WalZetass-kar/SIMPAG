import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/pengguna_repository.dart';
import '../../domain/entities/pengguna_entity.dart';
import 'core_providers.dart';

final penggunaRepositoryProvider = Provider<PenggunaRepository>((ref) {
  return PenggunaRepository(
    db: ref.watch(appDatabaseProvider),
    sessionService: ref.watch(secureSessionServiceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    syncEngine: ref.watch(syncEngineProvider),
  );
});

final penggunaListProvider = StreamProvider<List<PenggunaEntity>>((ref) {
  return ref.watch(penggunaRepositoryProvider).watchAllPengguna();
});
