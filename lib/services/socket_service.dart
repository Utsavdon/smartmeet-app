import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../config/app_config.dart';
import '../core/utils/logger.dart';
import 'storage_service.dart';

/// Typed wrapper around `socket_io_client`, matching the event contract the
/// backend exposes:
///
///   room:join, room:leave, room:update-participants, room:participant-presence,
///   webrtc:offer, webrtc:answer, webrtc:ice-candidate, webrtc:connection-quality,
///   chat:message, error:disconnect-reason, system:reconnect-required
///
/// `SocketService` never touches Riverpod state directly — it exposes broadcast
/// streams that `call_provider` / `connection_service` subscribe to, keeping
/// this class UI-framework agnostic and easy to reason about in isolation.
class SocketService {
  SocketService({required this.storageService});

  final StorageService storageService;
  io.Socket? _socket;

  final StreamController<Map<String, dynamic>> _roomUpdateController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _presenceController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _offerController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _answerController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _iceCandidateController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _connectionQualityController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _chatMessageController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<String> _disconnectReasonController = StreamController<String>.broadcast();
  final StreamController<void> _reconnectRequiredController = StreamController<void>.broadcast();
  final StreamController<bool> _connectionStateController = StreamController<bool>.broadcast();
  final StreamController<Map<String, dynamic>> _kickedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _forceMutedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _reactionController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get onRoomUpdateParticipants => _roomUpdateController.stream;
  Stream<Map<String, dynamic>> get onParticipantPresence => _presenceController.stream;
  Stream<Map<String, dynamic>> get onOffer => _offerController.stream;
  Stream<Map<String, dynamic>> get onAnswer => _answerController.stream;
  Stream<Map<String, dynamic>> get onIceCandidate => _iceCandidateController.stream;
  Stream<Map<String, dynamic>> get onConnectionQuality => _connectionQualityController.stream;
  Stream<Map<String, dynamic>> get onChatMessage => _chatMessageController.stream;
  Stream<String> get onDisconnectReason => _disconnectReasonController.stream;
  Stream<void> get onReconnectRequired => _reconnectRequiredController.stream;
  Stream<bool> get onConnectionStateChanged => _connectionStateController.stream;
  Stream<Map<String, dynamic>> get onKicked => _kickedController.stream;
  Stream<Map<String, dynamic>> get onForceMuted => _forceMutedController.stream;
  Stream<Map<String, dynamic>> get onReaction => _reactionController.stream;

  bool get isConnected => _socket?.connected ?? false;

  /// Establishes the socket connection, authenticated with the current
  /// access token. Safe to call again after a manual disconnect.
  void connect() {
    if (_socket != null && _socket!.connected) return;

    final token = storageService.accessToken;
    _socket = io.io(
      AppConfig.instance.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .disableReconnection() // reconnection orchestrated by ConnectionService instead
          .build(),
    );

    _registerListeners();
    _socket!.connect();
  }

