import '../config/app_config.dart';
import '../core/utils/logger.dart';

/// Anonymized session/event analytics hooks. Deliberately does not collect
/// PII: events carry a per-session random id (not the user's account id),
/// a name, and a flat property map. When `ENABLE_ANALYTICS=false` every
/// call becomes a no-op so this can be safely called from anywhere without
/// callers checking a flag themselves.
class AnalyticsService {
  AnalyticsService();

  String? _sessionId;

  bool get _enabled => AppConfig.instance.analyticsEnabled;

  void startSession() {
    if (!_enabled) return;
    _sessionId = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    _track('session_start', {});
  }

  void endSession() {
    if (!_enabled) return;
    _track('session_end', {});
    _sessionId = null;
  }

  void trackScreenView(String screenName) {
    _track('screen_view', {'screen': screenName});
  }

  void trackCallJoined(String roomId, {required int participantCount}) {
    _track('call_joined', {'roomId': roomId, 'participantCount': participantCount});
  }

  void trackCallLeft(String roomId, {required Duration duration}) {
    _track('call_left', {'roomId': roomId, 'durationSec': duration.inSeconds});
  }

  void trackConnectionQualityChange(String quality) {
    _track('connection_quality_change', {'quality': quality});
  }

  void trackReconnectAttempt(int attemptNumber) {
    _track('reconnect_attempt', {'attempt': attemptNumber});
  }

  void trackError(String context, String message) {
    _track('client_error', {'context': context, 'message': message});
  }

  void _track(String eventName, Map<String, dynamic> properties) {
    if (!_enabled) return;
    // Reference implementation: routes to the app logger. A production
    // build would forward this payload to an analytics ingestion endpoint
    // (e.g. POST /analytics/events on the backend) instead.
    AppLogger.debug(
      'analytics: $eventName session=$_sessionId props=$properties',
      tag: 'Analytics',
    );
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR ANALYTICS_SERVICE:
// 1. Batch events into a local queue flushed on an interval / app-background,
//    instead of logging synchronously, to avoid impacting UI thread performance
//    during a live call.
// 2. Add an opt-out toggle in SettingsScreen wired to this service (beyond the
//    build-time ENABLE_ANALYTICS flag) so users can disable telemetry at runtime.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Low
