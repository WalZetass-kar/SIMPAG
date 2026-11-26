import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_roles.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/kasir_provider.dart';
import '../../widgets/empty_state_view.dart';

class PembayaranScreen extends ConsumerStatefulWidget {
  const PembayaranScreen({super.key});

  @override
  ConsumerState<PembayaranScreen> createState() => _PembayaranScreenState();
}

class _PembayaranScreenState extends ConsumerState<PembayaranScreen> {
  PaymentMethod _method = PaymentMethod.tunai;
  final _cashCtrl = TextEditingController();
  bool _qrisConfirmedByCashier = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _cashCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmPayment(int totalOmset) async {
    final paid = _method == PaymentMethod.qris
        ? totalOmset
        : CurrencyFormatter.parseRupiahInput(_cashCtrl.text);

    if (_method == PaymentMethod.tunai && paid < totalOmset) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nominal uang diterima kurang dari total tagihan.'),
        ),
      );
      return;
    }

    if (_method == PaymentMethod.qris && !_qrisConfirmedByCashier) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Centang konfirmasi pembayaran QRIS setelah mutasi diterima kasir.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final trx = await ref
          .read(checkoutControllerProvider.notifier)
          .submitPayment(metodeBayar: _method, jumlahBayar: paid);
      if (mounted) {
        context.go('/struk/${trx.idTransaksi}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final totalOmset = ref.watch(cartTotalOmsetProvider);

    if (cart.isEmpty) {
      return EmptyStateView(
        icon: Icons.payments_outlined,
        title: 'Tidak Ada Tagihan',
        message: 'Keranjang masih kosong. Pilih produk terlebih dahulu.',
        actionLabel: 'Ke Kasir',
        onAction: () => context.go('/kasir'),
      );
    }

    final cashInput = CurrencyFormatter.parseRupiahInput(_cashCtrl.text);
    final kembalian = cashInput - totalOmset;
    final quickDenominations = <int>{
      totalOmset,
      ((totalOmset / 10000).ceil() * 10000),
      50000,
      100000,
    }.where((v) => v >= totalOmset).toList()
      ..sort();

    final qrisPayload =
        '00020101021226610014ID.CO.QRIS.WWW0215${AppConstants.defaultQrisMerchantId}520458125303360540${totalOmset.toString().length}${totalOmset}5802ID5919${AppConstants.defaultQrisMerchantName}6304SIMP';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Kembali',
                        onPressed: () => context.go('/keranjang'),
                        icon: const Icon(Icons.arrow_back),
                      ),
                      const Text(
                        'Detail Pembayaran',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  const Text(
                    'Total Tagihan',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    CurrencyFormatter.formatRupiah(totalOmset),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.maroon,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Metode Pembayaran',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<PaymentMethod>(
                    segments: const [
                      ButtonSegment(
                        value: PaymentMethod.tunai,
                        icon: Icon(Icons.payments_outlined),
                        label: Text('Tunai'),
                      ),
                      ButtonSegment(
                        value: PaymentMethod.qris,
                        icon: Icon(Icons.qr_code_2),
                        label: Text('QRIS'),
                      ),
                    ],
                    selected: {_method},
                    onSelectionChanged: (set) {
                      setState(() {
                        _method = set.first;
                        _qrisConfirmedByCashier = false;
                      });
                    },
                  ),
                  const SizedBox(height: 18),
                  if (_method == PaymentMethod.tunai) ...[
                    TextField(
                      controller: _cashCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Uang Diterima (Rp)',
                        prefixText: 'Rp ',
                        hintText: 'Masukkan nominal tunai',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: quickDenominations
                          .map(
                            (val) => ActionChip(
                              label: Text(
                                val == totalOmset
                                    ? 'Uang Pas (${CurrencyFormatter.formatRupiah(val)})'
                                    : CurrencyFormatter.formatRupiah(val),
                              ),
                              onPressed: () {
                                _cashCtrl.text = val.toString();
                                setState(() {});
                              },
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: kembalian >= 0
                            ? AppColors.successBg
                            : AppColors.errorBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Kembalian',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            kembalian >= 0
                                ? CurrencyFormatter.formatRupiah(kembalian)
                                : 'Kurang ${CurrencyFormatter.formatRupiah(kembalian.abs())}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: kembalian >= 0
                                  ? AppColors.success
                                  : AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.offWhite,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'Scan QRIS untuk Membayar',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Nominal: ${CurrencyFormatter.formatRupiah(totalOmset)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.maroon,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            color: AppColors.white,
                            child: QrImageView(
                              data: qrisPayload,
                              version: QrVersions.auto,
                              size: 190,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Penting: Pembayaran QRIS belum terhubung otomatis ke payment gateway. Pastikan dana benar-benar masuk sebelum konfirmasi.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          CheckboxListTile(
                            value: _qrisConfirmedByCashier,
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Kasir telah memverifikasi bukti/notifikasi pembayaran QRIS masuk',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onChanged: (v) => setState(
                                () => _qrisConfirmedByCashier = v ?? false),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _isSubmitting ||
                            (_method == PaymentMethod.tunai && kembalian < 0) ||
                            (_method == PaymentMethod.qris &&
                                !_qrisConfirmedByCashier)
                        ? null
                        : () => _confirmPayment(totalOmset),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : Text(
                            _method == PaymentMethod.tunai
                                ? 'Bayar Sekarang'
                                : 'Konfirmasi Pembayaran QRIS',
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
