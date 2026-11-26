import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/connectivity_service.dart';
import '../../data/local/app_database.dart';
import '../../data/services/ai_assistant_service.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/receipt_pdf_service.dart';
import '../../data/services/report_export_service.dart';
import '../../data/services/secure_session_service.dart';
import '../../data/sync/sync_engine.dart';

final firebaseInitializedProvider = Provider<bool>((ref) => false);

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  return ConnectivityService();
});

final secureSessionServiceProvider = Provider<SecureSessionService>((ref) {
  return SecureSessionService();
});

final firestoreProvider = Provider<FirebaseFirestore?>((ref) {
  if (!ref.watch(firebaseInitializedProvider)) return null;
  return FirebaseFirestore.instance;
});

final firebaseAuthProvider = Provider<FirebaseAuth?>((ref) {
  if (!ref.watch(firebaseInitializedProvider)) return null;
  return FirebaseAuth.instance;
});

final firebaseStorageProvider = Provider<FirebaseStorage?>((ref) {
  if (!ref.watch(firebaseInitializedProvider)) return null;
  return FirebaseStorage.instance;
});

final syncEngineProvider = Provider<SyncEngine>((ref) {
  final engine = SyncEngine(
    db: ref.watch(appDatabaseProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    sessionService: ref.watch(secureSessionServiceProvider),
    firestore: ref.watch(firestoreProvider),
  );
  ref.onDispose(() => engine.dispose());
  return engine;
});

final syncStateProvider = StreamProvider<SyncStateSnapshot>((ref) {
  return ref.watch(syncEngineProvider).watchState();
});

final receiptPdfServiceProvider = Provider<ReceiptPdfService>((ref) {
  return ReceiptPdfService();
});

final reportExportServiceProvider = Provider<ReportExportService>((ref) {
  return ReportExportService();
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    db: ref.watch(appDatabaseProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    storage: ref.watch(firebaseStorageProvider),
  );
});

final aiAssistantServiceProvider = Provider<AiAssistantService>((ref) {
  return AiAssistantService(
    connectivity: ref.watch(connectivityServiceProvider),
    firebaseInitialized: ref.watch(firebaseInitializedProvider),
  );
});
