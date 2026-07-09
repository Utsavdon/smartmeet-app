import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../core/models/env_model.dart';

/// Singleton-style accessor for environment configuration. `main.dart` calls
/// [AppConfig.load] once at startup (after `dotenv.load()`), then the rest
/// of the app reads `AppConfig.instance` synchronously.
class AppConfig {
  AppConfig._(this.env);

  final EnvModel env;

  static AppConfig? _instance;

  static AppConfig get instance {
    final config = _instance;
    if (config == null) {
      throw StateError('AppConfig.load() must be called before AppConfig.instance is used');
    }
    return config;
  }

  static AppConfig load() {
    final env = EnvModel.fromMap(dotenv.env);
    final config = AppConfig._(env);
    _instance = config;
    return config;
  }

  String get apiBaseUrl => env.apiBaseUrl;
  String get socketUrl => env.socketUrl;
  bool get analyticsEnabled => env.enableAnalytics;
  int get reconnectionAttempts => env.reconnectionAttempts;
  int get reconnectionDelayMs => env.reconnectionDelayMs;
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR APP_CONFIG:
// 1. Wrap this in a Riverpod Provider<AppConfig> instead of a bare singleton so
//    widget tests / previews can override configuration without global mutable state.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Low
