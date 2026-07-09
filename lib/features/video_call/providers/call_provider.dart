import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter_background/flutter_background.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../../config/constants.dart';
import '../../../core/errors/exceptions.dart';
import '../../../core/providers/service_providers.dart';
import '../../../core/utils/connection_quality.dart';
import '../../../core/utils/logger.dart';
import '../../../services/analytics_service.dart';
import '../../../services/connection_service.dart';
import '../../../services/socket_service.dart';
import '../../../services/storage_service.dart';
import '../../../services/webrtc_service.dart';
import '../data/repositories/call_repository.dart';
import '../domain/active_reaction.dart';
import '../domain/chat_message_model.dart';
import '../domain/participant_model.dart';

final callRepositoryProvider = Provider<CallRepository>((ref) {
  return CallRepository(apiService: ref.watch(apiServiceProvider));
});

enum CallConnectionPhase { idle, joining, active, leaving, error }

class CallState {
  const CallState({
    this.roomId,
    this.phase = CallConnectionPhase.idle,
    this.participants = const {},
    this.localParticipantId,
    this.isScreenSharing = false,
    this.errorMessage,
    this.startedAt,
    this.chatMessages = const [],
    this.reactions = const [],
  });

  final String? roomId;
  final CallConnectionPhase phase;
  final Map<String, ParticipantModel> participants;
  final String? localParticipantId;
  final bool isScreenSharing;
  final String? errorMessage;
  final DateTime? startedAt;
  final List<ChatMessageModel> chatMessages;
  final List<ActiveReaction> reactions;

  ParticipantModel? get localParticipant =>
      localParticipantId != null ? participants[localParticipantId] : null;

  List<ParticipantModel> get remoteParticipants =>
      participants.values.where((p) => !p.isLocal).toList(growable: false);

  bool get isMuted => localParticipant?.isMuted ?? false;
  bool get isCameraOn => localParticipant?.isCameraOn ?? true;
  bool get isLocalHostOrModerator =>
      localParticipant?.role == ParticipantRole.host || localParticipant?.role == ParticipantRole.moderator;

  CallState copyWith({
    String? roomId,
    CallConnectionPhase? phase,
    Map<String, ParticipantModel>? participants,
    String? localParticipantId,
    bool? isScreenSharing,
    String? errorMessage,
    bool clearError = false,
    DateTime? startedAt,
    List<ChatMessageModel>? chatMessages,
    List<ActiveReaction>? reactions,
  }) {
    return CallState(
      roomId: roomId ?? this.roomId,
      phase: phase ?? this.phase,
      participants: participants ?? this.participants,
      localParticipantId: localParticipantId ?? this.localParticipantId,
      isScreenSharing: isScreenSharing ?? this.isScreenSharing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      startedAt: startedAt ?? this.startedAt,
      chatMessages: chatMessages ?? this.chatMessages,
      reactions: reactions ?? this.reactions,
    );
  }
}

/// Orchestrates a single active call: joins the room over REST, connects
/// WebRTC media, wires signaling through [SocketService], and exposes a flat
/// participant map that `call_screen`, `video_grid_widget`,
/// `control_panel_widget`, and `participant_tile_widget` all read from.
class CallNotifier extends StateNotifier<CallState> {
  CallNotifier({
    required this.callRepository,
    required this.socketService,
    required this.webrtcService,
    required this.storageService,
    required this.analyticsService,
    required this.connectionService,
  }) : super(const CallState());

  final CallRepository callRepository;
  final SocketService socketService;
  final WebRTCService webrtcService;
  final StorageService storageService;
  final AnalyticsService analyticsService;
  final ConnectionService connectionService;

  StreamSubscription? _roomUpdateSub;
  StreamSubscription? _presenceSub;
  StreamSubscription? _offerSub;
  StreamSubscription? _answerSub;
  StreamSubscription? _iceSub;
  StreamSubscription? _qualitySub;
  StreamSubscription? _chatSub;
  StreamSubscription? _kickedSub;
  StreamSubscription? _forceMutedSub;
  StreamSubscription? _reactionSub;
  StreamSubscription<ConnectionStatus>? _connectionStatusSub;

  /// True once we've reached `connected` at least once during this call —
  /// distinguishes the initial connect (handled by joinCall itself) from a
  /// genuine reconnect (handled by [_handleReconnected]).
  bool _hasConnectedOnce = false;

