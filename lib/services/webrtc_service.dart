import 'dart:async';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../config/constants.dart';
import '../core/errors/exceptions.dart';
import '../core/utils/logger.dart';

/// Snapshot of a single remote peer's WebRTC connection, keyed by
/// participant id. `call_provider` maps these onto participant tiles.
class PeerConnectionEntry {
  PeerConnectionEntry({
    required this.participantId,
    required this.connection,
    this.remoteStream,
  });

  final String participantId;
  final RTCPeerConnection connection;
  MediaStream? remoteStream;

  /// True while our own createOffer()/setLocalDescription() is in flight —
  /// used by the perfect-negotiation glare check in [WebRTCService.handleRemoteOffer].
  bool makingOffer = false;
  /// True when we deliberately dropped an incoming offer because we're the
  /// "impolite" side of a collision.
  bool ignoreOffer = false;
}

/// Owns all `flutter_webrtc` primitives: local media capture, one
/// `RTCPeerConnection` per remote participant (mesh topology, suitable for
/// small rooms), and renegotiation via SDP offer/answer + trickle ICE.
///
/// This class does not know about Socket.IO — `call_provider` glues
/// `WebRTCService` callbacks to `SocketService` emitters, keeping each
/// service independently testable.
class WebRTCService {
  WebRTCService();

  MediaStream? _localStream;
  MediaStream? get localStream => _localStream;

  final Map<String, PeerConnectionEntry> _peers = {};
  Map<String, PeerConnectionEntry> get peers => Map.unmodifiable(_peers);

  bool _audioEnabled = true;
  bool _videoEnabled = true;
  bool get isAudioEnabled => _audioEnabled;
  bool get isVideoEnabled => _videoEnabled;

  bool _isScreenSharing = false;
  bool get isScreenSharing => _isScreenSharing;
  MediaStream? _cameraStreamBeforeScreenShare;
  MediaStream? _screenStream;

  /// Fired whenever a local ICE candidate is generated and needs to be sent
  /// over the signaling channel to [participantId].
  void Function(String participantId, RTCIceCandidate candidate)? onLocalIceCandidate;

  /// Fired whenever a local SDP offer has been created for [participantId]
  /// and needs to be sent over the signaling channel.
  void Function(String participantId, RTCSessionDescription offer)? onLocalOffer;

  /// Fired whenever a local SDP answer has been created for [participantId].
  void Function(String participantId, RTCSessionDescription answer)? onLocalAnswer;

  /// Fired when a remote track arrives for [participantId].
  void Function(String participantId, MediaStream stream)? onRemoteStream;

  /// Fired when the ICE/peer connection state changes, so the UI can render
  /// a per-tile connection indicator.
  void Function(String participantId, RTCPeerConnectionState state)? onPeerConnectionState;

  /// Fired when the OS/browser ends screen capture via its native "Stop
  /// sharing" affordance, rather than our own [toggleScreenShare] call —
  /// lets the UI stay in sync with capture state it didn't itself change.
  void Function()? onScreenShareEnded;

  Map<String, dynamic> get _rtcConfiguration => {
        'iceServers': AppConstants.iceServers,
        'sdpSemantics': 'unified-plan',
      };

  static const Map<String, dynamic> _mediaConstraints = {
    'audio': true,
    'video': {
      'facingMode': 'user',
      'width': {'ideal': 1280},
      'height': {'ideal': 720},
      'frameRate': {'ideal': 30},
    },
  };

  /// Requests camera + microphone and starts local media capture. Must be
  /// called (successfully) before joining a room. Throws [WebRTCException]
  /// if the platform denies access or no devices are available.
  Future<MediaStream> initLocalMedia() async {
    try {
      final stream = await navigator.mediaDevices.getUserMedia(_mediaConstraints);
      _localStream = stream;
      return stream;
    } catch (e) {
      AppLogger.error('Failed to acquire local media', error: e);
      throw WebRTCException('Could not access camera/microphone: $e');
    }
  }

