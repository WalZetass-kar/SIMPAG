import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/constants/app_roles.dart';
import '../../core/errors/app_exception.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/utils/id_generator.dart';
import '../../domain/entities/pengguna_entity.dart';
import '../local/app_database.dart';
import '../services/secure_session_service.dart';
import '../sync/sync_engine.dart';

class PenggunaRepository {
  PenggunaRepository({
    required AppDatabase db,
    required SecureSessionService sessionService,
    required ConnectivityService connectivity,
    required SyncEngine syncEngine,
  })  : _db = db,
        _sessionService = sessionService,
        _connectivity = connectivity,
        _syncEngine = syncEngine;

  final AppDatabase _db;
  final SecureSessionService _sessionService;
  final ConnectivityService _connectivity;
  final SyncEngine _syncEngine;

  Stream<List<PenggunaEntity>> watchAllPengguna() => _db.watchAllPengguna();

  /// Creates a new user account in Firebase Auth using a secondary FirebaseApp
  /// so the logged-in Admin session is never interrupted, then stores the role
  /// profile in SQLite + Firestore (never storing passwords in Firestore).
  Future<void> createUser({
    required String namaPengguna,
    required String username,
    required String email,
    required String password,
    required UserRole peran,
    required String adminUid,
  }) async {
    if (namaPengguna.trim().length < 2) {
      throw BusinessRuleException('Nama pengguna minimal 2 karakter.');
    }
    if (username.trim().length < 3) {
      throw BusinessRuleException('Username minimal 3 karakter.');
    }
    if (!email.contains('@')) {
      throw BusinessRuleException('Format email tidak valid.');
    }
    if (password.length < 6) {
      throw BusinessRuleException('Kata sandi minimal 6 karakter.');
    }
    if (!await _connectivity.isOnline()) {
      throw BusinessRuleException(
        'Pembuatan akun baru membutuhkan koneksi internet agar terdaftar di Firebase Authentication.',
      );
    }

    FirebaseApp? secondaryApp;
    try {
      final primaryApp = Firebase.app();
      secondaryApp = await Firebase.initializeApp(
        name: 'simpag_admin_user_creator_${DateTime.now().millisecondsSinceEpoch}',
        options: primaryApp.options,
      );
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final newUid = cred.user?.uid;
      if (newUid == null) {
        throw AppException('Gagal membuat akun pada Firebase Auth.');
      }
      await secondaryAuth.signOut();

      final now = DateTime.now();
      final opId = IdGenerator.newOperationId();
      final deviceId = await _sessionService.getOrCreateDeviceId();

      await _db.transaction(() async {
        await _db.into(_db.penggunaTable).insertOnConflictUpdate(
              PenggunaTableCompanion.insert(
                idPengguna: newUid,
                namaPengguna: namaPengguna.trim(),
                username: username.trim().toLowerCase(),
                email: email.trim().toLowerCase(),
                peran: peran.value,
                statusAkun: AccountStatus.aktif.value,
                createdAt: now,
                updatedAt: now,
                createdBy: adminUid,
                syncStatus: SyncStatus.pending.value,
                deviceId: deviceId,
                operationId: opId,
              ),
            );

        await _db.into(_db.syncQueueTable).insert(
              SyncQueueTableCompanion.insert(
                operationId: opId,
                entityType: 'pengguna',
                entityId: newUid,
                action: 'upsert_pengguna',
                payloadJson: jsonEncode({
                  'id_pengguna': newUid,
                  'nama_pengguna': namaPengguna.trim(),
                  'username': username.trim().toLowerCase(),
                  'email': email.trim().toLowerCase(),
                  'peran': peran.value,
                  'status_akun': AccountStatus.aktif.value,
                  'createdAt': now.millisecondsSinceEpoch,
                  'createdBy': adminUid,
                  'deviceId': deviceId,
                  'operationId': opId,
                }),
                createdAt: now,
                updatedAt: now,
              ),
            );
      });

      await _syncEngine.syncNow();
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.message ?? 'Gagal mendaftarkan akun (${e.code}).');
    } finally {
      if (secondaryApp != null) {
        await secondaryApp.delete();
      }
    }
  }

  Future<void> updateUser({
    required String idPengguna,
    required String namaPengguna,
    required UserRole peran,
    required AccountStatus statusAkun,
    required String adminUid,
  }) async {
    if (idPengguna == adminUid &&
        (peran != UserRole.admin || statusAkun != AccountStatus.aktif)) {
      throw BusinessRuleException(
        'Admin tidak dapat menonaktifkan atau menurunkan peran akunnya sendiri.',
      );
    }

    final existing = await (_db.select(_db.penggunaTable)
          ..where((t) => t.idPengguna.equals(idPengguna)))
        .getSingleOrNull();
    if (existing == null) {
      throw BusinessRuleException('Pengguna tidak ditemukan.');
    }

    final now = DateTime.now();
    final opId = IdGenerator.newOperationId();
    final deviceId = await _sessionService.getOrCreateDeviceId();

    await _db.transaction(() async {
      await (_db.update(_db.penggunaTable)
            ..where((t) => t.idPengguna.equals(idPengguna)))
          .write(
        PenggunaTableCompanion(
          namaPengguna: Value(namaPengguna.trim()),
          peran: Value(peran.value),
          statusAkun: Value(statusAkun.value),
          updatedAt: Value(now),
          syncStatus: Value(SyncStatus.pending.value),
          operationId: Value(opId),
        ),
      );

      await _db.into(_db.syncQueueTable).insert(
            SyncQueueTableCompanion.insert(
              operationId: opId,
              entityType: 'pengguna',
              entityId: idPengguna,
              action: 'upsert_pengguna',
              payloadJson: jsonEncode({
                'id_pengguna': idPengguna,
                'nama_pengguna': namaPengguna.trim(),
                'username': existing.username,
                'email': existing.email,
                'peran': peran.value,
                'status_akun': statusAkun.value,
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
  }
}
