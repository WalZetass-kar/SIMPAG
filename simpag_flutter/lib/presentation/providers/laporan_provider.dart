import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/laporan_repository.dart';
import '../../domain/entities/laporan_summary.dart';
import 'core_providers.dart';
import 'persediaan_provider.dart';
import 'transaksi_provider.dart';

final laporanRepositoryProvider = Provider<LaporanRepository>((ref) {
  return LaporanRepository(db: ref.watch(appDatabaseProvider));
});

final laporanRangeProvider = StateProvider<DateTimeRange>((ref) {
  final now = DateTime.now();
  return DateTimeRange(
    start: DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
    end: DateTime(now.year, now.month, now.day),
  );
});

final laporanSummaryProvider = FutureProvider<LaporanSummary>((ref) async {
  // Re-evaluate automatically when transactions or stock mutations change
  ref.watch(transaksiListProvider);
  ref.watch(mutasiListProvider);
  final range = ref.watch(laporanRangeProvider);
  return ref.read(laporanRepositoryProvider).getLaporanByRange(
        startDate: range.start,
        endDate: range.end,
      );
});
