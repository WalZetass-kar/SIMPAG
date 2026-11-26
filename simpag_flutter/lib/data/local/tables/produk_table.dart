import 'package:drift/drift.dart';

class ProdukTable extends Table {
  @override
  String get tableName => 'produk';

  TextColumn get idProduk => text()();
  TextColumn get idKategori => text()();
  TextColumn get namaProduk => text()();
  IntColumn get hargaJual => integer()();
  IntColumn get stokProduk => integer()();
  TextColumn get statusProduk => text()(); // tersedia | habis | nonaktif

  // Technical sync metadata
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get createdBy => text()();
  TextColumn get syncStatus => text()();
  TextColumn get deviceId => text()();
  TextColumn get operationId => text()();

  @override
  Set<Column<Object>> get primaryKey => {idProduk};
}