  /// The backend addresses WebRTC signaling by live Socket.io socket id, not
  /// by user id (a user could have multiple sockets/devices). This map is
  /// kept up to date from `room:update-participants`'s `socketId` field,
  /// `room:participant-presence` events, and every inbound signaling message
  /// (which carries both `fromUserId` and `fromSocketId`), and is consulted
  /// whenever we need to address an outbound offer/answer/ICE candidate to a
  /// participant we only know by user id.
  final Map<String, String> _socketIdByUserId = {};

  Future<void> joinCall(String roomId, {String? password}) async {
    state = state.copyWith(
      roomId: roomId,
      phase: CallConnectionPhase.joining,
      clearError: true,
    );

    try {
      await callRepository.joinRoom(roomId, password: password);

      final localUserId = storageService.userId ?? 'local-${DateTime.now().microsecondsSinceEpoch}';
      final localDisplayName = storageService.userDisplayName ?? 'You';

      final localStream = await webrtcService.initLocalMedia();

      final localParticipant = ParticipantModel(
        id: localUserId,
        displayName: localDisplayName,
        role: ParticipantRole.participant,
        isLocal: true,
        stream: localStream,
      );

      state = state.copyWith(
        localParticipantId: localUserId,
        participants: {localUserId: localParticipant},
        startedAt: DateTime.now(),
      );

      _wireWebRtcCallbacks(roomId);
      _wireSocketListeners(roomId);

      _hasConnectedOnce = false;
      _wireConnectionStatusListener(roomId);
      if (!socketService.isConnected) {
        connectionService.connect();
      }
      socketService.joinRoom(roomId, userId: localUserId, displayName: localDisplayName);

      state = state.copyWith(phase: CallConnectionPhase.active);
      analyticsService.trackCallJoined(roomId, participantCount: state.participants.length);
      await _enableBackgroundExecution();
      unawaited(loadChatHistory());
    } on AppException catch (e) {
      AppLogger.error('Failed to join call', error: e);
      state = state.copyWith(phase: CallConnectionPhase.error, errorMessage: e.message);
    } catch (e) {
      AppLogger.error('Unexpected error joining call', error: e);
      state = state.copyWith(
        phase: CallConnectionPhase.error,
        errorMessage: 'Unable to join call: $e',
      );
    }
  }

  /// Keeps the socket + WebRTC connection alive when the app is backgrounded
  /// mid-call (e.g. user switches to check another app) by posting a
  /// persistent foreground-service notification on Android. iOS relies on
  /// VoIP/CallKit background modes instead, which are configured natively
  /// and out of scope for this plugin, so this is a best-effort, Android-only
  /// call that silently no-ops elsewhere.
  Future<void> _enableBackgroundExecution() async {
    if (!Platform.isAndroid) return;
    try {
      final initialized = await FlutterBackground.initialize(
        androidConfig: const FlutterBackgroundAndroidConfig(
          notificationTitle: 'SmartMeet call in progress',
          notificationText: 'Tap to return to your call',
          notificationImportance: AndroidNotificationImportance.normal,
        ),
      );
      if (initialized) {
        await FlutterBackground.enableBackgroundExecution();
      }
    } catch (e) {
      AppLogger.warning('Could not enable background execution: $e');
    }
  }

  Future<void> _disableBackgroundExecution() async {
    if (!Platform.isAndroid) return;
    try {
      if (FlutterBackground.isBackgroundExecutionEnabled) {
        await FlutterBackground.disableBackgroundExecution();
      }
    } catch (e) {
      AppLogger.warning('Could not disable background execution: $e');
    }
  }

