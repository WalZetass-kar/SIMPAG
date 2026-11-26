import '../../core/constants/app_roles.dart';
import 'sync_metadata.dart';

class PenggunaEntity {
  const PenggunaEntity({
    required this.idPengguna,
    required this.namaPengguna,
    required this.username,
    required this.email,
    required this.peran,
    required this.statusAkun,
    required this.sync,
  });

  final String idPengguna;
  final String namaPengguna;
  final String username;
  final String email;
  final UserRole peran;
  final AccountStatus statusAkun;
  final SyncMetadata sync;

  bool get isAktif => statusAkun == AccountStatus.aktif;

  PenggunaEntity copyWith({
    String? idPengguna,
    String? namaPengguna,
    String? username,
    String? email,
    UserRole? peran,
    AccountStatus? statusAkun,
    SyncMetadata? sync,
  }) {
    return PenggunaEntity(
      idPengguna: idPengguna ?? this.idPengguna,
      namaPengguna: namaPengguna ?? this.namaPengguna,
      username: username ?? this.username,
      email: email ?? this.email,
      peran: peran ?? this.peran,
      statusAkun: statusAkun ?? this.statusAkun,
      sync: sync ?? this.sync,
    );
  }

  Map<String, dynamic> toFirestore({bool useServerTimestamp = true}) {
    return {
      'id_pengguna': idPengguna,
      'nama_pengguna': namaPengguna,
      'username': username,
      'email': email,
      'peran': peran.value,
      'status_akun': statusAkun.value,
      ...sync.toFirestore(useServerTimestampForUpdate: useServerTimestamp),
    };
  }

  factory PenggunaEntity.fromFirestore(Map<String, dynamic> data, String docId) {
    return PenggunaEntity(
      idPengguna: (data['id_pengguna'] as String?) ?? docId,
      namaPengguna: (data['nama_pengguna'] as String?) ?? '',
      username: (data['username'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      peran: UserRole.fromValue((data['peran'] as String?) ?? 'kasir'),
      statusAkun: AccountStatus.fromValue((data['status_akun'] as String?) ?? 'aktif'),
      sync: SyncMetadata.fromFirestore(data),
    );
  }
}
