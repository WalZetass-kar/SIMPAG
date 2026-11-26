import 'dart:async';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import '../../core/errors/app_exception.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/utils/currency_formatter.dart';
import '../../domain/entities/laporan_summary.dart';
import '../../domain/entities/persediaan_bahan_entity.dart';

class AiChatMessage {
  const AiChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.isDeepThinking = false,
  });

  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final bool isDeepThinking;
}

class AiAssistantService {
  AiAssistantService({
    required ConnectivityService connectivity,
    bool firebaseInitialized = true,
  })  : _connectivity = connectivity,
        _firebaseInitialized = firebaseInitialized;

  final ConnectivityService _connectivity;
  final bool _firebaseInitialized;

  ChatSession? _activeChat;

  static const String _systemPrompt =
      'Anda adalah Asisten Manajemen Operasional SIMPAG (Sistem Informasi Manajemen Penjualan Ayam Goreng). '
      'Jawab dalam Bahasa Indonesia yang ringkas, profesional, berbasis data aktual restoran yang diberikan di konteks, '
      'dan jangan pernah mengarang angka yang tidak ada di data. Fokus pada strategi penjualan, efisiensi stok bahan baku '
      '(ayam, cabe, minyak, bumbu, tepung), pengendalian biaya modal, serta keamanan operasional kasir.';

  GenerativeModel _buildChatModel() {
    final ai = FirebaseAI.googleAI(appCheck: FirebaseAppCheck.instance);
    return ai.generativeModel(
      model: 'gemini-4-hydrogen',
      systemInstruction: Content.system(_systemPrompt),
    );
  }

  /// High Thinking model for complex financial & stock reasoning.
  /// Uses gemini-4-carbon with ThinkingLevel.high and NO maxOutputTokens.
  GenerativeModel _buildDeepThinkingModel() {
    final ai = FirebaseAI.googleAI(appCheck: FirebaseAppCheck.instance);
    return ai.generativeModel(
      model: 'gemini-4-carbon',
      systemInstruction: Content.system(_systemPrompt),
      generationConfig: GenerationConfig(
        thinkingConfig: ThinkingConfig(
          thinkingLevel: ThinkingLevel.high,
        ),
      ),
    );
  }

  Future<void> _ensureReady() async {
    if (!_firebaseInitialized) {
      throw AppException(
        'Firebase belum dikonfigurasi. Jalankan flutterfire configure untuk mengaktifkan Asisten AI Gemini.',
      );
    }
    if (!await _connectivity.isOnline()) {
      throw AppException(
        'Perangkat sedang offline. Fitur Asisten AI membutuhkan koneksi internet, sedangkan operasional POS & stok tetap berjalan normal secara lokal.',
      );
    }
  }

  void resetChat() {
    _activeChat = null;
  }

  Stream<String> sendChatMessageStream({
    required String userMessage,
    required String liveBusinessContext,
    bool useDeepThinking = false,
  }) async* {
    await _ensureReady();

    final prompt =
        '[DATA AKTUAL SAAT INI]\n$liveBusinessContext\n\n[PERTANYAAN PENGGUNA]\n$userMessage';

    if (useDeepThinking) {
      final deepModel = _buildDeepThinkingModel();
      final responseStream = deepModel
          .generateContentStream([Content.text(prompt)])
          .timeout(const Duration(seconds: 60));
      await for (final chunk in responseStream) {
        final text = chunk.text;
        if (text != null && text.isNotEmpty) yield text;
      }
      return;
    }

    _activeChat ??= _buildChatModel().startChat();
    final responseStream = _activeChat!
        .sendMessageStream(Content.text(prompt))
        .timeout(const Duration(seconds: 60));
    await for (final chunk in responseStream) {
      final text = chunk.text;
      if (text != null && text.isNotEmpty) yield text;
    }
  }

  /// Runs a structured deep analysis on Financial Report & Inventory Alerts
  Future<String> analyzeFinancialReport({
    required LaporanSummary summary,
    required List<PersediaanBahanEntity> lowStockItems,
  }) async {
    await _ensureReady();

    final lowStockDesc = lowStockItems.isEmpty
        ? 'Tidak ada bahan baku yang berada di bawah batas minimum.'
        : lowStockItems
            .map((b) =>
                '- ${b.namaBahan}: sisa ${b.jumlah} ${b.satuan} (batas min: ${b.stokMinimum} ${b.satuan})')
            .join('\n');

    final prompt = '''
Lakukan analisis mendalam terhadap performa usaha ayam goreng SIMPAG pada periode ini berdasarkan data aktual berikut:
- Total Omzet Penjualan Sah: ${CurrencyFormatter.formatRupiah(summary.totalOmzetSah)}
- Total Modal Persediaan Tercatat: ${CurrencyFormatter.formatRupiah(summary.totalModalPersediaan)}
- Estimasi Laba (Omzet - Modal): ${CurrencyFormatter.formatRupiah(summary.estimasiLaba)}
- Jumlah Transaksi Sah: ${summary.jumlahTransaksiSah}
- Jumlah Transaksi Batal: ${summary.jumlahTransaksiBatal}
- Total Produk Terjual: ${summary.totalProdukTerjual} item

Status Bahan Baku Menipis:
$lowStockDesc

Berikan:
1. Evaluasi rasio modal terhadap omzet dan kesehatan margin kotor.
2. Rekomendasi prioritas belanja bahan baku dan pengendalian pemborosan.
3. Catatan risiko pembatalan transaksi atau celah operasional yang perlu dipantau pemilik usaha.
''';

    final model = _buildDeepThinkingModel();
    final response = await model
        .generateContent([Content.text(prompt)])
        .timeout(const Duration(seconds: 60));
    final text = response.text;
    if (text == null || text.trim().isEmpty) {
      throw AppException('Model AI tidak mengembalikan hasil analisis.');
    }
    return text;
  }
}
