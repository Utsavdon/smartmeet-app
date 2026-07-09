import '../config/app_config.dart';
import '../core/errors/exceptions.dart';
import '../core/network/http_client.dart';
import '../core/utils/logger.dart';
import 'storage_service.dart';

/// REST client for the SmartMeet backend. Owns the access-token attachment
/// and the 401 -> refresh -> retry-once flow so every feature repository
/// (auth, rooms, recordings) can call through this single service without
/// duplicating auth plumbing.
class ApiService {
  ApiService({required this.storageService, AppHttpClient? httpClient})
      : _http = httpClient ?? AppHttpClient();

  final StorageService storageService;
  final AppHttpClient _http;

  String get _baseUrl => AppConfig.instance.apiBaseUrl;

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final normalizedBase = _baseUrl.endsWith('/') ? _baseUrl.substring(0, _baseUrl.length - 1) : _baseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$normalizedBase$normalizedPath').replace(
      queryParameters: query?.map((k, v) => MapEntry(k, v.toString())),
    );
  }

  Map<String, String> get _authHeaders {
    final token = storageService.accessToken;
    return token != null ? {'Authorization': 'Bearer $token'} : {};
  }

  /// Generic request runner shared by every verb; retries exactly once after
  /// a successful token refresh if the first attempt returns 401.
  Future<Map<String, dynamic>> _authorized(
    Future<Map<String, dynamic>> Function() request,
  ) async {
    try {
      return await request();
    } on UnauthorizedException {
      AppLogger.warning('Access token expired, attempting refresh');
      final refreshed = await _tryRefresh();
      if (!refreshed) {
        await storageService.clearTokens();
        rethrow;
      }
      return request();
    }
  }

  Future<bool> _tryRefresh() async {
    final refreshToken = storageService.refreshToken;
    if (refreshToken == null) return false;
    try {
      final response = await _http.post(
        _uri('/auth/refresh'),
        body: {'refreshToken': refreshToken},
      );
      final newAccessToken = response['accessToken'] as String? ?? response['access_token'] as String?;
      if (newAccessToken == null) return false;
      await storageService.updateAccessToken(newAccessToken);
      return true;
    } on AppException catch (e) {
      AppLogger.error('Token refresh failed', error: e);
      return false;
    }
  }

  // ---- Auth ----

  /// [username] must satisfy the backend's Joi rule: alphanumeric, 3-30
  /// characters (see backend/src/utils/validators.js's `register` schema) —
  /// the backend has no separate "display name" field.
  Future<Map<String, dynamic>> register({
    required String username,
    required String email,
    required String password,
  }) {
    return _http.post(_uri('/auth/register'), body: {
      'username': username,
      'email': email,
      'password': password,
    });
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) {
    return _http.post(_uri('/auth/login'), body: {
      'email': email,
      'password': password,
    });
  }

  Future<Map<String, dynamic>> refresh(String refreshToken) {
    return _http.post(_uri('/auth/refresh'), body: {'refreshToken': refreshToken});
  }

  // ---- Rooms ----

  Future<Map<String, dynamic>> createRoom({
    required String name,
    required String accessType,
    String? password,
    int? maxParticipants,
  }) {
    return _authorized(() => _http.post(
          _uri('/rooms'),
          headers: _authHeaders,
          body: {
            'name': name,
            'accessType': accessType,
            if (password != null) 'password': password,
            if (maxParticipants != null) 'maxParticipants': maxParticipants,
          },
        ));
  }

  Future<Map<String, dynamic>> getRooms({int page = 1, int pageSize = 20}) {
    // Backend's paginationQuery Joi schema (backend/src/utils/validators.js)
    // expects `limit`, not `pageSize` — stripUnknown:true would otherwise
    // silently drop this and always fall back to the default page size.
    return _authorized(() => _http.get(
          _uri('/rooms', {'page': page, 'limit': pageSize}),
          headers: _authHeaders,
        ));
  }

  Future<Map<String, dynamic>> getRoom(String roomId) {
    return _authorized(() => _http.get(_uri('/rooms/$roomId'), headers: _authHeaders));
  }

  Future<Map<String, dynamic>> joinRoom(String roomId, {String? password}) {
    return _authorized(() => _http.post(
          _uri('/rooms/$roomId/join'),
          headers: _authHeaders,
          body: password != null ? {'password': password} : {},
        ));
  }

  Future<Map<String, dynamic>> leaveRoom(String roomId) {
    return _authorized(() => _http.post(_uri('/rooms/$roomId/leave'), headers: _authHeaders));
  }

  Future<Map<String, dynamic>> getRoomParticipants(String roomId) {
    return _authorized(
        () => _http.get(_uri('/rooms/$roomId/participants'), headers: _authHeaders));
  }

  Future<Map<String, dynamic>> getRoomMessages(String roomId, {int page = 1, int pageSize = 50}) {
    return _authorized(() => _http.get(
          _uri('/rooms/$roomId/messages', {'page': page, 'limit': pageSize}),
          headers: _authHeaders,
        ));
  }

  // ---- Recordings ----

  Future<Map<String, dynamic>> getRecordings({int page = 1, int pageSize = 20}) {
    return _authorized(() => _http.get(
          _uri('/recordings', {'page': page, 'limit': pageSize}),
          headers: _authHeaders,
        ));
  }

  Future<Map<String, dynamic>> getRecording(String recordingId) {
    return _authorized(
        () => _http.get(_uri('/recordings/$recordingId'), headers: _authHeaders));
  }

  // ---- Ops ----

  Future<Map<String, dynamic>> health() {
    return _http.get(_uri('/health'));
  }

  Future<Map<String, dynamic>> metrics() {
    return _http.get(_uri('/metrics'), headers: _authHeaders);
  }

  void dispose() => _http.close();
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR API_SERVICE:
// 1. Deduplicate concurrent refresh attempts with a single in-flight Future so N
//    parallel 401s don't fire N refresh requests against the backend simultaneously.
// 2. Add ETag/If-None-Match support for GET /rooms and GET /recordings to cut payload
//    size on poll-driven refreshes (pull-to-refresh, background sync).
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Medium
// IMPACT: Medium
