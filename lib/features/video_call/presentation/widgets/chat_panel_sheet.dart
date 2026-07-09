import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/call_provider.dart';

/// Modal bottom sheet showing in-call chat history plus a composer, wired
/// live to `call_provider`'s `chatMessages`/`sendChatMessage` via Riverpod
/// (not a static snapshot — `showModalBottomSheet`'s builder only runs
/// once, so without watching the provider directly, messages that arrive
/// while the sheet is open wouldn't appear until it's reopened). A bottom
/// sheet (rather than a persistent side panel, as the web client uses)
/// fits mobile's narrower viewport better and matches how Discord/Zoom
/// mobile present in-call chat.
class ChatPanelSheet extends ConsumerStatefulWidget {
  const ChatPanelSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ChatPanelSheet(),
    );
  }

  @override
  ConsumerState<ChatPanelSheet> createState() => _ChatPanelSheetState();
}

class _ChatPanelSheetState extends ConsumerState<ChatPanelSheet> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleSend() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    ref.read(callProvider.notifier).sendChatMessage(text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(callProvider.select((s) => s.chatMessages));
    final localParticipantId = ref.watch(callProvider.select((s) => s.localParticipantId));

    ref.listen(callProvider.select((s) => s.chatMessages.length), (_, __) {
      if (!_scrollController.hasClients) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    });

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: FractionallySizedBox(
        heightFactor: 0.75,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFF15171F),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(999)),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Text('Chat', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const Divider(height: 1, color: Colors.white12),
              Expanded(
                child: messages.isEmpty
                    ? const Center(
                        child: Text('No messages yet — say hello.', style: TextStyle(color: Colors.white38, fontSize: 13)),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final msg = messages[index];
                          final isLocal = msg.userId == localParticipantId;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isLocal ? 'You' : msg.username,
                                  style: TextStyle(
                                    color: isLocal ? const Color(0xFF5865F2) : Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(msg.message, style: const TextStyle(color: Colors.white70, fontSize: 13.5)),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          maxLength: 2000,
                          buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                          decoration: InputDecoration(
                            hintText: 'Message everyone…',
                            hintStyle: const TextStyle(color: Colors.white38),
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.06),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(999),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          onSubmitted: (_) => _handleSend(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _handleSend,
                        style: IconButton.styleFrom(backgroundColor: const Color(0xFF5865F2)),
                        icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
