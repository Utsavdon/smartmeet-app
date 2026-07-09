import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';

enum PermissionUiState { checking, granted, denied, permanentlyDenied }

class CallSetupState {
  const CallSetupState({
    this.permissionState = PermissionUiState.checking,
    this.previewReady = false,
    this.previewMuted = false,
    this.previewCameraOn = true,
    this.isJoining = false,
    this.previewError,
  });

  final PermissionUiState permissionState;
  final bool previewReady;
  final bool previewMuted;
  final bool previewCameraOn;
  final bool isJoining;
  /// Set when camera/mic acquisition throws; consumed once via `ref.listen`
  /// in the screen to show a SnackBar, then cleared.
  final String? previewError;

  CallSetupState copyWith({
    PermissionUiState? permissionState,
    bool? previewReady,
    bool? previewMuted,
    bool? previewCameraOn,
    bool? isJoining,
    String? previewError,
    bool clearPreviewError = false,
  }) {
    return CallSetupState(
      permissionState: permissionState ?? this.permissionState,
      previewReady: previewReady ?? this.previewReady,
      previewMuted: previewMuted ?? this.previewMuted,
      previewCameraOn: previewCameraOn ?? this.previewCameraOn,
      isJoining: isJoining ?? this.isJoining,
      previewError: clearPreviewError ? null : (previewError ?? this.previewError),
    );
  }
}

/// Owns CallSetupScreen's permission-request flow and local media preview.
/// Mirrors what the screen's `State` used to hold, but as a Riverpod
/// `.autoDispose` notifier: [previewRenderer]/[previewStream] are plain
/// (non-serializable, not directly "watched") fields — same rationale as
/// `CallNotifier` holding `WebRTCService` — while everything the UI actually
/// reacts to lives in [CallSetupState].
class CallSetupNotifier extends StateNotifier<CallSetupState> {
  CallSetupNotifier() : super(const CallSetupState()) {
    requestPermissions();
  }

  RTCVideoRenderer? previewRenderer;
  MediaStream? previewStream;

  Future<void> requestPermissions() async {
    final statuses = await [Permission.camera, Permission.microphone].request();
    final cameraStatus = statuses[Permission.camera] ?? PermissionStatus.denied;
    final micStatus = statuses[Permission.microphone] ?? PermissionStatus.denied;

    if (cameraStatus.isGranted && micStatus.isGranted) {
      state = state.copyWith(permissionState: PermissionUiState.granted);
      await _startPreview();
    } else if (cameraStatus.isPermanentlyDenied || micStatus.isPermanentlyDenied) {
      state = state.copyWith(permissionState: PermissionUiState.permanentlyDenied);
    } else {
      state = state.copyWith(permissionState: PermissionUiState.denied);
    }
  }

  Future<void> _startPreview() async {
    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': {'facingMode': 'user'},
      });
      final renderer = RTCVideoRenderer();
      await renderer.initialize();
      renderer.srcObject = stream;
      // Mirroring is a property of the RTCVideoView widget (see the screen's
      // build() method), not of RTCVideoRenderer itself.
      previewStream = stream;
      previewRenderer = renderer;
      state = state.copyWith(previewReady: true);
    } catch (e) {
      state = state.copyWith(previewError: 'Could not access camera/microphone: $e');
    }
  }

  void consumePreviewError() {
    state = state.copyWith(clearPreviewError: true);
  }

  void toggleMic() {
    final next = !state.previewMuted;
    state = state.copyWith(previewMuted: next);
    previewStream?.getAudioTracks().forEach((t) => t.enabled = !next);
  }

  void toggleCamera() {
    final next = !state.previewCameraOn;
    state = state.copyWith(previewCameraOn: next);
    previewStream?.getVideoTracks().forEach((t) => t.enabled = next);
  }

  void setJoining(bool value) {
    state = state.copyWith(isJoining: value);
  }

  Future<void> disposePreview() async {
    final stream = previewStream;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        await track.stop();
      }
      await stream.dispose();
    }
    await previewRenderer?.dispose();
    previewStream = null;
    previewRenderer = null;
  }

  @override
  void dispose() {
    disposePreview();
    super.dispose();
  }
}

final callSetupProvider = StateNotifierProvider.autoDispose<CallSetupNotifier, CallSetupState>(
  (ref) => CallSetupNotifier(),
);