  void _wireWebRtcCallbacks(String roomId) {
    webrtcService.onLocalIceCandidate = (participantId, candidate) {
      final toSocketId = _socketIdByUserId[participantId];
      if (toSocketId == null) {
        AppLogger.warning('No known socketId for $participantId yet; dropping ICE candidate');
        return;
      }
      socketService.sendIceCandidate(
        roomId: roomId,
        toSocketId: toSocketId,
        candidate: candidate.toMap(),
      );
    };

    webrtcService.onLocalOffer = (participantId, offer) {
      final toSocketId = _socketIdByUserId[participantId];
      if (toSocketId == null) {
        AppLogger.warning('No known socketId for $participantId yet; dropping offer');
        return;
      }
      socketService.sendOffer(
        roomId: roomId,
        toSocketId: toSocketId,
        sdp: offer.toMap(),
      );
    };

    webrtcService.onLocalAnswer = (participantId, answer) {
      final toSocketId = _socketIdByUserId[participantId];
      if (toSocketId == null) {
        AppLogger.warning('No known socketId for $participantId yet; dropping answer');
        return;
      }
      socketService.sendAnswer(
        roomId: roomId,
        toSocketId: toSocketId,
        sdp: answer.toMap(),
      );
    };

    webrtcService.onRemoteStream = (participantId, stream) {
      final existing = state.participants[participantId];
      if (existing == null) return;
      _updateParticipant(existing.copyWith(stream: stream));
    };

    webrtcService.onPeerConnectionState = (participantId, connectionState) {
      AppLogger.debug('Peer $participantId state: $connectionState');
      final existing = state.participants[participantId];
      if (existing != null) {
        _updateParticipant(existing.copyWith(peerConnectionState: connectionState));
      }
      if (connectionState == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        unawaited(webrtcService.restartIceFor(participantId));
      }
    };

    webrtcService.onScreenShareEnded = () {
      state = state.copyWith(isScreenSharing: false);
    };
  }

  void _wireSocketListeners(String roomId) {
    _roomUpdateSub = socketService.onRoomUpdateParticipants.listen((data) {
      _handleRoomUpdate(roomId, data);
    });

    _presenceSub = socketService.onParticipantPresence.listen((data) {
      _handlePresenceUpdate(data);
    });

    _offerSub = socketService.onOffer.listen((data) async {
      try {
        final fromUserId = data['fromUserId'] as String?;
        final fromSocketId = data['fromSocketId'] as String?;
        final sdpMap = data['sdp'] as Map?;
        if (fromUserId == null || fromSocketId == null || sdpMap == null) return;
        _socketIdByUserId[fromUserId] = fromSocketId;
        _ensureRemoteParticipant(fromUserId, data['displayName'] as String?);
        final offer = RTCSessionDescription(sdpMap['sdp'] as String?, sdpMap['type'] as String?);
        final localId = state.localParticipantId;
        final isPolite = localId == null || localId.compareTo(fromUserId) < 0;
        await webrtcService.handleRemoteOffer(fromUserId, offer, isPolite: isPolite);
      } catch (e) {
        // A malformed SDP or a wrong signalingState (renegotiation race)
        // should drop this one offer, not crash the stream subscription and
        // silently stop processing every future signaling event for the call.
        AppLogger.warning('Failed to handle remote offer: $e');
      }
    });

    _answerSub = socketService.onAnswer.listen((data) async {
      try {
        final fromUserId = data['fromUserId'] as String?;
        final fromSocketId = data['fromSocketId'] as String?;
        final sdpMap = data['sdp'] as Map?;
        if (fromUserId == null || sdpMap == null) return;
        if (fromSocketId != null) _socketIdByUserId[fromUserId] = fromSocketId;
        final answer = RTCSessionDescription(sdpMap['sdp'] as String?, sdpMap['type'] as String?);
        await webrtcService.handleRemoteAnswer(fromUserId, answer);
      } catch (e) {
        AppLogger.warning('Failed to handle remote answer: $e');
      }
    });

    _iceSub = socketService.onIceCandidate.listen((data) async {
      try {
        final fromUserId = data['fromUserId'] as String?;
        final candidateMap = data['candidate'] as Map?;
        if (fromUserId == null || candidateMap == null) return;
        final candidate = RTCIceCandidate(
          candidateMap['candidate'] as String?,
          candidateMap['sdpMid'] as String?,
          candidateMap['sdpMLineIndex'] as int?,
        );
        await webrtcService.handleRemoteIceCandidate(fromUserId, candidate);
      } catch (e) {
        AppLogger.warning('Failed to handle remote ICE candidate: $e');
      }
    });

    _qualitySub = socketService.onConnectionQuality.listen((data) {
      final participantId = data['userId'] as String?;
      final qualityLabel = data['quality'] as String?;
      if (participantId == null) return;
      final existing = state.participants[participantId];
      if (existing == null) return;
      _updateParticipant(
        existing.copyWith(connectionQuality: ConnectionQualityMapper.fromLabel(qualityLabel)),
      );
    });

    _chatSub = socketService.onChatMessage.listen((data) {
      state = state.copyWith(
        chatMessages: [...state.chatMessages, ChatMessageModel.fromSocketPayload(data)],
      );
    });

    _forceMutedSub = socketService.onForceMuted.listen((data) {
      final local = state.localParticipant;
      if (local == null || state.roomId == null) return;
      webrtcService.forceMuteLocal();
      _updateParticipant(local.copyWith(isMuted: true));
      socketService.sendPresenceUpdate(roomId: state.roomId!, isMuted: true);
    });

    _kickedSub = socketService.onKicked.listen((data) {
      final byUsername = data['byUsername'] as String? ?? 'the host';
      unawaited(_forceLeaveAfterKick('You were removed from the call by $byUsername.'));
    });

    _reactionSub = socketService.onReaction.listen((data) {
      final userId = data['userId'] as String?;
      final emoji = data['emoji'] as String?;
      if (userId == null || emoji == null) return;
      final id = '${DateTime.now().microsecondsSinceEpoch}-${state.reactions.length}';
      final entry = ActiveReaction(
        id: id,
        userId: userId,
        username: data['username'] as String? ?? 'Participant',
        emoji: emoji,
      );
      state = state.copyWith(reactions: [...state.reactions, entry]);
      Future.delayed(const Duration(seconds: 4), () {
        if (!mounted) return;
        state = state.copyWith(reactions: state.reactions.where((r) => r.id != id).toList());
      });
    });
  }

