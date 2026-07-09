import 'package:shared_preferences/shared_preferences.dart';
import '../config/constants.dart';
import '../core/errors/exceptions.dart';
import '../core/utils/logger.dart';

/// Wraps `shared_preferences` for session/token persistence and small user
/// preferences. Not a secure enclave (that would call for
/// `flutter_secure_storage`), but sufficient for a reference implementation
/// where access tokens are short-lived.
class StorageService {
  StorageService(this._prefs);

  final SharedPreferences _prefs;

  static Future<StorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {
    try {
      await _prefs.setString(AppConstants.keyAccessToken, accessToken);
      await _prefs.setString(AppConstants.keyRefreshToken, refreshToken);
    } catch (e) {
      throw StorageException('Failed to persist auth tokens: $e');
    }
  }

  String? get accessToken => _prefs.getString(AppConstants.keyAccessToken);
  String? get refreshToken => _prefs.getString(AppConstants.keyRefreshToken);

  Future<void> updateAccessToken(String accessToken) async {
    await _prefs.setString(AppConstants.keyAccessToken, accessToken);
  }

  Future<void> clearTokens() async {
    await _prefs.remove(AppConstants.keyAccessToken);
    await _prefs.remove(AppConstants.keyRefreshToken);
  }

  bool get hasSession => accessToken != null && accessToken!.isNotEmpty;

  Future<void> saveUserProfile({
    required String userId,
    required String displayName,
    required String email,
  }) async {
    await _prefs.setString(AppConstants.keyUserId, userId);
    await _prefs.setString(AppConstants.keyUserDisplayName, displayName);
    await _prefs.setString(AppConstants.keyUserEmail, email);
  }

  String? get userId => _prefs.getString(AppConstants.keyUserId);
  String? get userDisplayName => _prefs.getString(AppConstants.keyUserDisplayName);
  String? get userEmail => _prefs.getString(AppConstants.keyUserEmail);

  Future<void> setThemeMode(String mode) async {
    await _prefs.setString(AppConstants.keyThemeMode, mode);
  }

  String? get themeMode => _prefs.getString(AppConstants.keyThemeMode);

  Future<void> setLastRoomId(String roomId) async {
    await _prefs.setString(AppConstants.keyLastRoomId, roomId);
  }

  String? get lastRoomId => _prefs.getString(AppConstants.keyLastRoomId);

  /// Generic bool-preference accessors used by SettingsRepository for
  /// simple on/off toggles (analytics opt-in, noise suppression, etc.) that
  /// don't warrant a dedicated named field on this service.
  Future<void> setBool(String key, bool value) async {
    await _prefs.setBool(key, value);
  }

  bool? getBool(String key) => _prefs.getBool(key);

  Future<void> clearAll() async {
    AppLogger.info('Clearing all local session storage');
    await _prefs.remove(AppConstants.keyAccessToken);
    await _prefs.remove(AppConstants.keyRefreshToken);
    await _prefs.remove(AppConstants.keyUserId);
    await _prefs.remove(AppConstants.keyUserDisplayName);
    await _prefs.remove(AppConstants.keyUserEmail);
    await _prefs.remove(AppConstants.keyLastRoomId);
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR STORAGE_SERVICE:
// 1. Migrate refresh-token storage to `flutter_secure_storage` (Keychain/Keystore-backed)
//    since shared_preferences is plaintext on-disk and refresh tokens are long-lived,
//    high-value credentials.
// 2. Wrap reads/writes in a mutex/queue if multiple isolates or background handlers
//    ever touch storage concurrently, to avoid lost-write races.
// PRIORITY: High
// IMPLEMENTATION_EFFORT: Low
// IMPACT: High
