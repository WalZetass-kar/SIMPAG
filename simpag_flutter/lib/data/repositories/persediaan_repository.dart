import 'dart:convert';
import 'package:drift/drift.dart';

import '../../core/constants/app_roles.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/id_generator.dart';
import '../../domain/entities/persediaan_bahan_entity.dart';
import '../local/app_database.dart';
import '../services/secure_session_service.dart';
import '../sync/sync_engine.dart';

class PersediaanRepository {
  PersediaanRepository({
    required AppDatabase db,
    required SecureSessionService sessionService,
    required SyncEngine syncEngine,
  })  : _db = db,
        _sessionService = sessionService,
        _syncEngine = syncEngine;

  final AppDatabase _db;
  final SecureSessionService _sessionService;
  final SyncEngine _syncEngine;

  Stream<List<PersediaanBahanEntity>> watchAllPersediaan() =>
      _db.watchAllPersediaan();

  Stream<List<MutasiPersediaanEntity>> watchAllMutasi({String? idBahan}) =>
      _db.watchAllMutasi(idBahan: idBahan);

  /// Creates or updates ingredient master metadata (nama, satuan, stokMinimum).
  Future<void> saveBahanMaster({
    String? idBahan,
    required String namaBahan,
    required String satuan,
    required double stokMinimum,
    double initialJumlah = 0.0,
    int initialHargaModal = 0,
    required String actorUid,
    required String actorName,
  }) async {
    final trimmedName = namaBahan.trim();
    final trimmedSatuan = satuan.trim();
    if (trimmedName.length < 2) {
      throw BusinessRuleException('Nama bahan baku minimal 2 karakter.');
    }
    if (trimmedSatuan.isEmpty) {
      throw BusinessRuleException('Satuan bahan baku wajib diisi.');
    }
    if (stokMinimum < 0 || initialJumlah < 0) {
      throw BusinessRuleException('Stok bahan tidak boleh bernilai negatif.');
    }
    if (idBahan == null && initialJumlah > 0 && initialHargaModal <= 0) {
      throw BusinessRuleException(
        'Penambahan stok awal wajib mencatat nominal biaya modal (> Rp 0).',
      );
    }

    final now = DateTime.now();
    final id = idBahan ?? IdGenerator.newUuid();
    final opId = IdGenerator.newOperationId();
    final deviceId = await _sessionService.getOrCreateDeviceId();

    final existing = await (_db.select(_db.persediaanBahanTable)
          ..where((t) => t.idBahan.equals(id)))
        .getSingleOrNull();

    if (existing != null) {
      await _db.transaction(() async {
        await (_db.update(_db.persediaanBahanTable)
              ..where((t) => t.idBahan.equals(id)))
            .write(
          PersediaanBahanTableCompanion(
            namaBahan: Value(trimmedName),
            satuan: Value(trimmedSatuan),
            stokMinimum: Value(stokMinimum),
            updatedAt: Value(now),
            syncStatus: Value(SyncStatus.pending.value),
            operationId: Value(opId),
          ),
        );

        await _db.into(_db.syncQueueTable).insert(
              SyncQueueTableCompanion.insert(
                operationId: opId,
                entityType: 'persediaan',
                entityId: id,
                action: 'upsert_persediaan',
                payloadJson: jsonEncode({
                  'id_bahan': id,
                  'id_pengguna': existing.idPengguna,
                  'nama_bahan': trimmedName,
                  'jumlah': existing.jumlah,
                  'satuan': trimmedSatuan,
                  'stok_minimum': stokMinimum,
                  'jenis_mutasi': existing.jenisMutasi,
                  'tgl_pencatatan': existing.tglPencatatan.millisecondsSinceEpoch,
                  'harga_modal': existing.hargaModal,
                  'createdBy': existing.createdBy,
                  'deviceId': deviceId,
                  'operationId': opId,
                }),
                createdAt: now,
                updatedAt: now,
              ),
            );
      });
      await _syncEngine.syncNow();
      return;
    }

    // Creating a new ingredient
    final mutasiId = IdGenerator.newUuid();
    await _db.transaction(() async {
      await _db.into(_db.persediaanBahanTable).insert(
            PersediaanBahanTableCompanion.insert(
              idBahan: id,
              idPengguna: actorUid,
              namaBahan: trimmedName,
              jumlah: initialJumlah,
              satuan: trimmedSatuan,
              stokMinimum: Value(stokMinimum),
              jenisMutasi: initialJumlah > 0
                  ? MutationType.stokMasuk.value
                  : MutationType.master.value,
              tglPencatatan: now,
              hargaModal: initialHargaModal,
              createdAt: now,
              updatedAt: now,
              createdBy: actorUid,
              syncStatus: SyncStatus.pending.value,
              deviceId: deviceId,
              operationId: opId,
            ),
          );

      if (initialJumlah > 0) {
        await _db.into(_db.mutasiPersediaanTable).insert(
              MutasiPersediaanTableCompanion.insert(
                idMutasi: mutasiId,
                idBahan: id,
                idPengguna: actorUid,
                namaPengguna: actorName,
                namaBahan: trimmedName,
                jumlahMutasi: initialJumlah,
                saldoSebelum: 0,
                saldoSesudah: initialJumlah,
                satuan: trimmedSatuan,
                jenisMutasi: MutationType.stokMasuk.value,
                tglPencatatan: now,
                hargaModal: initialHargaModal,
                catatan: const Value('Stok awal bahan baku'),
                createdAt: now,
                updatedAt: now,
                createdBy: actorUid,
                syncStatus: SyncStatus.pending.value,
                deviceId: deviceId,
                operationId: opId,
              ),
            );
        await _db.into(_db.syncQueueTable).insert(
              SyncQueueTableCompanion.insert(
                operationId: opId,
                entityType: 'mutasi',
                entityId: mutasiId,
                action: 'stock_mutation',
                payloadJson: jsonEncode({
                  'id_mutasi': mutasiId,
                  'id_bahan': id,
                  'id_pengguna': actorUid,
                  'nama_pengguna': actorName,
                  'nama_bahan': trimmedName,
                  'jumlah_mutasi': initialJumlah,
                  'saldo_sebelum': 0.0,
                  'saldo_sesudah': initialJumlah,
                  'satuan': trimmedSatuan,
                  'stok_minimum': stokMinimum,
                  'jenis_mutasi': MutationType.stokMasuk.value,
                  'tgl_pencatatan_epoch': now.millisecondsSinceEpoch,
                  'harga_modal': initialHargaModal,
                  'catatan': 'Stok awal bahan baku',
                  'created_at_epoch': now.millisecondsSinceEpoch,
                  'createdBy': actorUid,
                  'deviceId': deviceId,
                  'operationId': opId,
                }),
                createdAt: now,
                updatedAt: now,
              ),
            );
      } else {
        await _db.into(_db.syncQueueTable).insert(
              SyncQueueTableCompanion.insert(
                operationId: opId,
                entityType: 'persediaan',
                entityId: id,
                action: 'upsert_persediaan',
                payloadJson: jsonEncode({
                  'id_bahan': id,
                  'id_pengguna': actorUid,
                  'nama_bahan': trimmedName,
                  'jumlah': 0.0,
                  'satuan': trimmedSatuan,
                  'stok_minimum': stokMinimum,
                  'jenis_mutasi': MutationType.master.value,
                  'tgl_pencatatan': now.millisecondsSinceEpoch,
                  'harga_modal': 0,
                  'createdAt': now.millisecondsSinceEpoch,
                  'createdBy': actorUid,
                  'deviceId': deviceId,
                  'operationId': opId,
                }),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
    });

    await _syncEngine.syncNow();
  }

  /// Records traceable stock-in (wajib harga_modal > 0 per BR-03) or usage (tidak boleh < 0 per BR-04).
  Future<void> recordMutation({
    required String idBahan,
    required MutationType jenisMutasi,
    required double jumlahMutasi,
    required int hargaModal,
    required String catatan,
    required String actorUid,
    required String actorName,
  }) async {
    if (jumlahMutasi <= 0) {
      throw BusinessRuleException('Jumlah mutasi harus lebih besar dari 0.');
    }
    if (jenisMutasi == MutationType.stokMasuk && hargaModal <= 0) {
      throw BusinessRuleException(
        'Pembelian / stok masuk wajib mencatat biaya modal (> Rp 0).',
      );
    }

    final existing = await (_db.select(_db.persediaanBahanTable)
          ..where((t) => t.idBahan.equals(idBahan)))
        .getSingleOrNull();
    if (existing == null) {
      throw BusinessRuleException('Data bahan baku tidak ditemukan.');
    }

    final saldoSebelum = existing.jumlah;
    late final double saldoSesudah;

    if (jenisMutasi == MutationType.stokMasuk) {
      saldoSesudah = saldoSebelum + jumlahMutasi;
    } else if (jenisMutasi == MutationType.pemakaian) {
      saldoSesudah = saldoSebelum - jumlahMutasi;
      if (saldoSesudah < 0) {
        throw BusinessRuleException(
          'Pemakaian melebihi saldo stok (${saldoSebelum} ${existing.satuan}). Stok tidak boleh negatif.',
        );
      }
    } else {
      throw BusinessRuleException('Jenis mutasi tidak valid.');
    }

    final now = DateTime.now();
    final mutasiId = IdGenerator.newUuid();
    final opId = IdGenerator.newOperationId();
    final deviceId = await _sessionService.getOrCreateDeviceId();

    await _db.transaction(() async {
      await (_db.update(_db.persediaanBahanTable)
            ..where((t) => t.idBahan.equals(idBahan)))
          .write(
        PersediaanBahanTableCompanion(
          jumlah: Value(saldoSesudah),
          jenisMutasi: Value(jenisMutasi.value),
          tglPencatatan: Value(now),
          hargaModal: Value(jenisMutasi == MutationType.stokMasuk
              ? hargaModal
              : existing.hargaModal),
          updatedAt: Value(now),
          syncStatus: Value(SyncStatus.pending.value),
          operationId: Value(opId),
        ),
      );

      await _db.into(_db.mutasiPersediaanTable).insert(
            MutasiPersediaanTableCompanion.insert(
              idMutasi: mutasiId,
              idBahan: idBahan,
              idPengguna: actorUid,
              namaPengguna: actorName,
              namaBahan: existing.namaBahan,
              jumlahMutasi: jumlahMutasi,
              saldoSebelum: saldoSebelum,
              saldoSesudah: saldoSesudah,
              satuan: existing.satuan,
              jenisMutasi: jenisMutasi.value,
              tglPencatatan: now,
              hargaModal:
                  jenisMutasi == MutationType.stokMasuk ? hargaModal : 0,
              catatan: Value(catatan.trim()),
              createdAt: now,
              updatedAt: now,
              createdBy: actorUid,
              syncStatus: SyncStatus.pending.value,
              deviceId: deviceId,
              operationId: opId,
            ),
          );

      await _db.into(_db.syncQueueTable).insert(
            SyncQueueTableCompanion.insert(
              operationId: opId,
              entityType: 'mutasi',
              entityId: mutasiId,
              action: 'stock_mutation',
              payloadJson: jsonEncode({
                'id_mutasi': mutasiId,
                'id_bahan': idBahan,
                'id_pengguna': actorUid,
                'nama_pengguna': actorName,
                'nama_bahan': existing.namaBahan,
                'jumlah_mutasi': jumlahMutasi,
                'saldo_sebelum': saldoSebelum,
                'saldo_sesudah': saldoSesudah,
                'satuan': existing.satuan,
                'stok_minimum': existing.stokMinimum,
                'jenis_mutasi': jenisMutasi.value,
                'tgl_pencatatan_epoch': now.millisecondsSinceEpoch,
                'harga_modal':
                    jenisMutasi == MutationType.stokMasuk ? hargaModal : 0,
                'catatan': catatan.trim(),
                'created_at_epoch': now.millisecondsSinceEpoch,
                'createdBy': actorUid,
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
}