  void _wireConnectionStatusListener(String roomId) {
    _connectionStatusSub = connectionService.onStatusChanged.listen((status) {
      if (status == ConnectionStatus.connected) {
        if (_hasConnectedOnce) {
          _handleReconnected(roomId);
        }
        _hasConnectedOnce = true;
      }
    });
  }

  /// Our socket id changes on every reconnect, which orphans every existing
  /// RTCPeerConnection here (addressed at a socket id nobody's listening on
  /// anymore) and drops us from the server's in-memory roster for the old
  /// socket. Tears down local peer state and rejoins; existing members
  /// detect our new socketId via the resulting roster broadcast and
  /// re-offer to us (see the socketIdChanged handling in _handleRoomUpdate).
  Future<void> _handleReconnected(String roomId) async {
    AppLogger.info('Socket reconnected mid-call; rejoining room $roomId');
    for (final id in state.participants.keys) {
      if (id == state.localParticipantId) continue;
      await webrtcService.removePeer(id);
    }
    _socketIdByUserId.clear();
    final localId = state.localParticipantId;
    final displayName = state.localParticipant?.displayName ?? storageService.userDisplayName ?? 'You';
    if (localId != null) {
      socketService.joinRoom(roomId, userId: localId, displayName: displayName);
    }
  }

  Future<void> _forceLeaveAfterKick(String message) async {
    await _cancelSubscriptions();
    await webrtcService.disposeAll();
    await _disableBackgroundExecution();
    socketService.disconnect();
    _socketIdByUserId.clear();
    state = CallState(phase: CallConnectionPhase.error, errorMessage: message);
  }

  Future<void> loadChatHistory() async {
    final roomId = state.roomId;
    if (roomId == null) return;
    try {
      final history = await callRepository.getMessages(roomId);
      state = state.copyWith(chatMessages: [...history, ...state.chatMessages]);
    } catch (e) {
      // History is a nice-to-have; live messages still work without it.
      AppLogger.debug('Failed to load chat history: $e');
    }
  }

  void sendChatMessage(String message) {
    final roomId = state.roomId;
    final trimmed = message.trim();
    if (roomId == null || trimmed.isEmpty) return;
    socketService.sendChatMessage(roomId: roomId, message: trimmed);
  }

  void muteParticipant(String targetUserId) {
    final roomId = state.roomId;
    if (roomId == null) return;
    socketService.sendHostMuteParticipant(roomId: roomId, targetUserId: targetUserId);
  }

  void kickParticipant(String targetUserId) {
    final roomId = state.roomId;
    if (roomId == null) return;
    socketService.sendHostKickParticipant(roomId: roomId, targetUserId: targetUserId);
  }

  void toggleRaiseHand() {
    final local = state.localParticipant;
    if (local == null || state.roomId == null) return;
    final next = !local.isHandRaised;
    _updateParticipant(local.copyWith(isHandRaised: next));
    socketService.sendPresenceUpdate(roomId: state.roomId!, isHandRaised: next);
  }

