import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../config/constants.dart';

/// Floating action dock for an active call: mute, camera toggle, screen
/// share, switch camera, raise hand, reactions, and leave. Purely
/// presentational — `call_screen.dart` wires each callback to
/// `call_provider`'s methods so this widget stays easy to preview/reuse.
class ControlPanelWidget extends StatelessWidget {
  const ControlPanelWidget({
    super.key,
    required this.isMuted,
    required this.isCameraOn,
    required this.isScreenSharing,
    required this.isHandRaised,
    required this.onToggleMute,
    required this.onToggleCamera,
    required this.onToggleScreenShare,
    required this.onToggleRaiseHand,
    required this.onSendReaction,
    required this.onSwitchCamera,
    required this.onLeave,
    required this.onOpenChat,
    required this.onOpenParticipants,
    this.unreadChatCount = 0,
  });

  final bool isMuted;
  final bool isCameraOn;
  final bool isScreenSharing;
  final bool isHandRaised;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleCamera;
  final VoidCallback onToggleScreenShare;
  final VoidCallback onToggleRaiseHand;
  final ValueChanged<String> onSendReaction;
  final VoidCallback onSwitchCamera;
  final VoidCallback onLeave;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenParticipants;
  final int unreadChatCount;

  Future<void> _showReactionPicker(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF15171F),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: AppConstants.allowedReactions.map((emoji) {
              return InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () {
                  onSendReaction(emoji);
                  Navigator.pop(sheetContext);
                },
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(emoji, style: const TextStyle(fontSize: 28)),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF15171F).withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ControlButton(
                    icon: isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    isActive: isMuted,
                    onPressed: onToggleMute,
                    tooltip: isMuted ? 'Unmute' : 'Mute',
                  ),
                  const SizedBox(width: 8),
                  _ControlButton(
                    icon: isCameraOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
                    isActive: !isCameraOn,
                    onPressed: onToggleCamera,
                    tooltip: isCameraOn ? 'Turn off camera' : 'Turn on camera',
                  ),
                  const SizedBox(width: 8),
                  _ControlButton(
                    icon: Icons.cameraswitch_rounded,
                    isActive: false,
                    onPressed: onSwitchCamera,
                    tooltip: 'Switch camera',
                  ),
                  const SizedBox(width: 8),
                  _ControlButton(
                    icon: isScreenSharing ? Icons.stop_screen_share_rounded : Icons.screen_share_rounded,
                    isActive: isScreenSharing,
                    onPressed: onToggleScreenShare,
                    tooltip: isScreenSharing ? 'Stop sharing' : 'Share screen',
                  ),
                  const SizedBox(width: 8),
                  _ControlButton(
                    icon: Icons.back_hand_rounded,
                    isActive: isHandRaised,
                    onPressed: onToggleRaiseHand,
                    tooltip: isHandRaised ? 'Lower hand' : 'Raise hand',
                  ),
                  const SizedBox(width: 8),
                  _ControlButton(
                    icon: Icons.emoji_emotions_rounded,
                    isActive: false,
                    onPressed: () => _showReactionPicker(context),
                    tooltip: 'Send a reaction',
                  ),
                  const SizedBox(width: 8),
                  _ControlButton(
                    icon: Icons.people_alt_rounded,
                    isActive: false,
                    onPressed: onOpenParticipants,
                    tooltip: 'Participants',
                  ),
                  const SizedBox(width: 8),
                  _ControlButton(
                    icon: Icons.chat_bubble_rounded,
                    isActive: false,
                    onPressed: onOpenChat,
                    tooltip: 'Chat',
                    badgeCount: unreadChatCount,
                  ),
                  const SizedBox(width: 8),
                  _ControlButton(
                    icon: Icons.call_end_rounded,
                    isActive: false,
                    isDanger: true,
                    onPressed: onLeave,
                    tooltip: 'Leave call',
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

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.isActive,
    required this.onPressed,
    required this.tooltip,
    this.isDanger = false,
    this.badgeCount = 0,
  });

  final IconData icon;
  final bool isActive;
  final bool isDanger;
  final VoidCallback onPressed;
  final String tooltip;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    final Color iconColor;
    if (isDanger) {
      bgColor = const Color(0xFFF04848);
      iconColor = Colors.white;
    } else if (isActive) {
      bgColor = Colors.white;
      iconColor = const Color(0xFF111319);
    } else {
      bgColor = Colors.white.withValues(alpha: 0.1);
      iconColor = Colors.white;
    }

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: isDanger ? 56 : 50,
              height: 50,
              decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
              child: Icon(icon, color: iconColor, size: 21),
            ),
            if (badgeCount > 0)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  decoration: const BoxDecoration(color: Color(0xFFF04848), shape: BoxShape.circle),
                  child: Text(
                    badgeCount > 9 ? '9+' : '$badgeCount',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

