/// User-configurable app preferences, persisted via [SettingsRepository].
class SettingsModel {
  const SettingsModel({
    this.themeMode = AppThemeMode.system,
    this.analyticsEnabled = true,
    this.backgroundNoiseSuppression = true,
    this.autoDegradeVideoQuality = true,
  });

  final AppThemeMode themeMode;
  final bool analyticsEnabled;
  final bool backgroundNoiseSuppression;
  final bool autoDegradeVideoQuality;

  SettingsModel copyWith({
    AppThemeMode? themeMode,
    bool? analyticsEnabled,
    bool? backgroundNoiseSuppression,
    bool? autoDegradeVideoQuality,
  }) {
    return SettingsModel(
      themeMode: themeMode ?? this.themeMode,
      analyticsEnabled: analyticsEnabled ?? this.analyticsEnabled,
      backgroundNoiseSuppression: backgroundNoiseSuppression ?? this.backgroundNoiseSuppression,
      autoDegradeVideoQuality: autoDegradeVideoQuality ?? this.autoDegradeVideoQuality,
    );
  }
}

enum AppThemeMode { system, light, dark }

extension AppThemeModeX on AppThemeMode {
  String get storageValue => name;

  static AppThemeMode fromStorageValue(String? value) {
    switch (value) {
      case 'light':
        return AppThemeMode.light;
      case 'dark':
        return AppThemeMode.dark;
      case 'system':
      default:
        return AppThemeMode.system;
    }
  }

  String get label => switch (this) {
        AppThemeMode.system => 'System default',
        AppThemeMode.light => 'Light',
        AppThemeMode.dark => 'Dark',
      };
}
