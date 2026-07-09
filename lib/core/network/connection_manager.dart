import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../utils/logger.dart';

/// Coarse network-type classification, exposed to the rest of the app so UI
/// and WebRTC quality logic can react to Wi-Fi vs. cellular vs. offline.
enum NetworkType { wifi, cellular, ethernet, none, other }

/// Wraps `connectivity_plus` to expose a simple stream of [NetworkType]
/// changes. `ConnectionService` listens to this to decide when to attempt
/// reconnection, and `metrics_provider` uses it to bias the video-quality
/// downgrade heuristics (cellular gets a lower default bitrate ceiling).
class ConnectionManager {
  ConnectionManager({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  final StreamController<NetworkType> _controller = StreamController<NetworkType>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  Stream<NetworkType> get onNetworkTypeChanged => _controller.stream;

  NetworkType _current = NetworkType.other;
  NetworkType get current => _current;

  Future<void> initialize() async {
    final results = await _connectivity.checkConnectivity();
    _current = _mapResults(results);
    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      final mapped = _mapResults(results);
      if (mapped != _current) {
        _current = mapped;
        AppLogger.info('Network type changed to $mapped');
        _controller.add(mapped);
      }
    });
  }

  NetworkType _mapResults(List<ConnectivityResult> results) {
    if (results.isEmpty || results.every((r) => r == ConnectivityResult.none)) {
      return NetworkType.none;
    }
    if (results.contains(ConnectivityResult.wifi)) return NetworkType.wifi;
    if (results.contains(ConnectivityResult.ethernet)) return NetworkType.ethernet;
    if (results.contains(ConnectivityResult.mobile)) return NetworkType.cellular;
    return NetworkType.other;
  }

  bool get isOnline => _current != NetworkType.none;

  /// Suggested max video bitrate (kbps) for the current network type. Used
  /// by webrtc_service / metrics_provider as an upper bound for adaptive
  /// bitrate before per-connection quality feedback kicks in further.
  int get suggestedMaxBitrateKbps => switch (_current) {
        NetworkType.wifi => 2500,
        NetworkType.ethernet => 4000,
        NetworkType.cellular => 800,
        NetworkType.none => 0,
        NetworkType.other => 1200,
      };

  void dispose() {
    _subscription?.cancel();
    _controller.close();
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR CONNECTION_MANAGER:
// 1. Distinguish cellular generations (3G/4G/5G) via device_info_plus / platform channels
//    to set a more accurate suggestedMaxBitrateKbps instead of one flat cellular value.
// 2. Debounce rapid flapping between network types (e.g. Wi-Fi handoff) before notifying
//    listeners, to avoid triggering redundant WebRTC renegotiation storms.
// PRIORITY: High
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: High
