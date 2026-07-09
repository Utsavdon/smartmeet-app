import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/service_providers.dart';
import '../../data/settings_repository.dart';
import '../../domain/settings_model.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(storageService: ref.watch(storageServiceProvider));
});

class SettingsNotifier extends StateNotifier<SettingsModel> {
  SettingsNotifier(this._repository) : super(_repository.load());

  final SettingsRepository _repository;

  Future<void> setThemeMode(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _repository.saveThemeMode(mode);
  }

  Future<void> setAnalyticsEnabled(bool enabled) async {
    state = state.copyWith(analyticsEnabled: enabled);
    await _repository.saveAnalyticsEnabled(enabled);
  }

  Future<void> setNoiseSuppression(bool enabled) async {
    state = state.copyWith(backgroundNoiseSuppression: enabled);
    await _repository.saveNoiseSuppression(enabled);
  }

  Future<void> setAutoDegradeQuality(bool enabled) async {
    state = state.copyWith(autoDegradeVideoQuality: enabled);
    await _repository.saveAutoDegradeQuality(enabled);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsModel>((ref) {
  return SettingsNotifier(ref.watch(settingsRepositoryProvider));
});
