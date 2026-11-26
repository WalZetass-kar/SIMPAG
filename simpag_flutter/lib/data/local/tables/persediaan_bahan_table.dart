import 'package:drift/drift.dart';

class PersediaanBahanTable extends Table {
  @override
  String get tableName => 'persediaan_bahan';

  TextColumn get idBahan => text()();
  TextColumn get idPengguna => text()();
  TextColumn get namaBahan => text()();
  RealColumn get jumlah => real()();
  TextColumn get satuan => text()();
  RealColumn get stokMinimum => real().withDefault(const Constant(5.0))();
  TextColumn get jenisMutasi => text()(); // master | stok_masuk | pemakaian
  DateTimeColumn get tglPencatatan => dateTime()();
  IntColumn get hargaModal => integer()();

  // Technical sync metadata
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get createdBy => text()();
  TextColumn get syncStatus => text()();
  TextColumn get deviceId => text()();
  TextColumn get operationId => text()();

  @override
  Set<Column<Object>> get primaryKey => {idBahan};
}

class MutasiPersediaanTable extends Table {
  @override
  String get tableName => 'mutasi_persediaan';

  TextColumn get idMutasi => text()();
  TextColumn get idBahan => text()();
  TextColumn get idPengguna => text()();
  TextColumn get namaPengguna => text()();
  TextColumn get namaBahan => text()();
  RealColumn get jumlahMutasi => real()();
  RealColumn get saldoSebelum => real()();
  RealColumn get saldoSesudah => real()();
  TextColumn get satuan => text()();
  TextColumn get jenisMutasi => text()(); // stok_masuk | pemakaian | koreksi
  DateTimeColumn get tglPencatatan => dateTime()();
  IntColumn get hargaModal => integer()();
  TextColumn get catatan => text().withDefault(const Constant(''))();

  // Technical sync metadata
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get createdBy => text()();
  TextColumn get syncStatus => text()();
  TextColumn get deviceId => text()();
  TextColumn get operationId => text()();

  @override
  Set<Column<Object>> get primaryKey => {idMutasi};
}
