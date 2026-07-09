/// Base class for all application-level exceptions so call sites can catch
/// `AppException` broadly, or a specific subtype when they need to branch.
abstract class AppException implements Exception {
  const AppException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => '$runtimeType: $message'
      '${statusCode != null ? ' (status: $statusCode)' : ''}';
}

/// Thrown for any non-2xx HTTP response coming back from [ApiService].
class ServerException extends AppException {
  const ServerException(super.message, {super.statusCode});
}

/// Thrown when the device has no usable network connection.
class NetworkException extends AppException {
  const NetworkException([String message = 'No network connection available'])
      : super(message);
}

/// Thrown when a request fails auth (401) and the refresh-token flow also
/// fails, meaning the user must log in again.
class UnauthorizedException extends AppException {
  const UnauthorizedException([String message = 'Session expired, please log in again'])
      : super(message, statusCode: 401);
}

/// Thrown by the auth repository for invalid credentials / validation errors.
class AuthException extends AppException {
  const AuthException(super.message, {super.statusCode});
}

/// Thrown by webrtc_service when camera/mic/peer-connection setup fails.
class WebRTCException extends AppException {
  const WebRTCException(super.message);
}

/// Thrown by socket_service when the signaling connection cannot be
/// established or is forcibly closed by the server.
class SocketConnectionException extends AppException {
  const SocketConnectionException(super.message);
}

/// Thrown when a required runtime permission (camera/microphone) is denied.
class PermissionDeniedException extends AppException {
  const PermissionDeniedException(this.permissionName)
      : super('Permission denied: $permissionName');

  final String permissionName;
}

/// Thrown when local/cache storage read or write fails.
class StorageException extends AppException {
  const StorageException(super.message);
}

// ⚡ IMPROVEMENT SUGGESTIONS FOR EXCEPTIONS:
// 1. Attach a machine-readable `errorCode` (matching backend error codes) so the UI
//    can localize messages instead of showing raw server strings.
// 2. Add a `Sentry`/crash-reporting sink that all AppException subtypes funnel through
//    for production error visibility.
// PRIORITY: Medium
// IMPLEMENTATION_EFFORT: Low
// IMPACT: Medium