  void _registerListeners() {
    final socket = _socket;
    if (socket == null) return;

    socket.onConnect((_) {
      AppLogger.info('Socket connected');
      _connectionStateController.add(true);
    });

    socket.onDisconnect((_) {
      AppLogger.warning('Socket disconnected');
      _connectionStateController.add(false);
    });

    socket.onConnectError((error) {
      AppLogger.error('Socket connect error', error: error);
      _connectionStateController.add(false);
    });

    socket.on('room:update-participants', (data) {
      _roomUpdateController.add(_unwrap(data));
    });

    socket.on('room:participant-presence', (data) {
      _presenceController.add(_unwrap(data));
    });

    socket.on('webrtc:offer', (data) {
      _offerController.add(_unwrap(data));
    });

    socket.on('webrtc:answer', (data) {
      _answerController.add(_unwrap(data));
    });

    socket.on('webrtc:ice-candidate', (data) {
      _iceCandidateController.add(_unwrap(data));
    });

    socket.on('webrtc:connection-quality', (data) {
      _connectionQualityController.add(_unwrap(data));
    });

    socket.on('chat:message', (data) {
      _chatMessageController.add(_unwrap(data));
    });

    socket.on('error:disconnect-reason', (data) {
      final reason = _unwrap(data)['reason'] as String? ?? 'Unknown error';
      AppLogger.warning('Server sent disconnect reason: $reason');
      _disconnectReasonController.add(reason);
    });

    socket.on('system:reconnect-required', (_) {
      AppLogger.warning('Server requested a hard reconnect');
      _reconnectRequiredController.add(null);
    });

    socket.on('room:kicked', (data) {
      _kickedController.add(_unwrap(data));
    });

    socket.on('room:force-muted', (data) {
      _forceMutedController.add(_unwrap(data));
    });

    socket.on('room:reaction', (data) {
      _reactionController.add(_unwrap(data));
    });
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  /// Every server -> client event is wrapped by the backend in the envelope
  /// `{ event, data, timestamp }` (see backend/src/sockets/index.js for the
  /// documented convention) so downstream consumers only ever see the actual
  /// event fields, not the transport envelope.
  Map<String, dynamic> _unwrap(dynamic raw) {
    final map = _asMap(raw);
    final inner = map['data'];
    if (inner is Map) return _asMap(inner);
    return map;
  }

  // ---- Emitters ----

  void joinRoom(String roomId, {required String userId, required String displayName}) {
    _socket?.emit('room:join', {
      'roomId': roomId,
      'userId': userId,
      'displayName': displayName,
    });
  }

  void leaveRoom(String roomId) {
    _socket?.emit('room:leave', {'roomId': roomId});
  }

  /// Publishes a local presence change (mute/camera/speaking) so other
  /// participants' tiles update via the same `room:participant-presence`
  /// event we listen for on [onParticipantPresence].
  void sendPresenceUpdate({
    required String roomId,
    bool? isMuted,
    bool? isCameraOn,
    bool? isSpeaking,
    bool? isHandRaised,
  }) {
    _socket?.emit('room:participant-presence', {
      'roomId': roomId,
      if (isMuted != null) 'isMuted': isMuted,
      if (isCameraOn != null) 'isCameraOn': isCameraOn,
      if (isSpeaking != null) 'isSpeaking': isSpeaking,
      if (isHandRaised != null) 'isHandRaised': isHandRaised,
    });
  }

  void sendReaction({required String roomId, required String emoji}) {
    _socket?.emit('room:reaction', {'roomId': roomId, 'emoji': emoji});
  }

  /// [toSocketId] must be the recipient's live Socket.io socket id (as
  /// surfaced via `room:update-participants`/`room:participant-presence`'s
  /// `socketId` field) — the backend relays these by socket id, not user id.
  void sendOffer({
    required String roomId,
    required String toSocketId,
    required Map<String, dynamic> sdp,
  }) {
    _socket?.emit('webrtc:offer', {
      'roomId': roomId,
      'toSocketId': toSocketId,
      'sdp': sdp,
    });
  }

  void sendAnswer({
    required String roomId,
    required String toSocketId,
    required Map<String, dynamic> sdp,
  }) {
    _socket?.emit('webrtc:answer', {
      'roomId': roomId,
      'toSocketId': toSocketId,
      'sdp': sdp,
    });
  }

  void sendIceCandidate({
    required String roomId,
    required String toSocketId,
    required Map<String, dynamic> candidate,
  }) {
    _socket?.emit('webrtc:ice-candidate', {
      'roomId': roomId,
      'toSocketId': toSocketId,
      'candidate': candidate,
    });
  }

  /// Wire keys/units must match backend/src/sockets/signalingEvents.js's
  /// `classifyQuality(latency, packetLoss)`: `latency` in milliseconds,
  /// `packetLoss` as a 0-100 percentage (not the 0-1 ratio used internally
  /// by [ConnectionQualityMapper]).
  void sendConnectionQuality({
    required String roomId,
    required double latencyMs,
    required double packetLossRatio,
  }) {
    _socket?.emit('webrtc:connection-quality', {
      'roomId': roomId,
      'latency': latencyMs,
      'packetLoss': packetLossRatio * 100,
    });
  }

  void sendChatMessage({required String roomId, required String message}) {
    _socket?.emit('chat:message', {
      'roomId': roomId,
      'message': message,
    });
  }

  void sendHostMuteParticipant({required String roomId, required String targetUserId}) {
    _socket?.emit('room:host-mute-participant', {
      'roomId': roomId,
      'targetUserId': targetUserId,
    });
  }

  void sendHostKickParticipant({required String roomId, required String targetUserId}) {
    _socket?.emit('room:host-kick-participant', {
      'roomId': roomId,
      'targetUserId': targetUserId,
    });
  }

  void disconnect() {
    _socket?.disconnect();
  }

  void dispose() {
    _socket?.dispose();
    _roomUpdateController.close();
    _presenceController.close();
    _offerController.close();
    _answerController.close();
    _iceCandidateController.close();
    _connectionQualityController.close();
    _chatMessageController.close();
    _disconnectReasonController.close();
    _reconnectRequiredController.close();
    _connectionStateController.close();
    _kickedController.close();
    _forceMutedController.close();
    _reactionController.close();
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR SOCKET_SERVICE:
// 1. Buffer/queue outbound emits (chat, ICE candidates) made while disconnected and
//    flush them on reconnect instead of silently dropping them.
// 2. Add heartbeat/ping-latency measurement over the existing socket to feed
//    ConnectionQualityMapper without waiting on WebRTC getStats() alone.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Medium
