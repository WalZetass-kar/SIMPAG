import 'package:flutter_test/flutter_test.dart';
import 'package:simpag/core/constants/app_roles.dart';
import 'package:simpag/core/utils/currency_formatter.dart';
import 'package:simpag/domain/entities/cart_item.dart';
import 'package:simpag/domain/entities/laporan_summary.dart';
import 'package:simpag/domain/entities/produk_entity.dart';
import 'package:simpag/domain/entities/sync_metadata.dart';

void main() {
  final now = DateTime(2026, 11, 26);
  final syncMeta = SyncMetadata(
    createdAt: now,
    updatedAt: now,
    createdBy: 'test-user',
    syncStatus: SyncStatus.pending,
    deviceId: 'TEST-DEV',
    operationId: 'op-1',
  );

  group('SIMPAG Business Rules (SRS BR-01..BR-06)', () {
    test('BR-02: Subtotal and total use exact integer arithmetic', () {
      final ayam = ProdukEntity(
        idProduk: 'p1',
        idKategori: 'k1',
        namaProduk: 'Ayam Goreng Kampung',
        hargaJual: 18000,
        stokProduk: 20,
        statusProduk: ProductStatus.tersedia,
        sync: syncMeta,
      );
      final esTeh = ProdukEntity(
        idProduk: 'p2',
        idKategori: 'k2',
        namaProduk: 'Es Teh Manis',
        hargaJual: 5000,
        stokProduk: 30,
        statusProduk: ProductStatus.tersedia,
        sync: syncMeta,
      );

      final cart = [
        CartItem(produk: ayam, quantity: 2),
        CartItem(produk: esTeh, quantity: 3),
      ];

      expect(cart[0].subtotal, 36000);
      expect(cart[1].subtotal, 15000);
      final total = cart.fold<int>(0, (s, item) => s + item.subtotal);
      expect(total, 51000);
      expect(CurrencyFormatter.formatRupiah(total), contains('51.000'));
    });

    test('BR-06: Profit estimation equals Omzet Sah minus Modal Persediaan', () {
      final summary = LaporanSummary(
        startDate: now,
        endDate: now,
        totalOmzetSah: 5450000,
        totalModalPersediaan: 3100000,
        jumlahTransaksiSah: 128,
        jumlahTransaksiBatal: 2,
        totalProdukTerjual: 246,
        transaksiSahList: const [],
        dailySeries: const [],
      );

      expect(summary.estimasiLaba, 2350000);
    });
  });
}
