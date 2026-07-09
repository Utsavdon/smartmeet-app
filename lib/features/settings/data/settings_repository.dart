import '../../../services/storage_service.dart';
import '../domain/settings_model.dart';

const String _keyAnalyticsEnabled = 'smartmeet_setting_analytics_enabled';
const String _keyNoiseSuppression = 'smartmeet_setting_noise_suppression';
const String _keyAutoDegradeQuality = 'smartmeet_setting_auto_degrade_quality';

/// Persists user-facing preferences (theme, analytics opt-in, call-quality
/// toggles) via [StorageService], and reconstructs a [SettingsModel] on load.
class SettingsRepository {
  SettingsRepository({required this.storageService});

  final StorageService storageService;

  SettingsModel load() {
    return SettingsModel(
      themeMode: AppThemeModeX.fromStorageValue(storageService.themeMode),
      analyticsEnabled: storageService.getBool(_keyAnalyticsEnabled) ?? true,
      backgroundNoiseSuppression: storageService.getBool(_keyNoiseSuppression) ?? true,
      autoDegradeVideoQuality: storageService.getBool(_keyAutoDegradeQuality) ?? true,
    );
  }

  Future<void> saveThemeMode(AppThemeMode mode) async {
    await storageService.setThemeMode(mode.storageValue);
  }

  Future<void> saveAnalyticsEnabled(bool enabled) async {
    await storageService.setBool(_keyAnalyticsEnabled, enabled);
  }

  Future<void> saveNoiseSuppression(bool enabled) async {
    await storageService.setBool(_keyNoiseSuppression, enabled);
  }

  Future<void> saveAutoDegradeQuality(bool enabled) async {
    await storageService.setBool(_keyAutoDegradeQuality, enabled);
  }
}
