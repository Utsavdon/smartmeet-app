import 'dart:convert';
import 'package:http/http.dart' as http;
import '../errors/exceptions.dart';
import '../utils/logger.dart';

/// Thin wrapper around `package:http`'s Client that centralizes:
/// - JSON encode/decode
/// - timeout handling
/// - mapping non-2xx responses to [AppException] subtypes
///
/// It intentionally knows nothing about auth tokens — `ApiService` layers
/// that on top so this class stays a reusable, testable primitive.
class AppHttpClient {
  AppHttpClient({http.Client? client, this.timeout = const Duration(seconds: 15)})
      : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  Future<Map<String, dynamic>> get(
    Uri uri, {
    Map<String, String>? headers,
  }) async {
    return _send(() => _client.get(uri, headers: headers));
  }

  Future<Map<String, dynamic>> post(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) async {
    return _send(() => _client.post(
          uri,
          headers: {'Content-Type': 'application/json', ...?headers},
          body: body != null ? jsonEncode(body) : null,
        ));
  }

  Future<Map<String, dynamic>> put(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) async {
    return _send(() => _client.put(
          uri,
          headers: {'Content-Type': 'application/json', ...?headers},
          body: body != null ? jsonEncode(body) : null,
        ));
  }

  Future<Map<String, dynamic>> delete(
    Uri uri, {
    Map<String, String>? headers,
  }) async {
    return _send(() => _client.delete(uri, headers: headers));
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() request,
  ) async {
    late http.Response response;
    try {
      response = await request().timeout(timeout);
    } on Exception catch (e) {
      AppLogger.error('HTTP request failed', error: e);
      throw NetworkException('Unable to reach server: $e');
    }

    final int status = response.statusCode;
    final String rawBody = response.body.isEmpty ? '{}' : response.body;

    Map<String, dynamic> decoded;
    try {
      final dynamic parsed = jsonDecode(rawBody);
      decoded = parsed is Map<String, dynamic> ? parsed : {'data': parsed};
    } on FormatException {
      decoded = {'message': rawBody};
    }

    if (status == 401) {
      throw UnauthorizedException(decoded['message'] as String? ?? 'Unauthorized');
    }
    if (status < 200 || status >= 300) {
      throw ServerException(
        decoded['message'] as String? ?? 'Request failed with status $status',
        statusCode: status,
      );
    }
    return decoded;
  }

  void close() => _client.close();
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR HTTP_CLIENT:
// 1. Add request/response interceptors (e.g. a chain of middleware) for correlation
//    IDs and structured request logging, useful when correlating client bug reports
//    with backend logs.
// 2. Add automatic retry-with-backoff for idempotent GET requests on 5xx/timeout,
//    mirroring connection_service's backoff strategy for consistency.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Medium
