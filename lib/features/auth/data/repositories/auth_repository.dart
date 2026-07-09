import '../../../../core/errors/exceptions.dart';
import '../../../../services/api_service.dart';
import '../../../../services/storage_service.dart';
import '../../domain/user_model.dart';

/// Mediates between the auth UI/providers and [ApiService], and is
/// responsible for persisting the resulting session via [StorageService].
/// Kept as a thin translation layer (clean architecture "data" layer) so
/// `auth_provider.dart` only ever deals with domain models, never raw JSON.
class AuthRepository {
  AuthRepository({required this.apiService, required this.storageService});

  final ApiService apiService;
  final StorageService storageService;

  Future<UserModel> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final json = await apiService.register(
      username: username,
      email: email,
      password: password,
    );
    final result = AuthResult.fromJson(json);
    await _persistSession(result);
    return result.user;
  }

  Future<UserModel> login({required String email, required String password}) async {
    final json = await apiService.login(email: email, password: password);
    final result = AuthResult.fromJson(json);
    await _persistSession(result);
    return result.user;
  }

  Future<void> _persistSession(AuthResult result) async {
    if (result.accessToken.isEmpty) {
      throw const AuthException('Login succeeded but no access token was returned');
    }
    await storageService.saveTokens(
      accessToken: result.accessToken,
      refreshToken: result.refreshToken,
    );
    await storageService.saveUserProfile(
      userId: result.user.id,
      displayName: result.user.displayName,
      email: result.user.email,
    );
  }

  Future<void> logout() async {
    await storageService.clearAll();
  }

  bool get isLoggedIn => storageService.hasSession;

  UserModel? get cachedUser {
    final userId = storageService.userId;
    final displayName = storageService.userDisplayName;
    final email = storageService.userEmail;
    if (userId == null || displayName == null || email == null) return null;
    return UserModel(id: userId, displayName: displayName, email: email);
  }
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR AUTH_REPOSITORY:
// 1. Add biometric re-auth (local_auth) gating access to a cached session after
//    the app has been backgrounded for a configurable period, for shared devices.
// 2. Emit a domain-level AuthEvent stream (loggedIn/loggedOut/sessionExpired) that
//    other repositories (call, rooms) can subscribe to for coordinated cleanup.
// PRIORITY: Low
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Medium
