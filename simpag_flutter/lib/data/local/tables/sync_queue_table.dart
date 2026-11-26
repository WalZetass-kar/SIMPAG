import 'package:drift/drift.dart';

class SyncQueueTable extends Table {
  @override
  String get tableName => 'sync_queue';

  TextColumn get operationId => text()();
  TextColumn get entityType => text()(); // kategori | produk | transaksi | persediaan | mutasi | pengguna | audit
  TextColumn get entityId => text()();
  TextColumn get action => text()(); // upsert | delete | create_transaction | cancel_transaction | stock_mutation
  TextColumn get payloadJson => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))(); // pending | failed | conflict
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {operationId};
}

class AuditLogTable extends Table {
  @override
  String get tableName => 'audit_logs';

  TextColumn get logId => text()();
  TextColumn get idPengguna => text()();
  TextColumn get namaPengguna => text()();
  TextColumn get aksi => text()();
  TextColumn get entitas => text()();
  TextColumn get entitasId => text()();
  TextColumn get detail => text()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get syncStatus => text()();

  @override
  Set<Column<Object>> get primaryKey => {logId};
}
