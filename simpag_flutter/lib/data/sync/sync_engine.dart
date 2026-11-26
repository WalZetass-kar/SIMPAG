import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/app_roles.dart';
import '../../core/network/connectivity_service.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../services/secure_session_service.dart';

class SyncStateSnapshot {
  const SyncStateSnapshot({
    required this.isOnline,
    required this.isSyncing,
    required this.pendingCount,
    this.lastSyncedAt,
    this.lastError,
  });

  final bool isOnline;
  final bool isSyncing;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? lastError;

  SyncStateSnapshot copyWith({
    bool? isOnline,
    bool? isSyncing,
    int? pendingCount,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearError = false,
  }) {
    return SyncStateSnapshot(
      isOnline: isOnline ?? this.isOnline,
      isSyncing: isSyncing ?? this.isSyncing,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

class SyncEngine {
  SyncEngine({
    required AppDatabase db,
    required ConnectivityService connectivity,
    required SecureSessionService sessionService,
    FirebaseFirestore? firestore,
  })  : _db = db,
        _connectivity = connectivity,
        _sessionService = sessionService,
        _firestore = firestore;

  final AppDatabase _db;
  final ConnectivityService _connectivity;
  final SecureSessionService _sessionService;
  final FirebaseFirestore? _firestore;

  final _stateController = StreamController<SyncStateSnapshot>.broadcast();
  SyncStateSnapshot _currentState = const SyncStateSnapshot(
    isOnline: false,
    isSyncing: false,
    pendingCount: 0,
  );

  StreamSubscription<bool>? _connectivitySub;
  StreamSubscription<int>? _pendingSub;
  final List<StreamSubscription<dynamic>> _firestoreSubs = [];
  bool _isSyncLoopRunning = false;
  UserRole? _activeRole;

  SyncStateSnapshot get currentState => _currentState;
  Stream<SyncStateSnapshot> watchState() async* {
    yield _currentState;
    yield* _stateController.stream;
  }

  void _emit(SyncStateSnapshot next) {
    _currentState = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  Future<void> initialize({required UserRole role}) async {
    _activeRole = role;
    final lastSync = await _sessionService.getLastSyncTime();
    final online = await _connectivity.isOnline();
    final pending = (await _db.getPendingQueueItems()).length;

    _emit(_currentState.copyWith(
      isOnline: online,
      pendingCount: pending,
      lastSyncedAt: lastSync,
    ));

    await _pendingSub?.cancel();
    _pendingSub = _db.watchPendingSyncCount().listen((count) {
      _emit(_currentState.copyWith(pendingCount: count));
    });

    await _connectivitySub?.cancel();
    _connectivitySub = _connectivity.watchIsOnline().listen((isOnline) async {
      _emit(_currentState.copyWith(isOnline: isOnline));
      if (isOnline && _firestore != null) {
        await syncNow();
        _startRealtimeListeners(role);
      } else {
        await _stopRealtimeListeners();
      }
    });

    if (online && _firestore != null) {
      await syncNow();
      _startRealtimeListeners(role);
    }
  }

  Future<void> syncNow() async {
    if (_firestore == null || _isSyncLoopRunning) return;
    if (!await _connectivity.isOnline()) return;

    _isSyncLoopRunning = true;
    _emit(_currentState.copyWith(isSyncing: true, clearError: true));

    try {
      final items = await _db.getPendingQueueItems();
      for (final item in items) {
        try {
          await _processQueueItem(item);
          await (_db.delete(_db.syncQueueTable)
                ..where((t) => t.operationId.equals(item.operationId)))
              .go();
        } catch (e) {
          final nextRetry = item.retryCount + 1;
          await (_db.update(_db.syncQueueTable)
                ..where((t) => t.operationId.equals(item.operationId)))
              .write(
            SyncQueueTableCompanion(
              retryCount: Value(nextRetry),
              status: Value(
                nextRetry >= AppConstants.maxSyncRetryCount
                    ? SyncStatus.failed.value
                    : SyncStatus.pending.value,
              ),
              lastError: Value(e.toString()),
              updatedAt: Value(DateTime.now()),
            ),
          );
          _emit(_currentState.copyWith(lastError: e.toString()));
        }
      }

      final now = DateTime.now();
      await _sessionService.saveLastSyncTime(now);
      _emit(_currentState.copyWith(
        isSyncing: false,
        lastSyncedAt: now,
      ));
    } finally {
      _isSyncLoopRunning = false;
      _emit(_currentState.copyWith(isSyncing: false));
    }
  }

  Map<String, dynamic> _prepareCloudPayload(Map<String, dynamic> raw) {
    final copy = Map<String, dynamic>.from(raw);
    if (copy['createdAt'] is int) {
      copy['createdAt'] =
          Timestamp.fromMillisecondsSinceEpoch(copy['createdAt'] as int);
    }
    if (copy['tgl_pencatatan'] is int) {
      copy['tgl_pencatatan'] =
          Timestamp.fromMillisecondsSinceEpoch(copy['tgl_pencatatan'] as int);
    }
    copy['updatedAt'] = FieldValue.serverTimestamp();
    copy['syncStatus'] = SyncStatus.synced.value;
    return copy;
  }

  Future<void> _processQueueItem(SyncQueueTableData item) async {
    final fs = _firestore!;
    final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;

    switch (item.action) {
      case 'upsert_kategori':
        await fs
            .collection(AppConstants.colKategori)
            .doc(item.entityId)
            .set(_prepareCloudPayload(payload), SetOptions(merge: true));
        await (_db.update(_db.kategoriTable)
              ..where((t) => t.idKategori.equals(item.entityId)))
            .write(KategoriTableCompanion(
                syncStatus: Value(SyncStatus.synced.value)));
        break;

      case 'delete_kategori':
        await fs
            .collection(AppConstants.colKategori)
            .doc(item.entityId)
            .delete();
        break;

      case 'upsert_produk':
        await fs
            .collection(AppConstants.colProduk)
            .doc(item.entityId)
            .set(_prepareCloudPayload(payload), SetOptions(merge: true));
        await (_db.update(_db.produkTable)
              ..where((t) => t.idProduk.equals(item.entityId)))
            .write(
                ProdukTableCompanion(syncStatus: Value(SyncStatus.synced.value)));
        break;

      case 'delete_produk':
        await fs.collection(AppConstants.colProduk).doc(item.entityId).delete();
        break;

      case 'upsert_pengguna':
        await fs
            .collection(AppConstants.colPengguna)
            .doc(item.entityId)
            .set(_prepareCloudPayload(payload), SetOptions(merge: true));
        await (_db.update(_db.penggunaTable)
              ..where((t) => t.idPengguna.equals(item.entityId)))
            .write(PenggunaTableCompanion(
                syncStatus: Value(SyncStatus.synced.value)));
        break;

      case 'create_transaction':
        await _pushTransactionIdempotent(fs, item.entityId, payload);
        break;

      case 'cancel_transaction':
        await _pushCancellationIdempotent(fs, item.entityId, payload);
        break;

      case 'upsert_persediaan':
        await fs
            .collection(AppConstants.colPersediaanBahan)
            .doc(item.entityId)
            .set(_prepareCloudPayload(payload), SetOptions(merge: true));
        await (_db.update(_db.persediaanBahanTable)
              ..where((t) => t.idBahan.equals(item.entityId)))
            .write(PersediaanBahanTableCompanion(
                syncStatus: Value(SyncStatus.synced.value)));
        break;

      case 'stock_mutation':
        await _pushStockMutationIdempotent(fs, payload);
        break;
    }
  }

  Future<void> _pushTransactionIdempotent(
    FirebaseFirestore fs,
    String trxId,
    Map<String, dynamic> payload,
  ) async {
    final trxMap = Map<String, dynamic>.from(payload['transaksi'] as Map);
    final detailsList =
        (payload['details'] as List).cast<Map<String, dynamic>>();
    final opId = trxMap['operationId'] as String;

    await fs.runTransaction((tx) async {
      final trxRef = fs.collection(AppConstants.colTransaksi).doc(trxId);
      final existingTrx = await tx.get(trxRef);

      // Idempotency guard: if already uploaded with same operationId, do not re-deduct stock
      if (existingTrx.exists &&
          existingTrx.data()?['operationId'] == opId) {
        return;
      }

      // Read all referenced products first (Firestore transaction requirement: reads before writes)
      final productRefs = <String, DocumentReference<Map<String, dynamic>>>{};
      final productSnaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final d in detailsList) {
        final pid = d['id_produk'] as String;
        final ref = fs.collection(AppConstants.colProduk).doc(pid);
        productRefs[pid] = ref;
        productSnaps[pid] = await tx.get(ref);
      }

      tx.set(trxRef, {
        ...trxMap,
        'tgl_waktu': Timestamp.fromMillisecondsSinceEpoch(
            trxMap['tgl_waktu_epoch'] as int),
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(
            trxMap['created_at_epoch'] as int),
        'updatedAt': FieldValue.serverTimestamp(),
        'syncStatus': SyncStatus.synced.value,
      }..removeWhere((k, _) => k == 'tgl_waktu_epoch' || k == 'created_at_epoch'));

      for (final d in detailsList) {
        final detailId = d['id_detail'] as String;
        final pid = d['id_produk'] as String;
        final qty = (d['jumlah_beli'] as num).toInt();
        final detailRef =
            fs.collection(AppConstants.colDetailTransaksi).doc(detailId);

        tx.set(detailRef, {
          ...d,
          'createdAt': Timestamp.fromMillisecondsSinceEpoch(
              d['created_at_epoch'] as int),
          'updatedAt': FieldValue.serverTimestamp(),
          'syncStatus': SyncStatus.synced.value,
        }..remove('created_at_epoch'));

        final pSnap = productSnaps[pid];
        if (pSnap != null && pSnap.exists) {
          final currentStok =
              (pSnap.data()?['stok_produk'] as num?)?.toInt() ?? 0;
          final nextStok = (currentStok - qty).clamp(0, 1 << 30);
          tx.update(productRefs[pid]!, {
            'stok_produk': nextStok,
            'status_produk': nextStok == 0
                ? ProductStatus.habis.value
                : ProductStatus.tersedia.value,
            'updatedAt': FieldValue.serverTimestamp(),
            'syncStatus': SyncStatus.synced.value,
            'operationId': opId,
          });
        }
      }
    });

    await _db.transaction(() async {
      await (_db.update(_db.transaksiTable)
            ..where((t) => t.idTransaksi.equals(trxId)))
          .write(TransaksiTableCompanion(
              syncStatus: Value(SyncStatus.synced.value)));
      await (_db.update(_db.detailTransaksiTable)
            ..where((t) => t.idTransaksi.equals(trxId)))
          .write(DetailTransaksiTableCompanion(
              syncStatus: Value(SyncStatus.synced.value)));
    });
  }

  Future<void> _pushCancellationIdempotent(
    FirebaseFirestore fs,
    String trxId,
    Map<String, dynamic> payload,
  ) async {
    final alasan = payload['alasan_batal'] as String;
    final actorUid = payload['dibatalkan_oleh'] as String;
    final actorName = payload['nama_pembatal'] as String;
    final opId = payload['operationId'] as String;
    final details = (payload['details'] as List).cast<Map<String, dynamic>>();

    await fs.runTransaction((tx) async {
      final trxRef = fs.collection(AppConstants.colTransaksi).doc(trxId);
      final trxSnap = await tx.get(trxRef);
      if (!trxSnap.exists) return;
      if (trxSnap.data()?['status_trx'] == TransactionStatus.batal.value) {
        return; // Idempotent: already cancelled on cloud
      }

      final productRefs = <String, DocumentReference<Map<String, dynamic>>>{};
      final productSnaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final d in details) {
        final pid = d['id_produk'] as String;
        final ref = fs.collection(AppConstants.colProduk).doc(pid);
        productRefs[pid] = ref;
        productSnaps[pid] = await tx.get(ref);
      }

      tx.update(trxRef, {
        'status_trx': TransactionStatus.batal.value,
        'alasan_batal': alasan,
        'dibatalkan_oleh': actorUid,
        'dibatalkan_pada': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'syncStatus': SyncStatus.synced.value,
        'operationId': opId,
      });

      for (final d in details) {
        final pid = d['id_produk'] as String;
        final qty = (d['jumlah_beli'] as num).toInt();
        final pSnap = productSnaps[pid];
        if (pSnap != null && pSnap.exists) {
          final currentStok =
              (pSnap.data()?['stok_produk'] as num?)?.toInt() ?? 0;
          final nextStok = currentStok + qty;
          tx.update(productRefs[pid]!, {
            'stok_produk': nextStok,
            'status_produk': ProductStatus.tersedia.value,
            'updatedAt': FieldValue.serverTimestamp(),
            'syncStatus': SyncStatus.synced.value,
            'operationId': opId,
          });
        }
      }

      final auditRef = fs.collection(AppConstants.colAuditLogs).doc(opId);
      tx.set(auditRef, {
        'log_id': opId,
        'id_pengguna': actorUid,
        'nama_pengguna': actorName,
        'aksi': 'PEMBATALAN_TRANSAKSI',
        'entitas': 'transaksi',
        'entitas_id': trxId,
        'detail': 'Alasan: $alasan',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });

    await (_db.update(_db.transaksiTable)
          ..where((t) => t.idTransaksi.equals(trxId)))
        .write(
            TransaksiTableCompanion(syncStatus: Value(SyncStatus.synced.value)));
  }

  Future<void> _pushStockMutationIdempotent(
    FirebaseFirestore fs,
    Map<String, dynamic> payload,
  ) async {
    final idBahan = payload['id_bahan'] as String;
    final idMutasi = payload['id_mutasi'] as String;
    final jenis = payload['jenis_mutasi'] as String;
    final jumlahMutasi = (payload['jumlah_mutasi'] as num).toDouble();
    final hargaModal = (payload['harga_modal'] as num).toInt();
    final opId = payload['operationId'] as String;

    await fs.runTransaction((tx) async {
      final bahanRef =
          fs.collection(AppConstants.colPersediaanBahan).doc(idBahan);
      final mutasiRef =
          bahanRef.collection(AppConstants.subColMutasi).doc(idMutasi);

      final mutasiSnap = await tx.get(mutasiRef);
      if (mutasiSnap.exists) {
        return; // Idempotency guard: mutation already recorded
      }

      final bahanSnap = await tx.get(bahanRef);
      final currentSaldo = bahanSnap.exists
          ? ((bahanSnap.data()?['jumlah'] as num?)?.toDouble() ?? 0.0)
          : (payload['saldo_sebelum'] as num).toDouble();

      double nextSaldo = currentSaldo;
      if (jenis == MutationType.stokMasuk.value) {
        nextSaldo = currentSaldo + jumlahMutasi;
      } else if (jenis == MutationType.pemakaian.value) {
        nextSaldo = (currentSaldo - jumlahMutasi).clamp(0.0, double.infinity);
      } else {
        nextSaldo = (payload['saldo_sesudah'] as num).toDouble().clamp(0.0, double.infinity);
      }

      final tglEpoch = payload['tgl_pencatatan_epoch'] as int;
      final createdEpoch = payload['created_at_epoch'] as int;

      tx.set(
        bahanRef,
        {
          'id_bahan': idBahan,
          'id_pengguna': payload['id_pengguna'],
          'nama_bahan': payload['nama_bahan'],
          'jumlah': nextSaldo,
          'satuan': payload['satuan'],
          'stok_minimum': payload['stok_minimum'],
          'jenis_mutasi': jenis,
          'tgl_pencatatan': Timestamp.fromMillisecondsSinceEpoch(tglEpoch),
          'harga_modal': hargaModal,
          'createdAt': Timestamp.fromMillisecondsSinceEpoch(createdEpoch),
          'updatedAt': FieldValue.serverTimestamp(),
          'createdBy': payload['createdBy'],
          'syncStatus': SyncStatus.synced.value,
          'deviceId': payload['deviceId'],
          'operationId': opId,
        },
        SetOptions(merge: true),
      );

      tx.set(mutasiRef, {
        'id_mutasi': idMutasi,
        'id_bahan': idBahan,
        'id_pengguna': payload['id_pengguna'],
        'nama_pengguna': payload['nama_pengguna'],
        'nama_bahan': payload['nama_bahan'],
        'jumlah_mutasi': jumlahMutasi,
        'saldo_sebelum': currentSaldo,
        'saldo_sesudah': nextSaldo,
        'satuan': payload['satuan'],
        'jenis_mutasi': jenis,
        'tgl_pencatatan': Timestamp.fromMillisecondsSinceEpoch(tglEpoch),
        'harga_modal': hargaModal,
        'catatan': payload['catatan'] ?? '',
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(createdEpoch),
        'updatedAt': FieldValue.serverTimestamp(),
        'createdBy': payload['createdBy'],
        'syncStatus': SyncStatus.synced.value,
        'deviceId': payload['deviceId'],
        'operationId': opId,
      });
    });

    await _db.transaction(() async {
      await (_db.update(_db.mutasiPersediaanTable)
            ..where((t) => t.idMutasi.equals(idMutasi)))
          .write(MutasiPersediaanTableCompanion(
              syncStatus: Value(SyncStatus.synced.value)));
      await (_db.update(_db.persediaanBahanTable)
            ..where((t) => t.idBahan.equals(idBahan)))
          .write(PersediaanBahanTableCompanion(
              syncStatus: Value(SyncStatus.synced.value)));
    });
  }

  // ===========================================================================
  // REALTIME CLOUD LISTENERS (PULL + SAFE RECONCILIATION)
  // ===========================================================================

  void _startRealtimeListeners(UserRole role) {
    _stopRealtimeListeners();
    final fs = _firestore;
    if (fs == null) return;

    // Everyone active reads kategori & produk
    _firestoreSubs.add(
      fs.collection(AppConstants.colKategori).snapshots().listen((snap) async {
        for (final doc in snap.docs) {
          await _reconcileKategori(doc.id, doc.data());
        }
      }),
    );

    _firestoreSubs.add(
      fs.collection(AppConstants.colProduk).snapshots().listen((snap) async {
        for (final doc in snap.docs) {
          await _reconcileProduk(doc.id, doc.data());
        }
      }),
    );

    if (role == UserRole.admin || role == UserRole.kasir) {
      _firestoreSubs.add(
        fs.collection(AppConstants.colTransaksi).snapshots().listen((snap) async {
          for (final doc in snap.docs) {
            await _reconcileTransaksi(doc.id, doc.data());
          }
        }),
      );
      _firestoreSubs.add(
        fs
            .collection(AppConstants.colDetailTransaksi)
            .snapshots()
            .listen((snap) async {
          for (final doc in snap.docs) {
            await _reconcileDetailTransaksi(doc.id, doc.data());
          }
        }),
      );
    }

    if (role == UserRole.admin || role == UserRole.persediaan) {
      _firestoreSubs.add(
        fs
            .collection(AppConstants.colPersediaanBahan)
            .snapshots()
            .listen((snap) async {
          for (final doc in snap.docs) {
            await _reconcilePersediaan(doc.id, doc.data());
          }
        }),
      );
      _firestoreSubs.add(
        fs
            .collectionGroup(AppConstants.subColMutasi)
            .snapshots()
            .listen((snap) async {
          for (final doc in snap.docs) {
            await _reconcileMutasi(doc.id, doc.data());
          }
        }),
      );
    }

    if (role == UserRole.admin) {
      _firestoreSubs.add(
        fs.collection(AppConstants.colPengguna).snapshots().listen((snap) async {
          for (final doc in snap.docs) {
            await _reconcilePengguna(doc.id, doc.data());
          }
        }),
      );
    }
  }

  Future<bool> _hasPendingLocalChange(String entityId) async {
    final pending = await (_db.select(_db.syncQueueTable)
          ..where((t) => t.entityId.equals(entityId)))
        .get();
    return pending.isNotEmpty;
  }

  Future<void> _reconcileKategori(String id, Map<String, dynamic> data) async {
    if (await _hasPendingLocalChange(id)) return;
    final meta = SyncMetadata.fromFirestore(data);
    final existing = await (_db.select(_db.kategoriTable)
          ..where((t) => t.idKategori.equals(id)))
        .getSingleOrNull();
    if (existing != null &&
        existing.syncStatus == SyncStatus.pending.value) {
      return;
    }
    if (existing != null && existing.updatedAt.isAfter(meta.updatedAt)) {
      return;
    }

    await _db.into(_db.kategoriTable).insertOnConflictUpdate(
          KategoriTableCompanion.insert(
            idKategori: id,
            namaKategori: (data['nama_kategori'] as String?) ?? '',
            keterangan: Value((data['keterangan'] as String?) ?? ''),
            createdAt: meta.createdAt,
            updatedAt: meta.updatedAt,
            createdBy: meta.createdBy,
            syncStatus: SyncStatus.synced.value,
            deviceId: meta.deviceId,
            operationId: meta.operationId,
          ),
        );
  }

  Future<void> _reconcileProduk(String id, Map<String, dynamic> data) async {
    if (await _hasPendingLocalChange(id)) return;
    final meta = SyncMetadata.fromFirestore(data);
    final existing = await (_db.select(_db.produkTable)
          ..where((t) => t.idProduk.equals(id)))
        .getSingleOrNull();
    if (existing != null &&
        existing.syncStatus == SyncStatus.pending.value) {
      return;
    }
    if (existing != null && existing.updatedAt.isAfter(meta.updatedAt)) {
      return;
    }

    await _db.into(_db.produkTable).insertOnConflictUpdate(
          ProdukTableCompanion.insert(
            idProduk: id,
            idKategori: (data['id_kategori'] as String?) ?? '',
            namaProduk: (data['nama_produk'] as String?) ?? '',
            hargaJual: (data['harga_jual'] as num?)?.toInt() ?? 0,
            stokProduk: ((data['stok_produk'] as num?)?.toInt() ?? 0).clamp(0, 1 << 30),
            statusProduk: (data['status_produk'] as String?) ?? 'tersedia',
            createdAt: meta.createdAt,
            updatedAt: meta.updatedAt,
            createdBy: meta.createdBy,
            syncStatus: SyncStatus.synced.value,
            deviceId: meta.deviceId,
            operationId: meta.operationId,
          ),
        );
  }

  Future<void> _reconcileTransaksi(String id, Map<String, dynamic> data) async {
    if (await _hasPendingLocalChange(id)) return;
    final meta = SyncMetadata.fromFirestore(data);
    final existing = await (_db.select(_db.transaksiTable)
          ..where((t) => t.idTransaksi.equals(id)))
        .getSingleOrNull();
    if (existing != null &&
        existing.syncStatus == SyncStatus.pending.value) {
      return;
    }

    await _db.into(_db.transaksiTable).insertOnConflictUpdate(
          TransaksiTableCompanion.insert(
            idTransaksi: id,
            idPengguna: (data['id_pengguna'] as String?) ?? '',
            namaKasir: (data['nama_kasir'] as String?) ?? '-',
            tglWaktu: SyncMetadata.parseTimestamp(data['tgl_waktu']),
            totalOmset: (data['total_omset'] as num?)?.toInt() ?? 0,
            metodeBayar: (data['metode_bayar'] as String?) ?? 'tunai',
            jumlahBayar: (data['jumlah_bayar'] as num?)?.toInt() ?? 0,
            kembalian: (data['kembalian'] as num?)?.toInt() ?? 0,
            statusTrx: (data['status_trx'] as String?) ?? 'lunas',
            alasanBatal: Value(data['alasan_batal'] as String?),
            dibatalkanOleh: Value(data['dibatalkan_oleh'] as String?),
            dibatalkanPada: Value(data['dibatalkan_pada'] != null
                ? SyncMetadata.parseTimestamp(data['dibatalkan_pada'])
                : null),
            createdAt: meta.createdAt,
            updatedAt: meta.updatedAt,
            createdBy: meta.createdBy,
            syncStatus: SyncStatus.synced.value,
            deviceId: meta.deviceId,
            operationId: meta.operationId,
          ),
        );
  }

  Future<void> _reconcileDetailTransaksi(
      String id, Map<String, dynamic> data) async {
    final trxId = (data['id_transaksi'] as String?) ?? '';
    if (await _hasPendingLocalChange(trxId)) return;
    final meta = SyncMetadata.fromFirestore(data);

    await _db.into(_db.detailTransaksiTable).insertOnConflictUpdate(
          DetailTransaksiTableCompanion.insert(
            idDetail: id,
            idTransaksi: trxId,
            idProduk: (data['id_produk'] as String?) ?? '',
            namaProdukSnapshot:
                (data['nama_produk_snapshot'] as String?) ?? 'Produk',
            jumlahBeli: (data['jumlah_beli'] as num?)?.toInt() ?? 0,
            hargaSatuan: (data['harga_satuan'] as num?)?.toInt() ?? 0,
            subtotal: (data['subtotal'] as num?)?.toInt() ?? 0,
            createdAt: meta.createdAt,
            updatedAt: meta.updatedAt,
            createdBy: meta.createdBy,
            syncStatus: SyncStatus.synced.value,
            deviceId: meta.deviceId,
            operationId: meta.operationId,
          ),
        );
  }

  Future<void> _reconcilePersediaan(
      String id, Map<String, dynamic> data) async {
    if (await _hasPendingLocalChange(id)) return;
    final meta = SyncMetadata.fromFirestore(data);
    final existing = await (_db.select(_db.persediaanBahanTable)
          ..where((t) => t.idBahan.equals(id)))
        .getSingleOrNull();
    if (existing != null &&
        existing.syncStatus == SyncStatus.pending.value) {
      return;
    }

    await _db.into(_db.persediaanBahanTable).insertOnConflictUpdate(
          PersediaanBahanTableCompanion.insert(
            idBahan: id,
            idPengguna: (data['id_pengguna'] as String?) ?? '',
            namaBahan: (data['nama_bahan'] as String?) ?? '',
            jumlah: ((data['jumlah'] as num?)?.toDouble() ?? 0.0).clamp(0.0, double.infinity),
            satuan: (data['satuan'] as String?) ?? 'kg',
            stokMinimum:
                Value((data['stok_minimum'] as num?)?.toDouble() ?? 5.0),
            jenisMutasi: (data['jenis_mutasi'] as String?) ?? 'master',
            tglPencatatan: SyncMetadata.parseTimestamp(data['tgl_pencatatan']),
            hargaModal: (data['harga_modal'] as num?)?.toInt() ?? 0,
            createdAt: meta.createdAt,
            updatedAt: meta.updatedAt,
            createdBy: meta.createdBy,
            syncStatus: SyncStatus.synced.value,
            deviceId: meta.deviceId,
            operationId: meta.operationId,
          ),
        );
  }

  Future<void> _reconcileMutasi(String id, Map<String, dynamic> data) async {
    if (await _hasPendingLocalChange(id)) return;
    final meta = SyncMetadata.fromFirestore(data);

    await _db.into(_db.mutasiPersediaanTable).insertOnConflictUpdate(
          MutasiPersediaanTableCompanion.insert(
            idMutasi: id,
            idBahan: (data['id_bahan'] as String?) ?? '',
            idPengguna: (data['id_pengguna'] as String?) ?? '',
            namaPengguna: (data['nama_pengguna'] as String?) ?? '-',
            namaBahan: (data['nama_bahan'] as String?) ?? '',
            jumlahMutasi: (data['jumlah_mutasi'] as num?)?.toDouble() ?? 0.0,
            saldoSebelum: (data['saldo_sebelum'] as num?)?.toDouble() ?? 0.0,
            saldoSesudah: (data['saldo_sesudah'] as num?)?.toDouble() ?? 0.0,
            satuan: (data['satuan'] as String?) ?? 'kg',
            jenisMutasi: (data['jenis_mutasi'] as String?) ?? 'stok_masuk',
            tglPencatatan: SyncMetadata.parseTimestamp(data['tgl_pencatatan']),
            hargaModal: (data['harga_modal'] as num?)?.toInt() ?? 0,
            catatan: Value((data['catatan'] as String?) ?? ''),
            createdAt: meta.createdAt,
            updatedAt: meta.updatedAt,
            createdBy: meta.createdBy,
            syncStatus: SyncStatus.synced.value,
            deviceId: meta.deviceId,
            operationId: meta.operationId,
          ),
        );
  }

  Future<void> _reconcilePengguna(String id, Map<String, dynamic> data) async {
    if (await _hasPendingLocalChange(id)) return;
    final meta = SyncMetadata.fromFirestore(data);

    await _db.into(_db.penggunaTable).insertOnConflictUpdate(
          PenggunaTableCompanion.insert(
            idPengguna: id,
            namaPengguna: (data['nama_pengguna'] as String?) ?? '',
            username: (data['username'] as String?) ?? '',
            email: (data['email'] as String?) ?? '',
            peran: (data['peran'] as String?) ?? 'kasir',
            statusAkun: (data['status_akun'] as String?) ?? 'aktif',
            createdAt: meta.createdAt,
            updatedAt: meta.updatedAt,
            createdBy: meta.createdBy,
            syncStatus: SyncStatus.synced.value,
            deviceId: meta.deviceId,
            operationId: meta.operationId,
          ),
        );
  }

  Future<void> _stopRealtimeListeners() async {
    for (final sub in _firestoreSubs) {
      await sub.cancel();
    }
    _firestoreSubs.clear();
  }

  Future<void> dispose() async {
    await _connectivitySub?.cancel();
    await _pendingSub?.cancel();
    await _stopRealtimeListeners();
    await _stateController.close();
  }

  UserRole? get activeRole => _activeRole;
}