  /// Creates (or returns the existing) peer connection for [participantId]
  /// and attaches local tracks to it.
  Future<RTCPeerConnection> _getOrCreatePeerConnection(String participantId) async {
    final existing = _peers[participantId];
    if (existing != null) return existing.connection;

    final connection = await createPeerConnection(_rtcConfiguration);
    final entry = PeerConnectionEntry(participantId: participantId, connection: connection);
    _peers[participantId] = entry;

    final localStream = _localStream;
    if (localStream != null) {
      for (final track in localStream.getTracks()) {
        await connection.addTrack(track, localStream);
      }
    }

    connection.onIceCandidate = (candidate) {
      if (candidate.candidate != null) {
        onLocalIceCandidate?.call(participantId, candidate);
      }
    };

    connection.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        entry.remoteStream = event.streams.first;
        onRemoteStream?.call(participantId, event.streams.first);
      }
    };

    connection.onConnectionState = (state) {
      AppLogger.debug('Peer $participantId connection state: $state');
      onPeerConnectionState?.call(participantId, state);
    };

    connection.onIceConnectionState = (state) {
      AppLogger.debug('Peer $participantId ICE state: $state');
    };

    return connection;
  }

  /// Called when we (as the newer joiner, or the party designated to
  /// initiate) need to create an offer for a newly-discovered participant.
  Future<void> createOfferFor(String participantId) async {
    final connection = await _getOrCreatePeerConnection(participantId);
    final entry = _peers[participantId]!;
    try {
      entry.makingOffer = true;
      final offer = await connection.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': true,
      });
      await connection.setLocalDescription(offer);
      onLocalOffer?.call(participantId, offer);
    } finally {
      entry.makingOffer = false;
    }
  }

  /// Handles an incoming offer using the "perfect negotiation" pattern: if
  /// both sides happen to send an offer at once (glare — e.g. two people
  /// joining a room in the same roster-broadcast window, each treating the
  /// other as a newcomer to offer to), a deterministic "polite" side rolls
  /// back its own in-flight offer and accepts the incoming one instead,
  /// while the "impolite" side ignores the incoming offer and lets its own
  /// proceed. [isPolite] is decided by the caller (call_provider) by
  /// comparing user ids, so both sides independently agree on who yields.
  Future<void> handleRemoteOffer(String participantId, RTCSessionDescription offer, {bool isPolite = true}) async {
    final connection = await _getOrCreatePeerConnection(participantId);
    final entry = _peers[participantId]!;

    final signalingState = connection.signalingState;
    final offerCollision =
        entry.makingOffer || (signalingState != null && signalingState != RTCSignalingState.RTCSignalingStateStable);
    entry.ignoreOffer = !isPolite && offerCollision;
    if (entry.ignoreOffer) return;

    if (offerCollision) {
      await connection.setLocalDescription(RTCSessionDescription(null, 'rollback'));
    }
    await connection.setRemoteDescription(offer);
    final answer = await connection.createAnswer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': true,
    });
    await connection.setLocalDescription(answer);
    onLocalAnswer?.call(participantId, answer);
  }

  /// Handles an incoming answer to an offer we previously sent.
  Future<void> handleRemoteAnswer(String participantId, RTCSessionDescription answer) async {
    final entry = _peers[participantId];
    if (entry == null) {
      AppLogger.warning('Received answer for unknown participant $participantId');
      return;
    }
    // A stray answer to an offer we rolled back (lost a glare collision) —
    // signalingState will no longer be 'have-local-offer'; applying it
    // would throw, so drop it instead.
    if (entry.connection.signalingState != RTCSignalingState.RTCSignalingStateHaveLocalOffer) {
      return;
    }
    await entry.connection.setRemoteDescription(answer);
  }

  /// Handles a trickled remote ICE candidate.
  Future<void> handleRemoteIceCandidate(String participantId, RTCIceCandidate candidate) async {
    final entry = _peers[participantId];
    if (entry == null) {
      AppLogger.warning('Received ICE candidate for unknown participant $participantId');
      return;
    }
    try {
      await entry.connection.addCandidate(candidate);
    } catch (e) {
      // Candidates arriving before the remote description is set (a race
      // during renegotiation) are expected and safe to drop.
      AppLogger.debug('Failed to add ICE candidate for $participantId: $e');
    }
  }

  /// Tears down and removes the peer connection for a participant who left.
  Future<void> removePeer(String participantId) async {
    final entry = _peers.remove(participantId);
    await entry?.connection.close();
  }

  // ---- Local media controls ----

  Future<void> toggleAudio() async {
    _audioEnabled = !_audioEnabled;
    _localStream?.getAudioTracks().forEach((track) => track.enabled = _audioEnabled);
  }

  /// Forces the mic off regardless of its current state — used for a
  /// server-issued moderation mute, which the client must not be able to
  /// silently ignore by racing its own toggle.
  void forceMuteLocal() {
    _audioEnabled = false;
    _localStream?.getAudioTracks().forEach((track) => track.enabled = false);
  }

  Future<void> toggleVideo() async {
    _videoEnabled = !_videoEnabled;
    _localStream?.getVideoTracks().forEach((track) => track.enabled = _videoEnabled);
  }

  /// Switches between the mesh's camera track and a screen-capture track,
  /// replacing the outgoing video track on every existing peer connection
  /// via `RTCRtpSender.replaceTrack` (no renegotiation required).
  Future<void> toggleScreenShare() async {
    if (_isScreenSharing) {
      await _stopScreenShare();
    } else {
      await _startScreenShare();
    }
  }

  Future<void> _startScreenShare() async {
    try {
      final screenStream = await navigator.mediaDevices.getDisplayMedia({'video': true, 'audio': false});
      final screenTrack = screenStream.getVideoTracks().first;

      _screenStream = screenStream;
      _cameraStreamBeforeScreenShare = _localStream;

      for (final entry in _peers.values) {
        final senders = await entry.connection.getSenders();
        for (final sender in senders) {
          if (sender.track?.kind == 'video') {
            await sender.replaceTrack(screenTrack);
          }
        }
      }

      screenTrack.onEnded = () {
        // Handles the OS-level "Stop sharing" affordance, which ends
        // capture without going through our own toggleScreenShare() call.
        _stopScreenShare();
        onScreenShareEnded?.call();
      };

      _isScreenSharing = true;
    } catch (e) {
      AppLogger.error('Failed to start screen share', error: e);
      throw WebRTCException('Could not start screen sharing: $e');
    }
  }

  Future<void> _stopScreenShare() async {
    final cameraStream = _cameraStreamBeforeScreenShare ?? _localStream;
    final cameraTrack = cameraStream?.getVideoTracks().isNotEmpty == true
        ? cameraStream!.getVideoTracks().first
        : null;

    if (cameraTrack != null) {
      for (final entry in _peers.values) {
        final senders = await entry.connection.getSenders();
        for (final sender in senders) {
          if (sender.track?.kind == 'video') {
            await sender.replaceTrack(cameraTrack);
          }
        }
      }
    }

    // Without this, the OS/browser's screen-capture indicator (and the
    // actual capture itself) kept running until the whole call ended,
    // regardless of the user tapping "Stop sharing" — replaceTrack() only
    // changes what's sent to peers, it doesn't stop the source track.
    final screenStream = _screenStream;
    if (screenStream != null) {
      for (final track in screenStream.getTracks()) {
        await track.stop();
      }
      await screenStream.dispose();
    }
    _screenStream = null;
    _cameraStreamBeforeScreenShare = null;
    _isScreenSharing = false;
  }

  Future<void> switchCamera() async {
    final videoTrack = _localStream?.getVideoTracks().isNotEmpty == true
        ? _localStream!.getVideoTracks().first
        : null;
    if (videoTrack != null) {
      await Helper.switchCamera(videoTrack);
    }
  }

  /// Retrieves raw WebRTC stats for [participantId]'s connection, used by
  /// `metrics_provider` to compute latency/packet-loss for the quality mapper.
  Future<List<StatsReport>> getStatsFor(String participantId) async {
    final entry = _peers[participantId];
    if (entry == null) return [];
    return entry.connection.getStats();
  }

  Future<void> disposeAll() async {
    for (final entry in _peers.values) {
      await entry.connection.close();
    }
    _peers.clear();

    final screenStream = _screenStream;
    if (screenStream != null) {
      for (final track in screenStream.getTracks()) {
        await track.stop();
      }
      await screenStream.dispose();
      _screenStream = null;
    }
    _cameraStreamBeforeScreenShare = null;
    _isScreenSharing = false;

    final stream = _localStream;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        await track.stop();
      }
      await stream.dispose();
      _localStream = null;
    }
  }

  /// Restarts ICE for a peer whose connection has entered `failed` (e.g. a
  /// NAT rebind after a network switch) without tearing down and losing the
  /// rest of the negotiated session.
  Future<void> restartIceFor(String participantId) async {
    final entry = _peers[participantId];
    if (entry == null) return;
    try {
      final offer = await entry.connection.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': true,
        'iceRestart': true,
      });
      await entry.connection.setLocalDescription(offer);
      onLocalOffer?.call(participantId, offer);
    } catch (e) {
      AppLogger.warning('ICE restart failed for $participantId: $e');
    }
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR WEBRTC_SERVICE:
// 1. Mesh topology (one RTCPeerConnection per remote peer) scales poorly past ~6
//    participants — migrate to an SFU (e.g. mediasoup/LiveKit) once room sizes grow,
//    so each client uploads once instead of N times.
// 2. Implement native background noise cancellation via a platform channel to each
//    platform's audio APIs (Android AcousticEchoCanceler/NoiseSuppressor,
//    iOS AVAudioSession voice-processing), since flutter_webrtc only exposes basic
//    echoCancellation constraints and not dedicated ML noise suppression.
// 3. Drive adaptive bitrate by calling RTCRtpSender.setParameters with encoding
//    maxBitrate/maxFramerate tied to ConnectionQualityMapper output, so poor
//    connections automatically degrade video before audio suffers.
// PRIORITY: High
// IMPLEMENTATION_EFFORT: High
// IMPACT: High
