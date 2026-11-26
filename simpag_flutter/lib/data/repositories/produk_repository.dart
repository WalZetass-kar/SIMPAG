import 'dart:convert';
import 'package:drift/drift.dart';

import '../../core/constants/app_roles.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/id_generator.dart';
import '../../domain/entities/kategori_entity.dart';
import '../../domain/entities/produk_entity.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../services/secure_session_service.dart';
import '../sync/sync_engine.dart';

class ProdukRepository {
  ProdukRepository({
    required AppDatabase db,
    required SecureSessionService sessionService,
    required SyncEngine syncEngine,
  })  : _db = db,
        _sessionService = sessionService,
        _syncEngine = syncEngine;

  final AppDatabase _db;
  final SecureSessionService _sessionService;
  final SyncEngine _syncEngine;

  Stream<List<KategoriEntity>> watchKategori() => _db.watchAllKategori();
  Stream<List<ProdukEntity>> watchProduk() => _db.watchAllProduk();

  Future<void> saveKategori({
    String? idKategori,
    required String namaKategori,
    required String keterangan,
    required String actorUid,
  }) async {
    final trimmedName = namaKategori.trim();
    if (trimmedName.length < 2) {
      throw BusinessRuleException('Nama kategori minimal 2 karakter.');
    }

    final id = idKategori ?? IdGenerator.newUuid();
    final opId = IdGenerator.newOperationId();
    final deviceId = await _sessionService.getOrCreateDeviceId();
    final now = DateTime.now();

    final existing = await (_db.select(_db.kategoriTable)
          ..where((t) => t.idKategori.equals(id)))
        .getSingleOrNull();

    final createdAt = existing?.createdAt ?? now;
    final createdBy = existing?.createdBy ?? actorUid;

    final entity = KategoriEntity(
      idKategori: id,
      namaKategori: trimmedName,
      keterangan: keterangan.trim(),
      sync: SyncMetadata(
        createdAt: createdAt,
        updatedAt: now,
        createdBy: createdBy,
        syncStatus: SyncStatus.pending,
        deviceId: deviceId,
        operationId: opId,
      ),
    );

    await _db.transaction(() async {
      await _db.into(_db.kategoriTable).insertOnConflictUpdate(
            KategoriTableCompanion.insert(
              idKategori: id,
              namaKategori: entity.namaKategori,
              keterangan: Value(entity.keterangan),
              createdAt: createdAt,
              updatedAt: now,
              createdBy: createdBy,
              syncStatus: SyncStatus.pending.value,
              deviceId: deviceId,
              operationId: opId,
            ),
          );

      await _db.into(_db.syncQueueTable).insert(
            SyncQueueTableCompanion.insert(
              operationId: opId,
              entityType: 'kategori',
              entityId: id,
              action: 'upsert_kategori',
              payloadJson: jsonEncode({
                'id_kategori': id,
                'nama_kategori': entity.namaKategori,
                'keterangan': entity.keterangan,
                'createdAt': createdAt.millisecondsSinceEpoch,
                'createdBy': createdBy,
                'deviceId': deviceId,
                'operationId': opId,
              }),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    await _syncEngine.syncNow();
  }

  Future<void> deleteKategori(String idKategori) async {
    final products = await (_db.select(_db.produkTable)
          ..where((t) => t.idKategori.equals(idKategori)))
        .get();
    if (products.isNotEmpty) {
      throw BusinessRuleException(
        'Kategori tidak dapat dihapus karena masih digunakan oleh ${products.length} produk.',
      );
    }

    final opId = IdGenerator.newOperationId();
    final now = DateTime.now();

    await _db.transaction(() async {
      await (_db.delete(_db.kategoriTable)
            ..where((t) => t.idKategori.equals(idKategori)))
          .go();
      await _db.into(_db.syncQueueTable).insert(
            SyncQueueTableCompanion.insert(
              operationId: opId,
              entityType: 'kategori',
              entityId: idKategori,
              action: 'delete_kategori',
              payloadJson: jsonEncode({'id_kategori': idKategori}),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    await _syncEngine.syncNow();
  }

  Future<void> saveProduk({
    String? idProduk,
    required String idKategori,
    required String namaProduk,
    required int hargaJual,
    required int stokProduk,
    required ProductStatus statusProduk,
    required String actorUid,
  }) async {
    final trimmedName = namaProduk.trim();
    if (trimmedName.length < 2) {
      throw BusinessRuleException('Nama produk minimal 2 karakter.');
    }
    if (idKategori.isEmpty) {
      throw BusinessRuleException('Kategori produk wajib dipilih.');
    }
    if (hargaJual <= 0) {
      throw BusinessRuleException('Harga jual harus lebih besar dari Rp 0.');
    }
    // BR-04: Stok produk tidak boleh negatif (< 0)
    if (stokProduk < 0) {
      throw BusinessRuleException('Stok produk tidak boleh bernilai negatif.');
    }

    final id = idProduk ?? IdGenerator.newUuid();
    final opId = IdGenerator.newOperationId();
    final deviceId = await _sessionService.getOrCreateDeviceId();
    final now = DateTime.now();

    final existing = await (_db.select(_db.produkTable)
          ..where((t) => t.idProduk.equals(id)))
        .getSingleOrNull();

    final createdAt = existing?.createdAt ?? now;
    final createdBy = existing?.createdBy ?? actorUid;
    final resolvedStatus = stokProduk == 0 && statusProduk == ProductStatus.tersedia
        ? ProductStatus.habis
        : statusProduk;

    await _db.transaction(() async {
      await _db.into(_db.produkTable).insertOnConflictUpdate(
            ProdukTableCompanion.insert(
              idProduk: id,
              idKategori: idKategori,
              namaProduk: trimmedName,
              hargaJual: hargaJual,
              stokProduk: stokProduk,
              statusProduk: resolvedStatus.value,
              createdAt: createdAt,
              updatedAt: now,
              createdBy: createdBy,
              syncStatus: SyncStatus.pending.value,
              deviceId: deviceId,
              operationId: opId,
            ),
          );

      await _db.into(_db.syncQueueTable).insert(
            SyncQueueTableCompanion.insert(
              operationId: opId,
              entityType: 'produk',
              entityId: id,
              action: 'upsert_produk',
              payloadJson: jsonEncode({
                'id_produk': id,
                'id_kategori': idKategori,
                'nama_produk': trimmedName,
                'harga_jual': hargaJual,
                'stok_produk': stokProduk,
                'status_produk': resolvedStatus.value,
                'createdAt': createdAt.millisecondsSinceEpoch,
                'createdBy': createdBy,
                'deviceId': deviceId,
                'operationId': opId,
              }),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    await _syncEngine.syncNow();
  }

  Future<void> deleteProduk(String idProduk) async {
    final usedInTrx = await (_db.select(_db.detailTransaksiTable)
          ..where((t) => t.idProduk.equals(idProduk))
          ..limit(1))
        .get();
    if (usedInTrx.isNotEmpty) {
      throw BusinessRuleException(
        'Produk sudah memiliki riwayat transaksi. Ubah statusnya menjadi Nonaktif alih-alih menghapus.',
      );
    }

    final opId = IdGenerator.newOperationId();
    final now = DateTime.now();

    await _db.transaction(() async {
      await (_db.delete(_db.produkTable)
            ..where((t) => t.idProduk.equals(idProduk)))
          .go();
      await _db.into(_db.syncQueueTable).insert(
            SyncQueueTableCompanion.insert(
              operationId: opId,
              entityType: 'produk',
              entityId: idProduk,
              action: 'delete_produk',
              payloadJson: jsonEncode({'id_produk': idProduk}),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    await _syncEngine.syncNow();
  }
}
