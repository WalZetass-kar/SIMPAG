import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formatter.dart';
import '../../providers/ai_provider.dart';

class AiAssistantScreen extends ConsumerStatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  ConsumerState<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends ConsumerState<AiAssistantScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    await ref.read(aiChatControllerProvider.notifier).sendMessage(text);
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(aiChatControllerProvider);

    return Column(
      children: [
        Container(
          color: AppColors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome, color: AppColors.maroon, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Asisten Operasional SIMPAG',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    Text(
                      'Didukung Gemini via Firebase AI Logic',
                      style:
                          TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              FilterChip(
                label: const Text('Deep Thinking'),
                avatar: const Icon(Icons.psychology_outlined, size: 16),
                selected: chatState.useDeepThinking,
                onSelected: (v) => ref
                    .read(aiChatControllerProvider.notifier)
                    .toggleDeepThinking(v),
              ),
              IconButton(
                tooltip: 'Reset percakapan',
                icon: const Icon(Icons.refresh),
                onPressed: () => ref
                    .read(aiChatControllerProvider.notifier)
                    .clearConversation(),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            controller: _scrollCtrl,
            padding: const EdgeInsets.all(16),
            itemCount:
                chatState.messages.length + (chatState.isStreaming ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == chatState.messages.length && chatState.isStreaming) {
                return _MessageBubble(
                  isUser: false,
                  text: chatState.streamingText.isEmpty
                      ? 'Sedang menganalisis data operasional...'
                      : chatState.streamingText,
                  timestamp: DateTime.now(),
                  isDeepThinking: chatState.useDeepThinking,
                );
              }
              final msg = chatState.messages[index];
              return _MessageBubble(
                isUser: msg.isUser,
                text: msg.text,
                timestamp: msg.timestamp,
                isDeepThinking: msg.isDeepThinking,
              );
            },
          ),
        ),
        if (chatState.errorMessage != null)
          Container(
            width: double.infinity,
            color: AppColors.errorBg,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              chatState.errorMessage!,
              style: const TextStyle(color: AppColors.error, fontSize: 12.5),
            ),
          ),
        Container(
          color: AppColors.white,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      hintText:
                          'Tanyakan omzet, stok bahan, atau rekomendasi modal...',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: chatState.isStreaming ? null : _send,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.all(12),
                  ),
                  child: chatState.isStreaming
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.isDeepThinking = false,
  });

  final bool isUser;
  final String text;
  final DateTime timestamp;
  final bool isDeepThinking;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        decoration: BoxDecoration(
          color: isUser ? AppColors.maroon : AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: isUser ? null : Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser && isDeepThinking)
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  'Mode Deep Thinking (gemini-4-carbon)',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.maroon,
                  ),
                ),
              ),
            SelectableText(
              text,
              style: TextStyle(
                color: isUser ? AppColors.white : AppColors.charcoal,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              DateFormatter.formatTimeOnly(timestamp),
              style: TextStyle(
                fontSize: 10,
                color: isUser
                    ? AppColors.white.withValues(alpha: 0.75)
                    : AppColors.textSubtle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
