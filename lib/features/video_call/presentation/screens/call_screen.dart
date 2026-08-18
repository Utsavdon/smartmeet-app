import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/providers/service_providers.dart';
import '../../../../core/theme/colors.dart';
import '../../../../services/connection_service.dart';
import '../../providers/call_provider.dart';
import '../../providers/metrics_provider.dart';
import '../widgets/chat_panel_sheet.dart';
import '../widgets/control_panel_widget.dart';
import '../widgets/participant_list_sheet.dart';
import '../widgets/video_grid_widget.dart';

/// Defensive fallback for a user landing on `/call/:roomId` directly (e.g. a
/// deep link) without going through CallSetupScreen first: joins here
/// instead of showing a blank grid. Runs once per mount — the same timing
/// the old `initState` + `addPostFrameCallback` gave it — since
/// `FutureProvider.autoDispose.family` only re-invokes when first watched
/// (or after being invalidated/torn down and re-watched).
final _callScreenJoinFallbackProvider =
    FutureProvider.autoDispose.family<void, String>((ref, roomId) async {
  final callState = ref.read(callProvider);
  if (callState.phase != CallConnectionPhase.active) {
    await ref.read(callProvider.notifier).joinCall(roomId);
  }
});

class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({super.key, required this.roomId});

  final String roomId;

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  int _lastReadChatCount = 0;

  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    await ref.read(callProvider.notifier).leaveCall();
    if (context.mounted) context.go('/home');
  }

  void _openChat() {
    setState(
        () => _lastReadChatCount = ref.read(callProvider).chatMessages.length);
    ChatPanelSheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(_callScreenJoinFallbackProvider(widget.roomId));
    final callState = ref.watch(callProvider);
    // Keep metrics polling alive for the duration of the call by watching it
    // here; call_provider itself is created lazily when this screen (or
    // call_setup_screen before it) first reads `callProvider`.
    ref.watch(metricsProvider);
    // _connectionStatusProvider is a StreamProvider, so watching it yields an
    // AsyncValue<ConnectionStatus> — unwrap it, defaulting to `connected` so
    // the banner doesn't flash on the stream's initial "loading" tick.
    final connectionStatus = ref.watch(_connectionStatusProvider).valueOrNull ??
        ConnectionStatus.connected;

    final participants = callState.participants.values.toList()
      ..sort((a, b) => a.isLocal ? 1 : (b.isLocal ? -1 : 0));
    final unreadChatCount =
        (callState.chatMessages.length - _lastReadChatCount).clamp(0, 99);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop) await _leave(context, ref);
      },
      child: Scaffold(
        backgroundColor: AppColors.callBackground,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.8),
              radius: 1.4,
              colors: [Color(0x80141620), AppColors.callBackground],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                if (connectionStatus == ConnectionStatus.reconnecting ||
                    connectionStatus == ConnectionStatus.disconnected)
                  _ReconnectingBanner(status: connectionStatus)
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _ParticipantCountChip(count: participants.length),
                  ),
                Expanded(
                  child: callState.phase == CallConnectionPhase.joining
                      ? const Center(
                          child: CircularProgressIndicator(color: Colors.white))
                      : VideoGridWidget(participants: participants),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  child: ControlPanelWidget(
                    isMuted: callState.isMuted,
                    isCameraOn: callState.isCameraOn,
                    isScreenSharing: callState.isScreenSharing,
                    isHandRaised:
                        callState.localParticipant?.isHandRaised ?? false,
                    onToggleMute: () =>
                        ref.read(callProvider.notifier).toggleMute(),
                    onToggleCamera: () =>
                        ref.read(callProvider.notifier).toggleCamera(),
                    onToggleScreenShare: () =>
                        ref.read(callProvider.notifier).toggleScreenShare(),
                    onToggleRaiseHand: () =>
                        ref.read(callProvider.notifier).toggleRaiseHand(),
                    onSendReaction: (emoji) =>
                        ref.read(callProvider.notifier).sendReaction(emoji),
                    onSwitchCamera: () =>
                        ref.read(webrtcServiceProvider).switchCamera(),
                    onLeave: () => _leave(context, ref),
                    onOpenChat: _openChat,
                    onOpenParticipants: () =>
                        ParticipantListSheet.show(context),
                    unreadChatCount: unreadChatCount,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Exposes the app-wide [ConnectionService] status as a stream provider so
/// this screen can render a reconnecting banner without polling.
final _connectionStatusProvider = StreamProvider<ConnectionStatus>((ref) {
  final service = ref.watch(connectionServiceProvider);
  return service.onStatusChanged;
});

class _ParticipantCountChip extends StatelessWidget {
  const _ParticipantCountChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.people_outline_rounded,
              size: 13, color: Colors.white70),
          const SizedBox(width: 6),
          Text('$count',
              style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _ReconnectingBanner extends StatelessWidget {
  const _ReconnectingBanner({required this.status});

  final ConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: status == ConnectionStatus.disconnected
          ? Colors.red.shade800
          : Colors.orange.shade800,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child:
                CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Text(
            status == ConnectionStatus.disconnected
                ? 'Connection lost — waiting for network'
                : 'Reconnecting…',
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR CALL_SCREEN:
// 1. Auto-detect speaking from per-participant audio-level stats (WebRTC getStats()
//    audio-level metrics) and feed it into presence updates, rather than relying solely
//    on whatever isSpeaking value the server relays from other clients' self-reports.
// 2. Add an in-call chat panel wired to socket_service's chat:message stream —
//    currently chat events are received by the service but never surfaced in the UI.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Medium