  void sendReaction(String emoji) {
    final roomId = state.roomId;
    if (roomId == null) return;
    socketService.sendReaction(roomId: roomId, emoji: emoji);
  }

  void _ensureRemoteParticipant(String participantId, String? displayName) {
    if (state.participants.containsKey(participantId)) return;
    _updateParticipant(ParticipantModel(
      id: participantId,
      displayName: displayName ?? 'Participant',
      role: ParticipantRole.participant,
    ));
  }

  Future<void> _handleRoomUpdate(String roomId, Map<String, dynamic> data) async {
    final rawParticipants = (data['participants'] as List?) ?? const [];
    final localId = state.localParticipantId;

    final updated = Map<String, ParticipantModel>.from(state.participants);
    final incomingIds = <String>{};

    for (final raw in rawParticipants) {
      if (raw is! Map) continue;
      final id = (raw['userId'] ?? raw['id']).toString();
      incomingIds.add(id);

      final socketId = raw['socketId'] as String?;
      final previousSocketId = _socketIdByUserId[id];
      // A participant's socketId changing while they're already in our
      // roster means they reconnected (refresh, network drop + resume)
      // under a fresh socket — their old RTCPeerConnection here is now
      // permanently orphaned even though nothing signaled that explicitly.
      final socketIdChanged = socketId != null && previousSocketId != null && socketId != previousSocketId;
      if (socketId != null) _socketIdByUserId[id] = socketId;

      if (id == localId) continue;

      final isNew = !updated.containsKey(id);
      final existing = updated[id];
      updated[id] = ParticipantModel(
        id: id,
        // Backend's broadcastParticipants (roomEvents.js) sends `username`,
        // not `displayName` — see backend/src/models/User.js.
        displayName: raw['username'] as String? ?? existing?.displayName ?? 'Participant',
        role: ParticipantRoleX.fromApiValue(raw['role'] as String?),
        isMuted: raw['isMuted'] as bool? ?? existing?.isMuted ?? false,
        isCameraOn: raw['isCameraOn'] as bool? ?? existing?.isCameraOn ?? true,
        connectionQuality: existing?.connectionQuality ?? ConnectionQuality.good,
        stream: socketIdChanged ? null : existing?.stream,
        // The roster payload doesn't carry these ephemeral, presence-only
        // fields — without preserving them here, they'd silently reset to
        // false every time the roster re-broadcasts (any join/leave),
        // e.g. clearing someone's raised hand the moment anyone else joins.
        isSpeaking: existing?.isSpeaking ?? false,
        isHandRaised: existing?.isHandRaised ?? false,
        peerConnectionState: existing?.peerConnectionState,
      );

      // Mesh convention: the participant already in the room initiates the
      // offer to whoever just joined, so exactly one side calls
      // createOffer and we avoid glare from both sides offering at once.
      // Also re-offers to a participant whose socketId just changed
      // (reconnected), since their previous peer connection is dead and
      // won't repair itself. Can only offer once we know the live
      // socketId; if not yet known, this roster update will arrive again
      // shortly after and retry.
      if ((isNew || socketIdChanged) && id != localId && socketId != null) {
        if (socketIdChanged) await webrtcService.removePeer(id);
        await webrtcService.createOfferFor(id);
      }
    }

    // Remove participants who are no longer in the roster.
    final removedIds = updated.keys.where((id) => id != localId && !incomingIds.contains(id)).toList();
    for (final id in removedIds) {
      updated.remove(id);
      _socketIdByUserId.remove(id);
      await webrtcService.removePeer(id);
    }

    state = state.copyWith(participants: updated);
  }

  void _handlePresenceUpdate(Map<String, dynamic> data) {
    final participantId = (data['userId'] ?? data['participantId'])?.toString();
    if (participantId == null) return;

    final socketId = data['socketId'] as String?;
    if (socketId != null) _socketIdByUserId[participantId] = socketId;

    final existing = state.participants[participantId];
    if (existing == null) return;

    _updateParticipant(existing.copyWith(
      isMuted: data['isMuted'] as bool?,
      isCameraOn: data['isCameraOn'] as bool?,
      isSpeaking: data['isSpeaking'] as bool?,
      isHandRaised: data['isHandRaised'] as bool?,
    ));
  }

