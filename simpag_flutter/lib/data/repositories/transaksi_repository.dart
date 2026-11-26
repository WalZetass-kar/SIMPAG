import 'dart:convert';
import 'package:drift/drift.dart';

import '../../core/constants/app_roles.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/id_generator.dart';
import '../../domain/entities/cart_item.dart';
import '../../domain/entities/transaksi_entity.dart';
import '../local/app_database.dart';
import '../services/secure_session_service.dart';
import '../sync/sync_engine.dart';

class TransaksiRepository {
  TransaksiRepository({
    required AppDatabase db,
    required SecureSessionService sessionService,
    required SyncEngine syncEngine,
  })  : _db = db,
        _sessionService = sessionService,
        _syncEngine = syncEngine;

  final AppDatabase _db;
  final SecureSessionService _sessionService;
  final SyncEngine _syncEngine;

  Stream<List<TransaksiEntity>> watchAllTransaksi() => _db.watchAllTransaksi();

  Future<TransaksiEntity?> getById(String idTransaksi) =>
      _db.getTransaksiWithDetails(idTransaksi);

  /// Creates a confirmed sales transaction offline-first in local SQLite,
  /// enforces BR-01, BR-02, BR-04, and queues an idempotent Firestore sync operation.
  Future<TransaksiEntity> createTransaction({
    required List<CartItem> items,
    required PaymentMethod metodeBayar,
    required int jumlahBayar,
    required String actorUid,
    required String actorName,
  }) async {
    if (items.isEmpty) {
      throw BusinessRuleException('Keranjang belanja masih kosong.');
    }

    // Recompute totals authoritatively from persisted product prices (BR-02)
    int computedTotalOmset = 0;
    final validatedLines = <({ProdukTableData product, int qty, int subtotal})>[];

    for (final item in items) {
      if (item.quantity <= 0) {
        throw BusinessRuleException(
            'Jumlah pembelian ${item.produk.namaProduk} harus minimal 1.');
      }
      final latestProduct = await (_db.select(_db.produkTable)
            ..where((t) => t.idProduk.equals(item.produk.idProduk)))
          .getSingleOrNull();
      if (latestProduct == null) {
        throw BusinessRuleException(
            'Produk ${item.produk.namaProduk} tidak ditemukan.');
      }
      if (latestProduct.statusProduk == ProductStatus.nonaktif.value) {
        throw BusinessRuleException(
            'Produk ${latestProduct.namaProduk} sedang dinonaktifkan.');
      }
      // BR-04: Never allow negative stock
      if (latestProduct.stokProduk < item.quantity) {
        throw BusinessRuleException(
          'Stok ${latestProduct.namaProduk} tidak mencukupi (tersisa ${latestProduct.stokProduk}).',
        );
      }

      final subtotal = item.quantity * latestProduct.hargaJual;
      computedTotalOmset += subtotal;
      validatedLines.add((
        product: latestProduct,
        qty: item.quantity,
        subtotal: subtotal,
      ));
    }

    final actualPaid =
        metodeBayar == PaymentMethod.qris ? computedTotalOmset : jumlahBayar;
    if (actualPaid < computedTotalOmset) {
      throw BusinessRuleException(
        'Nominal pembayaran (${actualPaid}) kurang dari total tagihan ($computedTotalOmset).',
      );
    }
    final kembalian = actualPaid - computedTotalOmset;

    final now = DateTime.now();
    final trxId = IdGenerator.newTransactionCode(now);
    final opId = IdGenerator.newOperationId();
    final deviceId = await _sessionService.getOrCreateDeviceId();

    final detailPayloads = <Map<String, dynamic>>[];

    await _db.transaction(() async {
      await _db.into(_db.transaksiTable).insert(
            TransaksiTableCompanion.insert(
              idTransaksi: trxId,
              idPengguna: actorUid,
              namaKasir: actorName,
              tglWaktu: now,
              totalOmset: computedTotalOmset,
              metodeBayar: metodeBayar.value,
              jumlahBayar: actualPaid,
              kembalian: kembalian,
              statusTrx: TransactionStatus.lunas.value,
              createdAt: now,
              updatedAt: now,
              createdBy: actorUid,
              syncStatus: SyncStatus.pending.value,
              deviceId: deviceId,
              operationId: opId,
            ),
          );

      for (final line in validatedLines) {
        final detailId = IdGenerator.newUuid();
        await _db.into(_db.detailTransaksiTable).insert(
              DetailTransaksiTableCompanion.insert(
                idDetail: detailId,
                idTransaksi: trxId,
                idProduk: line.product.idProduk,
                namaProdukSnapshot: line.product.namaProduk,
                jumlahBeli: line.qty,
                hargaSatuan: line.product.hargaJual,
                subtotal: line.subtotal,
                createdAt: now,
                updatedAt: now,
                createdBy: actorUid,
                syncStatus: SyncStatus.pending.value,
                deviceId: deviceId,
                operationId: opId,
              ),
            );

        final nextStok = line.product.stokProduk - line.qty;
        await (_db.update(_db.produkTable)
              ..where((t) => t.idProduk.equals(line.product.idProduk)))
            .write(
          ProdukTableCompanion(
            stokProduk: Value(nextStok),
            statusProduk: Value(nextStok == 0
                ? ProductStatus.habis.value
                : ProductStatus.tersedia.value),
            updatedAt: Value(now),
            syncStatus: Value(SyncStatus.pending.value),
            operationId: Value(opId),
          ),
        );

        detailPayloads.add({
          'id_detail': detailId,
          'id_transaksi': trxId,
          'id_produk': line.product.idProduk,
          'nama_produk_snapshot': line.product.namaProduk,
          'jumlah_beli': line.qty,
          'harga_satuan': line.product.hargaJual,
          'subtotal': line.subtotal,
          'created_at_epoch': now.millisecondsSinceEpoch,
          'createdBy': actorUid,
          'deviceId': deviceId,
          'operationId': opId,
        });
      }

      await _db.into(_db.syncQueueTable).insert(
            SyncQueueTableCompanion.insert(
              operationId: opId,
              entityType: 'transaksi',
              entityId: trxId,
              action: 'create_transaction',
              payloadJson: jsonEncode({
                'transaksi': {
                  'id_transaksi': trxId,
                  'id_pengguna': actorUid,
                  'nama_kasir': actorName,
                  'tgl_waktu_epoch': now.millisecondsSinceEpoch,
                  'total_omset': computedTotalOmset,
                  'metode_bayar': metodeBayar.value,
                  'jumlah_bayar': actualPaid,
                  'kembalian': kembalian,
                  'status_trx': TransactionStatus.lunas.value,
                  'created_at_epoch': now.millisecondsSinceEpoch,
                  'createdBy': actorUid,
                  'deviceId': deviceId,
                  'operationId': opId,
                },
                'details': detailPayloads,
              }),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    await _syncEngine.syncNow();
    final created = await _db.getTransaksiWithDetails(trxId);
    if (created == null) {
      throw AppException('Transaksi tersimpan tetapi gagal dimuat.');
    }
    return created;
  }

  /// BR-05: Authorized cancellation with mandatory alasan_batal, stock restoration,
  /// exclusion from omzet, and audit log.
  Future<void> cancelTransaction({
    required String idTransaksi,
    required String alasanBatal,
    required String actorUid,
    required String actorName,
    required UserRole actorRole,
  }) async {
    final reason = alasanBatal.trim();
    if (reason.length < 5) {
      throw BusinessRuleException(
        'Alasan pembatalan wajib diisi minimal 5 karakter.',
      );
    }

    final existing = await _db.getTransaksiWithDetails(idTransaksi);
    if (existing == null) {
      throw BusinessRuleException('Transaksi tidak ditemukan.');
    }
    if (existing.isBatal) {
      throw BusinessRuleException('Transaksi ini sudah dibatalkan.');
    }

    // RBAC check: Admin can cancel any; Kasir can only cancel own transactions
    if (actorRole == UserRole.persediaan ||
        (actorRole == UserRole.kasir && existing.idPengguna != actorUid)) {
      throw BusinessRuleException(
        'Anda tidak memiliki kewenangan membatalkan transaksi ini.',
      );
    }

    final now = DateTime.now();
    final opId = IdGenerator.newOperationId();

    await _db.transaction(() async {
      await (_db.update(_db.transaksiTable)
            ..where((t) => t.idTransaksi.equals(idTransaksi)))
          .write(
        TransaksiTableCompanion(
          statusTrx: Value(TransactionStatus.batal.value),
          alasanBatal: Value(reason),
          dibatalkanOleh: Value(actorUid),
          dibatalkanPada: Value(now),
          updatedAt: Value(now),
          syncStatus: Value(SyncStatus.pending.value),
          operationId: Value(opId),
        ),
      );

      // Restore product stock consistently
      for (final d in existing.details) {
        final pRow = await (_db.select(_db.produkTable)
              ..where((t) => t.idProduk.equals(d.idProduk)))
            .getSingleOrNull();
        if (pRow != null) {
          final restored = pRow.stokProduk + d.jumlahBeli;
          await (_db.update(_db.produkTable)
                ..where((t) => t.idProduk.equals(d.idProduk)))
              .write(
            ProdukTableCompanion(
              stokProduk: Value(restored),
              statusProduk: Value(ProductStatus.tersedia.value),
              updatedAt: Value(now),
              syncStatus: Value(SyncStatus.pending.value),
              operationId: Value(opId),
            ),
          );
        }
      }

      // Local immutable audit trail
      await _db.into(_db.auditLogTable).insert(
            AuditLogTableCompanion.insert(
              logId: opId,
              idPengguna: actorUid,
              namaPengguna: actorName,
              aksi: 'PEMBATALAN_TRANSAKSI',
              entitas: 'transaksi',
              entitasId: idTransaksi,
              detail: 'Alasan: $reason',
              createdAt: now,
              syncStatus: SyncStatus.pending.value,
            ),
          );

      await _db.into(_db.syncQueueTable).insert(
            SyncQueueTableCompanion.insert(
              operationId: opId,
              entityType: 'transaksi',
              entityId: idTransaksi,
              action: 'cancel_transaction',
              payloadJson: jsonEncode({
                'id_transaksi': idTransaksi,
                'alasan_batal': reason,
                'dibatalkan_oleh': actorUid,
                'nama_pembatal': actorName,
                'operationId': opId,
                'details': existing.details
                    .map((d) => {
                          'id_produk': d.idProduk,
                          'jumlah_beli': d.jumlahBeli,
                        })
                    .toList(),
              }),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    await _syncEngine.syncNow();
  }
}
