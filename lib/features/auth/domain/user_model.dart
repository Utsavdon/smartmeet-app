/// Authenticated user profile, as returned by /auth/register, /auth/login,
/// and embedded in room participant payloads.
class UserModel {
  const UserModel({
    required this.id,
    required this.displayName,
    required this.email,
  });

  final String id;
  final String displayName;
  final String email;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] ?? json['userId'] ?? json['_id']).toString(),
      // The backend's user representation only has `username` (see
      // backend/src/models/User.js's toSafeJSON) — `displayName`/`name` are
      // kept as fallbacks in case this is ever pointed at a different backend.
      displayName: json['username'] as String? ?? json['displayName'] as String? ?? json['name'] as String? ?? 'Unknown',
      email: json['email'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'email': email,
      };
}

/// Result of a successful login/register/refresh call: the user profile plus
/// the token pair. Kept separate from [UserModel] since tokens are
/// short-lived/sensitive and shouldn't be passed around wherever a user
/// profile is needed.
class AuthResult {
  const AuthResult({
    required this.user,
    required this.accessToken,
    required this.refreshToken,
  });

  final UserModel user;
  final String accessToken;
  final String refreshToken;

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    final userJson = json['user'] as Map<String, dynamic>? ?? json;
    return AuthResult(
      user: UserModel.fromJson(userJson),
      accessToken: json['accessToken'] as String? ?? json['access_token'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? json['refresh_token'] as String? ?? '',
    );
  }
}
