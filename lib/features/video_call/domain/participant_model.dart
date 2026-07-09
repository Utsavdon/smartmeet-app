import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../../config/constants.dart';
import '../../../core/utils/connection_quality.dart';

/// In-call representation of a single participant (local or remote),
/// combining room-membership metadata (role, mute/camera flags synced over
/// sockets) with the live [MediaStream] once WebRTC negotiation completes.
class ParticipantModel {
  const ParticipantModel({
    required this.id,
    required this.displayName,
    required this.role,
    this.isLocal = false,
    this.isMuted = false,
    this.isCameraOn = true,
    this.connectionQuality = ConnectionQuality.good,
    this.stream,
    this.isSpeaking = false,
    this.peerConnectionState,
    this.isHandRaised = false,
  });

  final String id;
  final String displayName;
  final ParticipantRole role;
  final bool isLocal;
  final bool isMuted;
  final bool isCameraOn;
  final ConnectionQuality connectionQuality;
  final MediaStream? stream;
  final bool isSpeaking;
  final bool isHandRaised;
  /// Live RTCPeerConnection state for this remote peer, used to show a
  /// "Reconnecting…" indicator distinct from connectionQuality (which only
  /// reflects a *healthy* connection's latency/loss). Null for the local
  /// participant (no peer connection to itself) and before negotiation starts.
  final RTCPeerConnectionState? peerConnectionState;

  ParticipantModel copyWith({
    String? displayName,
    ParticipantRole? role,
    bool? isMuted,
    bool? isCameraOn,
    ConnectionQuality? connectionQuality,
    MediaStream? stream,
    bool clearStream = false,
    bool? isSpeaking,
    RTCPeerConnectionState? peerConnectionState,
    bool? isHandRaised,
  }) {
    return ParticipantModel(
      id: id,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      isLocal: isLocal,
      isMuted: isMuted ?? this.isMuted,
      isCameraOn: isCameraOn ?? this.isCameraOn,
      connectionQuality: connectionQuality ?? this.connectionQuality,
      stream: clearStream ? null : (stream ?? this.stream),
      isSpeaking: isSpeaking ?? this.isSpeaking,
      peerConnectionState: peerConnectionState ?? this.peerConnectionState,
      isHandRaised: isHandRaised ?? this.isHandRaised,
    );
  }
}
