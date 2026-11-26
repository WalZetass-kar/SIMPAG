# SIMPAG — Sistem Informasi Manajemen Penjualan Ayam Goreng (Flutter Offline-First)

Aplikasi Android **Flutter + Dart** berarsitektur **Clean Architecture**, **Riverpod**, **GoRouter**, **Drift (SQLite)**, dan **Firebase** (Authentication, Cloud Firestore, Security Rules, Storage, App Check, dan Firebase AI Logic).

## Struktur Proyek (`simpag_flutter/`)
- `lib/core/` — Konstanta, Role & Enum, Theme Material 3 (`#781F35`, `#541426`, `#F7F5F2`, `#FFFFFF`, `#252525`), Formatter Rupiah/Tanggal, Network Connectivity.
- `lib/domain/entities/` — 6 Entitas utama SRS (`pengguna`, `kategori`, `produk`, `transaksi`, `detail_transaksi`, `persediaan_bahan`) + `MutasiPersediaan` + `SyncMetadata`.
- `lib/data/local/` — Schema & database **Drift (SQLite)** termasuk tabel outbox `sync_queue` dan `audit_logs`.
- `lib/data/sync/sync_engine.dart` — Mesin sinkronisasi offline-first (outbox FIFO idempoten dengan `operationId`, `runTransaction` Firestore, listener realtime, rekonsiliasi LWW).
- `lib/data/repositories/` — Repository untuk Auth, Produk & Kategori, Transaksi & Pembatalan, Persediaan & Mutasi, Laporan Keuangan, dan Manajemen Pengguna.
- `lib/data/services/` — Secure Session Storage, Struk PDF/Share, Ekspor Laporan PDF & Excel (`.xlsx`), Backup JSON & Storage, serta Asisten AI Gemini (`firebase_ai`).
- `lib/presentation/` — Riverpod Providers, Widget bersama, dan seluruh 17 halaman UI.
- `firestore.rules` & `firestore.indexes.json` — Aturan keamanan default-deny RBAC.

## Langkah Menjalankan di VS Code / Android Studio

1. **Masuk ke folder proyek Flutter:**
   ```bash
   cd simpag_flutter
   ```

2. **Install dependencies & generate kode Drift (`app_database.g.dart`):**
   ```bash
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   ```

3. **Konfigurasi Firebase (`flutterfire configure`):**
   - Pastikan proyek Firebase sudah dibuat di Firebase Console.
   - Aktifkan layanan berikut di Firebase Console:
     - **Authentication**: Provider **Email/Password**
     - **Cloud Firestore**
     - **Firebase Storage**
     - **Firebase App Check** (Play Integrity untuk release, Debug provider untuk pengembangan)
     - **Firebase AI Logic (Gemini API)**
   - Jalankan:
     ```bash
     dart pub global activate flutterfire_cli
     flutterfire configure
     ```
     Perintah ini akan mengisi `lib/firebase_options.dart` dan menempatkan `android/app/google-services.json`.

4. **Deploy Security Rules & Indexes:**
   ```bash
   firebase deploy --only firestore:rules,firestore:indexes
   ```

5. **Buat Akun Admin Pertama (Bootstrap Awal):**
   Karena `firestore.rules` menerapkan prinsip *zero-trust* (pengguna biasa tidak bisa membuat atau mengubah perannya sendiri menjadi `admin`):
   - Buat 1 akun pertama di **Firebase Console -> Authentication** (mis. `admin@simpag.id`).
   - Salin `UID` akun tersebut, lalu buat dokumen pada koleksi `pengguna/{UID}` di **Cloud Firestore** dengan field:
     - `id_pengguna`: `"{UID}"`
     - `nama_pengguna`: `"Pemilik Usaha"`
     - `username`: `"admin"`
     - `email`: `"admin@simpag.id"`
     - `peran`: `"admin"`
     - `status_akun`: `"aktif"`
     - `createdAt`, `updatedAt`: Server Timestamp
     - `createdBy`: `"{UID}"`
     - `syncStatus`: `"synced"`
     - `deviceId`: `"CONSOLE"`
     - `operationId`: `"init-admin"`
   - Setelah itu, Admin dapat login di aplikasi dan menambahkan akun Kasir & Bagian Persediaan langsung dari menu **Manajemen Pengguna**.

6. **Jalankan Pengujian & Build APK:**
   ```bash
   flutter analyze
   flutter test
   flutter build apk --release
   ```
