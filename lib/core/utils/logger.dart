import 'dart:developer' as developer;
import 'package:flutter/foundation.dart' show debugPrint;

/// Lightweight structured logger used across the app instead of raw `print`.
/// Centralizing logging means we can later swap the sink (e.g. ship to a
/// remote log aggregator) without touching call sites.
///
/// Uses both `dart:developer.log` (structured, visible in DevTools when a
/// debugger is attached) AND `debugPrint` (plain stdout, visible in `adb
/// logcat` under the `flutter` tag in *every* build mode). `developer.log`
/// alone is not enough — it silently no-ops in a release build with no
/// debugger attached, which would make every error/warning logged this way
/// invisible in the field with no indication anything was even logged.
enum LogLevel { debug, info, warning, error }

class AppLogger {
  AppLogger._();

  static const String _defaultTag = 'SmartMeet';

  static void debug(String message, {String tag = _defaultTag}) {
    _log(LogLevel.debug, message, tag: tag);
  }

  static void info(String message, {String tag = _defaultTag}) {
    _log(LogLevel.info, message, tag: tag);
  }

  static void warning(String message, {String tag = _defaultTag}) {
    _log(LogLevel.warning, message, tag: tag);
  }

  static void error(
    String message, {
    String tag = _defaultTag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(LogLevel.error, message, tag: tag, error: error, stackTrace: stackTrace);
  }

  static void _log(
    LogLevel level,
    String message, {
    required String tag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final int severity = switch (level) {
      LogLevel.debug => 500,
      LogLevel.info => 800,
      LogLevel.warning => 900,
      LogLevel.error => 1000,
    };

    developer.log(
      message,
      name: tag,
      level: severity,
      time: DateTime.now(),
      error: error,
      stackTrace: stackTrace,
    );

    final buffer = StringBuffer('[$tag] ${level.name.toUpperCase()}: $message');
    if (error != null) buffer.write(' | error: $error');
    debugPrint(buffer.toString());
    if (stackTrace != null) debugPrint(stackTrace.toString());
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR LOGGER:
// 1. Gate debug/info logs behind `kDebugMode` at the call site build, and ship warning/error
//    logs to a remote crash/log aggregation service in release builds for field debugging.
// 2. Add a ring-buffer of the last N log lines exposed from SettingsScreen ("copy diagnostics")
//    so users can share logs when reporting a call-quality bug.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Medium
