/// Base typed exception for FreshGuard domain and service errors.
class AppException implements Exception {
  final String message;

  const AppException(this.message);

  @override
  String toString() => message;
}

/// Thrown when Firebase Auth login or RBAC verification fails.
class AuthException extends AppException {
  const AuthException(super.message);
}

/// Thrown when a device has no internet connection or a network error occurs.
class NetworkException extends AppException {
  const NetworkException(super.message);
}

/// Thrown when the facility AI quota (5 requests per 10 minutes) is exceeded.
class RateLimitException extends AppException {
  const RateLimitException(super.message);
}

/// Thrown when the AI proxy exceeds the 5.0-second hard timeout.
class TimeoutException extends AppException {
  const TimeoutException(super.message);
}

/// Thrown when form inputs fail domain validation rules.
class ValidationException extends AppException {
  const ValidationException(super.message);
}
