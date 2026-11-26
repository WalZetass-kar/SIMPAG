class AppConstants {
  AppConstants._();

  static const String appName = 'SIMPAG';
  static const String appTitle = 'Sistem Informasi Manajemen Penjualan Ayam Goreng';
  static const String storeName = 'AYAM GORENG NUSANTARA';
  static const String storeTagline = 'Sistem Penjualan & Manajemen Operasional';

  // Firestore collections (SRS 6 Core Entities + Audit Trail)
  static const String colPengguna = 'pengguna';
  static const String colKategori = 'kategori';
  static const String colProduk = 'produk';
  static const String colTransaksi = 'transaksi';
  static const String colDetailTransaksi = 'detail_transaksi';
  static const String colPersediaanBahan = 'persediaan_bahan';
  static const String subColMutasi = 'mutasi';
  static const String colAuditLogs = 'audit_logs';

  // Default QRIS Merchant Payload Prefix (Static Merchant ID placeholder for store config)
  static const String defaultQrisMerchantName = 'SIMPAG AYAM GORENG';
  static const String defaultQrisMerchantId = 'ID102000012345678';

  // Low stock alert thresholds
  static const double defaultMinStockThreshold = 5.0;
  static const int maxSyncRetryCount = 5;
}
