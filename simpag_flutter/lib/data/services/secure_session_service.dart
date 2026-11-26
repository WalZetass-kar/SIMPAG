import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/constants/app_roles.dart';
import '../../core/utils/id_generator.dart';
import '../../domain/entities/pengguna_entity.dart';
import '../../domain/entities/sync_metadata.dart';

class SecureSessionService {
  SecureSessionService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  static const _keySessionUser = 'simpag_cached_user_session';
  static const _keyDeviceId = 'simpag_device_id';
  static const _keyLastSync = 'simpag_last_sync_iso';

  final FlutterSecureStorage _storage;

  Future<String> getOrCreateDeviceId() async {
    final existing = await _storage.read(key: _keyDeviceId);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = 'AND-${IdGenerator.newUuid().substring(0, 12).toUpperCase()}';
    await _storage.write(key: _keyDeviceId, value: created);
    return created;
  }

  /// Saves active session profile securely (NO password is ever persisted).
  Future<void> saveSession(PenggunaEntity user) async {
    final payload = jsonEncode({
      'id_pengguna': user.idPengguna,
      'nama_pengguna': user.namaPengguna,
      'username': user.username,
      'email': user.email,
      'peran': user.peran.value,
      'status_akun': user.statusAkun.value,
      'deviceId': user.sync.deviceId,
    });
    await _storage.write(key: _keySessionUser, value: payload);
  }

  Future<PenggunaEntity?> loadCachedSession() async {
    final raw = await _storage.read(key: _keySessionUser);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final now = DateTime.now();
      return PenggunaEntity(
        idPengguna: (map['id_pengguna'] as String?) ?? '',
        namaPengguna: (map['nama_pengguna'] as String?) ?? '',
        username: (map['username'] as String?) ?? '',
        email: (map['email'] as String?) ?? '',
        peran: UserRole.fromValue((map['peran'] as String?) ?? 'kasir'),
        statusAkun:
            AccountStatus.fromValue((map['status_akun'] as String?) ?? 'aktif'),
        sync: SyncMetadata(
          createdAt: now,
          updatedAt: now,
          createdBy: (map['id_pengguna'] as String?) ?? '',
          syncStatus: SyncStatus.synced,
          deviceId: (map['deviceId'] as String?) ?? '',
          operationId: '',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clearSession() async {
    await _storage.delete(key: _keySessionUser);
  }

  Future<void> saveLastSyncTime(DateTime dt) async {
    await _storage.write(key: _keyLastSync, value: dt.toIso8601String());
  }

  Future<DateTime?> getLastSyncTime() async {
    final raw = await _storage.read(key: _keyLastSync);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }
}
