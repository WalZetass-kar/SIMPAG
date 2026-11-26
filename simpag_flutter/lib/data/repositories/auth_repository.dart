import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/app_roles.dart';
import '../../core/errors/app_exception.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/utils/id_generator.dart';
import '../../domain/entities/pengguna_entity.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../services/secure_session_service.dart';

class AuthRepository {
  AuthRepository({
    required AppDatabase db,
    required SecureSessionService sessionService,
    required ConnectivityService connectivity,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _db = db,
        _sessionService = sessionService,
        _connectivity = connectivity,
        _auth = auth,
        _firestore = firestore;

  final AppDatabase _db;
  final SecureSessionService _sessionService;
  final ConnectivityService _connectivity;
  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;

  Future<PenggunaEntity?> restoreSession() async {
    final cached = await _sessionService.loadCachedSession();
    final online = await _connectivity.isOnline();

    if (online && _auth != null && _firestore != null) {
      final fbUser = _auth.currentUser;
      if (fbUser != null) {
        try {
          final snap = await _firestore
              .collection(AppConstants.colPengguna)
              .doc(fbUser.uid)
              .get();
          if (snap.exists && snap.data() != null) {
            final entity =
                PenggunaEntity.fromFirestore(snap.data()!, snap.id);
            if (!entity.isAktif) {
              await logout(force: true);
              return null;
            }
            await _cacheUser(entity);
            return entity;
          }
        } catch (_) {
          // Fall back to cached session if network call fails transiently
        }
      }
    }

    if (cached != null && cached.isAktif) {
      return cached;
    }
    return null;
  }

  Future<PenggunaEntity> login({
    required String emailOrUsername,
    required String password,
  }) async {
    final identifier = emailOrUsername.trim();
    if (identifier.isEmpty || password.isEmpty) {
      throw AuthException('Username/email dan kata sandi wajib diisi.');
    }

    final online = await _connectivity.isOnline();
    if (!online) {
      // Offline mode: allow resuming only if there is an existing active cached session matching identifier
      final cached = await _sessionService.loadCachedSession();
      if (cached != null &&
          cached.isAktif &&
          (cached.email.toLowerCase() == identifier.toLowerCase() ||
              cached.username.toLowerCase() == identifier.toLowerCase())) {
        return cached;
      }
      throw AuthException(
        'Perangkat sedang offline. Login baru membutuhkan koneksi internet untuk verifikasi Firebase Authentication.',
      );
    }

    if (_auth == null || _firestore == null) {
      throw AuthException(
        'Firebase belum dikonfigurasi. Jalankan flutterfire configure terlebih dahulu.',
      );
    }

    String resolvedEmail = identifier;
    if (!identifier.contains('@')) {
      // Check local SQLite first for username -> email mapping, then Firestore
      final localUser = await (_db.select(_db.penggunaTable)
            ..where((t) => t.username.equals(identifier)))
          .getSingleOrNull();
      if (localUser != null) {
        resolvedEmail = localUser.email;
      } else {
        final q = await _firestore
            .collection(AppConstants.colPengguna)
            .where('username', isEqualTo: identifier)
            .limit(1)
            .get();
        if (q.docs.isEmpty) {
          throw AuthException('Username tidak ditemukan.');
        }
        resolvedEmail = (q.docs.first.data()['email'] as String?) ?? '';
      }
    }

    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: resolvedEmail,
        password: password,
      );
      final uid = cred.user?.uid;
      if (uid == null) {
        throw AuthException('Gagal memperoleh identitas pengguna.');
      }

      final doc = await _firestore
          .collection(AppConstants.colPengguna)
          .doc(uid)
          .get();

      if (!doc.exists || doc.data() == null) {
        await _auth.signOut();
        throw AuthException(
          'Profil peran pengguna belum terdaftar di Firestore (/pengguna/$uid). Hubungi Admin.',
        );
      }

      final entity = PenggunaEntity.fromFirestore(doc.data()!, doc.id);
      if (!entity.isAktif) {
        await _auth.signOut();
        throw AuthException(
          'Akun Anda berstatus nonaktif. Silakan hubungi Admin/Pemilik.',
        );
      }

      await _cacheUser(entity);
      return entity;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseAuthError(e.code), cause: e);
    }
  }

  Future<void> _cacheUser(PenggunaEntity entity) async {
    final deviceId = await _sessionService.getOrCreateDeviceId();
    final updated = entity.copyWith(
      sync: entity.sync.copyWith(
        deviceId: deviceId,
        syncStatus: SyncStatus.synced,
      ),
    );
    await _sessionService.saveSession(updated);
    await _db.into(_db.penggunaTable).insertOnConflictUpdate(
          PenggunaTableCompanion.insert(
            idPengguna: updated.idPengguna,
            namaPengguna: updated.namaPengguna,
            username: updated.username,
            email: updated.email,
            peran: updated.peran.value,
            statusAkun: updated.statusAkun.value,
            createdAt: updated.sync.createdAt,
            updatedAt: updated.sync.updatedAt,
            createdBy: updated.sync.createdBy.isEmpty
                ? updated.idPengguna
                : updated.sync.createdBy,
            syncStatus: SyncStatus.synced.value,
            deviceId: deviceId,
            operationId: updated.sync.operationId.isEmpty
                ? IdGenerator.newOperationId()
                : updated.sync.operationId,
          ),
        );
  }

  Future<int> pendingQueueCount() async {
    final items = await _db.getPendingQueueItems();
    return items.length;
  }

  Future<void> logout({bool force = false}) async {
    if (!force) {
      final pending = await pendingQueueCount();
      if (pending > 0) {
        throw BusinessRuleException(
          'Masih ada $pending data lokal yang belum tersinkronisasi. Sinkronkan dahulu atau konfirmasi keluar.',
          code: 'PENDING_SYNC',
        );
      }
    }
    await _sessionService.clearSession();
    if (_auth != null) {
      await _auth.signOut();
    }
  }

  String _mapFirebaseAuthError(String code) {
    switch (code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Username/email atau kata sandi salah.';
      case 'user-disabled':
        return 'Akun dinonaktifkan oleh administrator.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan login. Coba lagi beberapa saat.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah saat menghubungi server autentikasi.';
      default:
        return 'Autentikasi gagal ($code).';
    }
  }
}
