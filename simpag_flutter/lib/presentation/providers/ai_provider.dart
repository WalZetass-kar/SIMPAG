import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/id_generator.dart';
import '../../data/services/ai_assistant_service.dart';
import 'core_providers.dart';
import 'persediaan_provider.dart';
import 'produk_provider.dart';
import 'transaksi_provider.dart';

class AiChatState {
  const AiChatState({
    required this.messages,
    this.isStreaming = false,
    this.streamingText = '',
    this.useDeepThinking = false,
    this.errorMessage,
  });

  final List<AiChatMessage> messages;
  final bool isStreaming;
  final String streamingText;
  final bool useDeepThinking;
  final String? errorMessage;

  AiChatState copyWith({
    List<AiChatMessage>? messages,
    bool? isStreaming,
    String? streamingText,
    bool? useDeepThinking,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AiChatState(
      messages: messages ?? this.messages,
      isStreaming: isStreaming ?? this.isStreaming,
      streamingText: streamingText ?? this.streamingText,
      useDeepThinking: useDeepThinking ?? this.useDeepThinking,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AiChatController extends Notifier<AiChatState> {
  @override
  AiChatState build() {
    return AiChatState(
      messages: [
        AiChatMessage(
          id: 'welcome',
          isUser: false,
          text:
              'Halo! Saya Asisten Operasional SIMPAG. Anda dapat menanyakan ringkasan omzet hari ini, status stok bahan baku menipis, atau strategi efisiensi modal ayam goreng.',
          timestamp: DateTime.now(),
        ),
      ],
    );
  }

  void toggleDeepThinking(bool value) {
    state = state.copyWith(useDeepThinking: value);
  }

  void clearConversation() {
    ref.read(aiAssistantServiceProvider).resetChat();
    state = AiChatState(
      useDeepThinking: state.useDeepThinking,
      messages: [
        AiChatMessage(
          id: IdGenerator.newUuid(),
          isUser: false,
          text: 'Percakapan baru dimulai. Ada yang ingin dianalisis hari ini?',
          timestamp: DateTime.now(),
        ),
      ],
    );
  }

  String _buildLiveBusinessContext() {
    final now = DateTime.now();
    final todayStart = DateFormatter.startOfDay(now);
    final transactions = ref.read(transaksiListProvider).valueOrNull ?? [];
    final todaySah = transactions
        .where((t) => t.isLunas && !t.tglWaktu.isBefore(todayStart))
        .toList();
    final todayOmzet =
        todaySah.fold<int>(0, (sum, t) => sum + t.totalOmset);

    final mutasi = ref.read(mutasiListProvider).valueOrNull ?? [];
    final todayModal = mutasi
        .where((m) =>
            m.jenisMutasi.value == 'stok_masuk' &&
            !m.tglPencatatan.isBefore(todayStart))
        .fold<int>(0, (sum, m) => sum + m.hargaModal);

    final lowStock = ref.read(lowStockBahanProvider);
    final products = ref.read(produkListProvider).valueOrNull ?? [];

    return '''
Tanggal: ${DateFormatter.formatFullDayDate(now)}
Omzet Penjualan Sah Hari Ini: ${CurrencyFormatter.formatRupiah(todayOmzet)} (${todaySah.length} transaksi)
Modal Pembelian Bahan Hari Ini: ${CurrencyFormatter.formatRupiah(todayModal)}
Total Produk Terdaftar: ${products.length}
Bahan Baku Menipis (${lowStock.length}): ${lowStock.isEmpty ? 'Tidak ada' : lowStock.map((e) => '${e.namaBahan} (${e.jumlah} ${e.satuan})').join(', ')}
''';
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.isStreaming) return;

    final userMsg = AiChatMessage(
      id: IdGenerator.newUuid(),
      isUser: true,
      text: text,
      timestamp: DateTime.now(),
      isDeepThinking: state.useDeepThinking,
    );

    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isStreaming: true,
      streamingText: '',
      clearError: true,
    );

    final buffer = StringBuffer();
    try {
      final stream = ref.read(aiAssistantServiceProvider).sendChatMessageStream(
            userMessage: text,
            liveBusinessContext: _buildLiveBusinessContext(),
            useDeepThinking: state.useDeepThinking,
          );

      await for (final chunk in stream) {
        buffer.write(chunk);
        state = state.copyWith(streamingText: buffer.toString());
      }

      final finalReply = buffer.toString().trim();
      if (finalReply.isEmpty) {
        throw Exception('AI tidak memberikan respons teks.');
      }

      state = state.copyWith(
        isStreaming: false,
        streamingText: '',
        messages: [
          ...state.messages,
          AiChatMessage(
            id: IdGenerator.newUuid(),
            isUser: false,
            text: finalReply,
            timestamp: DateTime.now(),
            isDeepThinking: state.useDeepThinking,
          ),
        ],
      );
    } catch (e) {
      state = state.copyWith(
        isStreaming: false,
        streamingText: '',
        errorMessage: e.toString(),
      );
    }
  }
}

final aiChatControllerProvider =
    NotifierProvider<AiChatController, AiChatState>(AiChatController.new);
