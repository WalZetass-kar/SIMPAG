import 'package:drift/drift.dart';

class PenggunaTable extends Table {
  @override
  String get tableName => 'pengguna';

  TextColumn get idPengguna => text()();
  TextColumn get namaPengguna => text()();
  TextColumn get username => text()();
  TextColumn get email => text()();
  TextColumn get peran => text()(); // admin | kasir | persediaan
  TextColumn get statusAkun => text()(); // aktif | nonaktif

  // Technical sync metadata
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get createdBy => text()();
  TextColumn get syncStatus => text()(); // synced | pending | failed | conflict
  TextColumn get deviceId => text()();
  TextColumn get operationId => text()();

  @override
  Set<Column<Object>> get primaryKey => {idPengguna};
}
