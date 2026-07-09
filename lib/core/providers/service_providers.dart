import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/analytics_service.dart';
import '../../services/api_service.dart';
import '../../services/connection_service.dart';
import '../../services/socket_service.dart';
import '../../services/storage_service.dart';
import '../../services/webrtc_service.dart';
import '../network/connection_manager.dart';

/// Central dependency-injection graph for plain (non-widget) services.
///
/// [storageServiceProvider] and [connectionManagerProvider] require async
/// initialization (SharedPreferences, connectivity_plus's first read), so
/// they're constructed once in `main.dart` and injected here via
/// `ProviderScope(overrides: [...])`. Every other service is a pure
/// `Provider` that Riverpod constructs lazily on first read.
final storageServiceProvider = Provider<StorageService>((ref) {
  throw UnimplementedError(
    'storageServiceProvider must be overridden in main.dart after StorageService.create()',
  );
});

final connectionManagerProvider = Provider<ConnectionManager>((ref) {
  throw UnimplementedError(
    'connectionManagerProvider must be overridden in main.dart after ConnectionManager.initialize()',
  );
});

final apiServiceProvider = Provider<ApiService>((ref) {
  final api = ApiService(storageService: ref.watch(storageServiceProvider));
  ref.onDispose(api.dispose);
  return api;
});

final socketServiceProvider = Provider<SocketService>((ref) {
  final socket = SocketService(storageService: ref.watch(storageServiceProvider));
  ref.onDispose(socket.dispose);
  return socket;
});

final connectionServiceProvider = Provider<ConnectionService>((ref) {
  final service = ConnectionService(
    socketService: ref.watch(socketServiceProvider),
    connectionManager: ref.watch(connectionManagerProvider),
  );
  service.initialize();
  ref.onDispose(service.dispose);
  return service;
});

final analyticsServiceProvider = Provider<AnalyticsService>((ref) => AnalyticsService());

/// A fresh [WebRTCService] per active call — created when `call_provider`
/// starts a call and torn down (via `disposeAll`) when the call ends, rather
/// than living for the whole app session.
final webrtcServiceProvider = Provider.autoDispose<WebRTCService>((ref) {
  final service = WebRTCService();
  ref.onDispose(service.disposeAll);
  return service;
});

// ⚡ IMPROVEMENT SUGGESTIONS FOR SERVICE_PROVIDERS:
// 1. Introduce a ServiceLocator/bootstrap result object returned from a single async
//    `initializeServices()` in main.dart, rather than two ad-hoc overridden providers,
//    so adding a third async-init service doesn't require touching main.dart's wiring twice.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Low