  void _updateParticipant(ParticipantModel participant) {
    final updated = Map<String, ParticipantModel>.from(state.participants);
    updated[participant.id] = participant;
    state = state.copyWith(participants: updated);
  }

  Future<void> toggleMute() async {
    await webrtcService.toggleAudio();
    final local = state.localParticipant;
    if (local == null) return;
    _updateParticipant(local.copyWith(isMuted: !webrtcService.isAudioEnabled));
    if (state.roomId != null) {
      socketService.sendPresenceUpdate(roomId: state.roomId!, isMuted: !webrtcService.isAudioEnabled);
    }
  }

  Future<void> toggleCamera() async {
    await webrtcService.toggleVideo();
    final local = state.localParticipant;
    if (local == null) return;
    _updateParticipant(local.copyWith(isCameraOn: webrtcService.isVideoEnabled));
    if (state.roomId != null) {
      socketService.sendPresenceUpdate(roomId: state.roomId!, isCameraOn: webrtcService.isVideoEnabled);
    }
  }

  Future<void> toggleScreenShare() async {
    try {
      await webrtcService.toggleScreenShare();
      state = state.copyWith(isScreenSharing: webrtcService.isScreenSharing);
    } on AppException catch (e) {
      state = state.copyWith(errorMessage: e.message);
    }
  }

  Future<void> leaveCall() async {
    state = state.copyWith(phase: CallConnectionPhase.leaving);
    final roomId = state.roomId;

    if (roomId != null) {
      final duration = state.startedAt != null
          ? DateTime.now().difference(state.startedAt!)
          : Duration.zero;
      analyticsService.trackCallLeft(roomId, duration: duration);
      socketService.leaveRoom(roomId);
      try {
        await callRepository.leaveRoom(roomId);
      } on AppException catch (e) {
        AppLogger.warning('leaveRoom REST call failed: ${e.message}');
      }
    }

    await _cancelSubscriptions();
    await webrtcService.disposeAll();
    await _disableBackgroundExecution();
    socketService.disconnect();
    _socketIdByUserId.clear();
    _hasConnectedOnce = false;
    state = const CallState();
  }

  Future<void> _cancelSubscriptions() async {
    await _roomUpdateSub?.cancel();
    await _presenceSub?.cancel();
    await _offerSub?.cancel();
    await _answerSub?.cancel();
    await _iceSub?.cancel();
    await _chatSub?.cancel();
    await _kickedSub?.cancel();
    await _forceMutedSub?.cancel();
    await _reactionSub?.cancel();
    await _connectionStatusSub?.cancel();
    await _qualitySub?.cancel();
  }

  @override
  void dispose() {
    _cancelSubscriptions();
    super.dispose();
  }
}

// Deliberately NOT .autoDispose: CallSetupScreen only ever does
// `ref.read(callProvider.notifier)` (never `ref.watch`), so an autoDispose
// provider here gets torn down mid-flight the moment there's a frame with
// zero active watchers — which happens during `joinCall()`'s async work
// (camera/mic acquisition, REST calls), throwing "Tried to use CallNotifier
// after `dispose` was called." the instant the notifier tries to update
// `state` afterward. The call's lifecycle is managed explicitly instead:
// `leaveCall()` already resets state back to a fresh `CallState()`.
final callProvider = StateNotifierProvider<CallNotifier, CallState>((ref) {
  final webrtcService = ref.watch(webrtcServiceProvider);
  return CallNotifier(
    callRepository: ref.watch(callRepositoryProvider),
    socketService: ref.watch(socketServiceProvider),
    webrtcService: webrtcService,
    storageService: ref.watch(storageServiceProvider),
    analyticsService: ref.watch(analyticsServiceProvider),
    connectionService: ref.watch(connectionServiceProvider),
  );
});

// ⚡ IMPROVEMENT SUGGESTIONS FOR CALL_PROVIDER:
// 1. Replace the offer/glare-avoidance-by-convention ("existing member offers to
//    newcomer") with proper perfect-negotiation (polite/impolite peer roles) to
//    handle simultaneous renegotiation (e.g. two participants toggling screen share
//    at once) without dropped connections.
// 2. Split this single large StateNotifier into a WebRTC-signaling controller and a
//    presentation-facing participant-list notifier, since it currently mixes
//    transport wiring with UI state — harder to unit test in isolation as one class.
// PRIORITY: High
// IMPLEMENTATION_EFFORT: High
// IMPACT: High
