enum UserRole {
  admin('admin', 'Admin / Pemilik'),
  kasir('kasir', 'Kasir'),
  persediaan('persediaan', 'Bagian Persediaan');

  const UserRole(this.value, this.label);
  final String value;
  final String label;

  static UserRole fromValue(String raw) {
    return UserRole.values.firstWhere(
      (r) => r.value == raw.toLowerCase().trim(),
      orElse: () => UserRole.kasir,
    );
  }
}

enum AccountStatus {
  aktif('aktif', 'Aktif'),
  nonaktif('nonaktif', 'Nonaktif');

  const AccountStatus(this.value, this.label);
  final String value;
  final String label;

  static AccountStatus fromValue(String raw) {
    return AccountStatus.values.firstWhere(
      (s) => s.value == raw.toLowerCase().trim(),
      orElse: () => AccountStatus.nonaktif,
    );
  }
}

enum ProductStatus {
  tersedia('tersedia', 'Tersedia'),
  habis('habis', 'Habis'),
  nonaktif('nonaktif', 'Nonaktif');

  const ProductStatus(this.value, this.label);
  final String value;
  final String label;

  static ProductStatus fromValue(String raw) {
    return ProductStatus.values.firstWhere(
      (s) => s.value == raw.toLowerCase().trim(),
      orElse: () => ProductStatus.tersedia,
    );
  }
}

enum PaymentMethod {
  tunai('tunai', 'Tunai'),
  qris('qris', 'QRIS');

  const PaymentMethod(this.value, this.label);
  final String value;
  final String label;

  static PaymentMethod fromValue(String raw) {
    return PaymentMethod.values.firstWhere(
      (m) => m.value == raw.toLowerCase().trim(),
      orElse: () => PaymentMethod.tunai,
    );
  }
}

enum TransactionStatus {
  lunas('lunas', 'Lunas'),
  batal('batal', 'Dibatalkan');

  const TransactionStatus(this.value, this.label);
  final String value;
  final String label;

  static TransactionStatus fromValue(String raw) {
    return TransactionStatus.values.firstWhere(
      (s) => s.value == raw.toLowerCase().trim(),
      orElse: () => TransactionStatus.lunas,
    );
  }
}

enum MutationType {
  stokMasuk('stok_masuk', 'Stok Masuk'),
  pemakaian('pemakaian', 'Pemakaian'),
  koreksi('koreksi', 'Koreksi'),
  master('master', 'Saldo Awal');

  const MutationType(this.value, this.label);
  final String value;
  final String label;

  static MutationType fromValue(String raw) {
    return MutationType.values.firstWhere(
      (m) => m.value == raw.toLowerCase().trim(),
      orElse: () => MutationType.master,
    );
  }
}

enum SyncStatus {
  synced('synced', 'Tersinkronisasi'),
  pending('pending', 'Menunggu Sinkronisasi'),
  failed('failed', 'Gagal Sinkronisasi'),
  conflict('conflict', 'Konflik Data');

  const SyncStatus(this.value, this.label);
  final String value;
  final String label;

  static SyncStatus fromValue(String raw) {
    return SyncStatus.values.firstWhere(
      (s) => s.value == raw.toLowerCase().trim(),
      orElse: () => SyncStatus.pending,
    );
  }
}
