import 'package:drift/drift.dart';

class KategoriTable extends Table {
  @override
  String get tableName => 'kategori';

  TextColumn get idKategori => text()();
  TextColumn get namaKategori => text()();
  TextColumn get keterangan => text().withDefault(const Constant(''))();

  // Technical sync metadata
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get createdBy => text()();
  TextColumn get syncStatus => text()();
  TextColumn get deviceId => text()();
  TextColumn get operationId => text()();

  @override
  Set<Column<Object>> get primaryKey => {idKategori};
}
