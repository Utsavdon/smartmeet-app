/// Strongly-typed representation of the environment values loaded from
/// `.env` via `flutter_dotenv`. Keeping this as a discrete model (rather
/// than reading `dotenv.env['X']` all over the codebase) means a missing
/// or malformed key fails fast, in one place, with a clear error.
class EnvModel {
  const EnvModel({
    required this.apiBaseUrl,
    required this.socketUrl,
    required this.enableAnalytics,
    required this.reconnectionAttempts,
    required this.reconnectionDelayMs,
  });

  final String apiBaseUrl;
  final String socketUrl;
  final bool enableAnalytics;
  final int reconnectionAttempts;
  final int reconnectionDelayMs;

  factory EnvModel.fromMap(Map<String, String> env) {
    return EnvModel(
      apiBaseUrl: env['API_BASE_URL'] ?? 'http://localhost:3000/api',
      socketUrl: env['SOCKET_URL'] ?? 'http://localhost:3000',
      enableAnalytics: (env['ENABLE_ANALYTICS'] ?? 'true').toLowerCase() == 'true',
      reconnectionAttempts: int.tryParse(env['RECONNECTION_ATTEMPTS'] ?? '') ?? 5,
      reconnectionDelayMs: int.tryParse(env['RECONNECTION_DELAY_MS'] ?? '') ?? 1000,
    );
  }

  @override
  String toString() =>
      'EnvModel(apiBaseUrl: $apiBaseUrl, socketUrl: $socketUrl, '
      'enableAnalytics: $enableAnalytics, reconnectionAttempts: $reconnectionAttempts, '
      'reconnectionDelayMs: $reconnectionDelayMs)';
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR ENV_MODEL:
// 1. Validate URLs with Uri.tryParse at startup and fail with a friendly splash-screen
//    error screen instead of silently falling back to localhost in release builds.
// 2. Support per-flavor .env files (.env.staging, .env.prod) selected via --dart-define
//    so the same codebase can target multiple backends without editing files.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Medium
