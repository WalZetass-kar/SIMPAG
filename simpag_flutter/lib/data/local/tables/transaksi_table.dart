import 'package:drift/drift.dart';

class TransaksiTable extends Table {
  @override
  String get tableName => 'transaksi';

  TextColumn get idTransaksi => text()();
  TextColumn get idPengguna => text()();
  TextColumn get namaKasir => text()();
  DateTimeColumn get tglWaktu => dateTime()();
  IntColumn get totalOmset => integer()();
  TextColumn get metodeBayar => text()(); // tunai | qris
  IntColumn get jumlahBayar => integer()();
  IntColumn get kembalian => integer()();
  TextColumn get statusTrx => text()(); // lunas | batal
  TextColumn get alasanBatal => text().nullable()();
  TextColumn get dibatalkanOleh => text().nullable()();
  DateTimeColumn get dibatalkanPada => dateTime().nullable()();

  // Technical sync metadata
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get createdBy => text()();
  TextColumn get syncStatus => text()();
  TextColumn get deviceId => text()();
  TextColumn get operationId => text()();

  @override
  Set<Column<Object>> get primaryKey => {idTransaksi};
}
