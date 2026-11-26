import 'package:drift/drift.dart';

class DetailTransaksiTable extends Table {
  @override
  String get tableName => 'detail_transaksi';

  TextColumn get idDetail => text()();
  TextColumn get idTransaksi => text()();
  TextColumn get idProduk => text()();
  TextColumn get namaProdukSnapshot => text()();
  IntColumn get jumlahBeli => integer()();
  IntColumn get hargaSatuan => integer()();
  IntColumn get subtotal => integer()();

  // Technical sync metadata
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get createdBy => text()();
  TextColumn get syncStatus => text()();
  TextColumn get deviceId => text()();
  TextColumn get operationId => text()();

  @override
  Set<Column<Object>> get primaryKey => {idDetail};
}
