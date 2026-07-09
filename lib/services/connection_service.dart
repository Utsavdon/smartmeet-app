import 'dart:async';
import 'dart:math';
import '../config/app_config.dart';
import '../core/network/connection_manager.dart';
import '../core/utils/logger.dart';
import 'socket_service.dart';

/// High-level connection lifecycle states surfaced to `ConnectionStatusScreen`
/// and any widget that cares about signaling health (e.g. call_screen banner).
enum ConnectionStatus { connected, connecting, reconnecting, disconnected, failed }

/// Orchestrates reconnection of [SocketService] with exponential backoff,
/// capped at `RECONNECTION_ATTEMPTS` attempts starting from
/// `RECONNECTION_DELAY_MS`. Also reacts to [ConnectionManager] network-type
/// changes (e.g. Wi-Fi -> cellular handoff) by proactively reconnecting
/// rather than waiting for the socket to time out on its own.
class ConnectionService {
  ConnectionService({
    required this.socketService,
    required this.connectionManager,
  });

  final SocketService socketService;
  final ConnectionManager connectionManager;

  final StreamController<ConnectionStatus> _statusController =
      StreamController<ConnectionStatus>.broadcast();
  Stream<ConnectionStatus> get onStatusChanged => _statusController.stream;

  ConnectionStatus _status = ConnectionStatus.disconnected;
  ConnectionStatus get status => _status;

  StreamSubscription<bool>? _socketStateSub;
  StreamSubscription<void>? _reconnectRequiredSub;
  StreamSubscription<NetworkType>? _networkTypeSub;
  Timer? _retryTimer;
  int _attempt = 0;
  NetworkType? _lastNetworkType;

  void initialize() {
    _socketStateSub = socketService.onConnectionStateChanged.listen(_onSocketStateChanged);
    _reconnectRequiredSub = socketService.onReconnectRequired.listen((_) {
      AppLogger.warning('Server requested reconnect; forcing a fresh connection');
      _forceReconnect();
    });
    _networkTypeSub = connectionManager.onNetworkTypeChanged.listen(_onNetworkTypeChanged);
    _lastNetworkType = connectionManager.current;
  }

  void connect() {
    _setStatus(ConnectionStatus.connecting);
    socketService.connect();
  }

  void _onSocketStateChanged(bool connected) {
    if (connected) {
      _attempt = 0;
      _retryTimer?.cancel();
      _setStatus(ConnectionStatus.connected);
    } else {
      if (_status == ConnectionStatus.connected || _status == ConnectionStatus.connecting) {
        _beginReconnectSequence();
      }
    }
  }

  void _onNetworkTypeChanged(NetworkType type) {
    final previous = _lastNetworkType;
    _lastNetworkType = type;

    if (type == NetworkType.none) {
      AppLogger.warning('Network lost');
      _setStatus(ConnectionStatus.disconnected);
      return;
    }

    // Network type changed while we thought we were connected (e.g. Wi-Fi ->
    // cellular handoff mid-call) — the underlying socket is likely stale even
    // if it hasn't fired a disconnect event yet, so proactively reconnect.
    if (previous != null && previous != type && previous != NetworkType.none) {
      AppLogger.info('Network changed from $previous to $type, forcing reconnect');
      _forceReconnect();
    } else if (_status == ConnectionStatus.disconnected || _status == ConnectionStatus.failed) {
      _beginReconnectSequence();
    }
  }

  void _forceReconnect() {
    _retryTimer?.cancel();
    _attempt = 0;
    socketService.disconnect();
    _setStatus(ConnectionStatus.reconnecting);
    socketService.connect();
  }

  void _beginReconnectSequence() {
    final maxAttempts = AppConfig.instance.reconnectionAttempts;
    if (_attempt >= maxAttempts) {
      AppLogger.error('Exhausted $maxAttempts reconnection attempts');
      _setStatus(ConnectionStatus.failed);
      return;
    }

    if (!connectionManager.isOnline) {
      // Wait for connectivity to come back rather than burning attempts.
      _setStatus(ConnectionStatus.disconnected);
      return;
    }

    _setStatus(ConnectionStatus.reconnecting);
    final baseDelay = AppConfig.instance.reconnectionDelayMs;
    final backoffMs = baseDelay * pow(2, _attempt).toInt();
    final jitterMs = Random().nextInt(250);
    final delay = Duration(milliseconds: backoffMs + jitterMs);
    _attempt++;

    AppLogger.info(
        'Reconnect attempt $_attempt/$maxAttempts in ${delay.inMilliseconds}ms');

    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      socketService.connect();
    });
  }

  void _setStatus(ConnectionStatus status) {
    if (_status == status) return;
    _status = status;
    _statusController.add(status);
  }

  void dispose() {
    _retryTimer?.cancel();
    _socketStateSub?.cancel();
    _reconnectRequiredSub?.cancel();
    _networkTypeSub?.cancel();
    _statusController.close();
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR CONNECTION_SERVICE:
// 1. Persist call/room context across a forced reconnect so the user rejoins the
//    same room+media state automatically instead of landing back on HomeScreen.
// 2. Surface a lightweight in-call toast during "reconnecting" (rather than only
//    a full ConnectionStatusScreen) so short blips don't interrupt an active call's UI.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: High
