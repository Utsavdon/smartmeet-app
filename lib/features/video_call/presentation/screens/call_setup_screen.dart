import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/theme/colors.dart';
import '../../../../core/utils/extensions.dart';
import '../../providers/call_provider.dart';
import '../providers/call_setup_provider.dart';

/// Pre-join screen: requests camera + microphone permissions, shows a local
/// preview once granted, and surfaces a clear recovery path (open app
/// settings) when the user has permanently denied access.
///
/// Stateless — all of what used to be `State` fields (permission status,
/// preview renderer/stream, mute/camera toggles, join-in-progress) now
/// lives in [callSetupProvider], an `.autoDispose` notifier scoped to
/// exactly this screen's lifetime.
class CallSetupScreen extends ConsumerWidget {
  const CallSetupScreen({super.key, required this.roomId});

  final String roomId;

  Future<void> _joinCall(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(callSetupProvider.notifier);
    notifier.setJoining(true);
    await notifier.disposePreview();
    if (!context.mounted) return;

    await ref.read(callProvider.notifier).joinCall(roomId);
    if (!context.mounted) return;

    final callState = ref.read(callProvider);
    if (callState.phase == CallConnectionPhase.active) {
      context.go('/call/$roomId');
    } else {
      notifier.setJoining(false);
      context.showSnackBar(callState.errorMessage ?? 'Failed to join call',
          isError: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<CallSetupState>(callSetupProvider, (previous, next) {
      if (next.previewError != null &&
          next.previewError != previous?.previewError) {
        context.showSnackBar(next.previewError!, isError: true);
        ref.read(callSetupProvider.notifier).consumePreviewError();
      }
    });

    final state = ref.watch(callSetupProvider);
    final notifier = ref.read(callSetupProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.callBackground,
      appBar: AppBar(
        backgroundColor: AppColors.callBackground,
        foregroundColor: Colors.white,
        title: const Text('Ready to join?'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(child: _buildPreviewArea(context, state, notifier)),
              const SizedBox(height: 20),
              _buildJoinButton(context, ref, state),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewArea(
      BuildContext context, CallSetupState state, CallSetupNotifier notifier) {
    switch (state.permissionState) {
      case PermissionUiState.checking:
        return const Center(
            child: CircularProgressIndicator(color: Colors.white));
      case PermissionUiState.denied:
        return _PermissionMessage(
          icon: Icons.videocam_off_outlined,
          message: 'Camera and microphone access are required to join a call.',
          actionLabel: 'Grant access',
          onAction: notifier.requestPermissions,
        );
      case PermissionUiState.permanentlyDenied:
        return _PermissionMessage(
          icon: Icons.settings_outlined,
          message:
              'Camera/microphone access was denied. Please enable it in system settings.',
          actionLabel: 'Open settings',
          onAction: openAppSettings,
        );
      case PermissionUiState.granted:
        if (!state.previewReady || notifier.previewRenderer == null) {
          return const Center(
              child: CircularProgressIndicator(color: Colors.white));
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1A1C26), Color(0xFF0D0E13)],
                  ),
                ),
              ),
              if (state.previewCameraOn)
                RTCVideoView(
                  notifier.previewRenderer!,
                  mirror: true,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                )
              else
                const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.videocam_off_rounded,
                          color: Colors.white38, size: 40),
                      SizedBox(height: 8),
                      Text('Camera is off',
                          style:
                              TextStyle(color: Colors.white38, fontSize: 13)),
                    ],
                  ),
                ),
              Positioned(
                bottom: 14,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _FloatingRoundButton(
                          icon: state.previewMuted
                              ? Icons.mic_off_rounded
                              : Icons.mic_rounded,
                          active: state.previewMuted,
                          onTap: notifier.toggleMic,
                        ),
                        const SizedBox(width: 10),
                        _FloatingRoundButton(
                          icon: state.previewCameraOn
                              ? Icons.videocam_rounded
                              : Icons.videocam_off_rounded,
                          active: !state.previewCameraOn,
                          onTap: notifier.toggleCamera,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildJoinButton(
      BuildContext context, WidgetRef ref, CallSetupState state) {
    final canJoin = state.permissionState == PermissionUiState.granted;
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed:
            canJoin && !state.isJoining ? () => _joinCall(context, ref) : null,
        icon: state.isJoining
            ? const SizedBox.shrink()
            : const Icon(Icons.arrow_forward_rounded, size: 18),
        label: state.isJoining
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2.4, color: Colors.white),
              )
            : const Text('Join now'),
      ),
    );
  }
}

class _FloatingRoundButton extends StatelessWidget {
  const _FloatingRoundButton(
      {required this.icon, required this.active, required this.onTap});

  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active ? Colors.white : Colors.white.withValues(alpha: 0.14),
        ),
        child: Icon(icon,
            size: 19, color: active ? const Color(0xFF111319) : Colors.white),
      ),
    );
  }
}

class _PermissionMessage extends StatelessWidget {
  const _PermissionMessage({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final String actionLabel;
  final Future<void> Function() onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Colors.white54),
            const SizedBox(height: 16),
            Text(message,
                style: const TextStyle(color: Colors.white70),
                textAlign: TextAlign.center),
            const SizedBox(height: 20),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR CALL_SETUP_SCREEN:
// 1. Reuse the preview MediaStream directly as the call's initial local stream
//    (pass it into WebRTCService) instead of disposing and re-acquiring on join,
//    to avoid a visible camera flicker/re-init at the moment of joining.
// 2. Add a device picker (front/back camera, input microphone) sourced from
//    navigator.mediaDevices.enumerateDevices() for multi-camera devices.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Medium
