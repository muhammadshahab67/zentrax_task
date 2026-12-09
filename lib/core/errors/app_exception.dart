sealed class AppException implements Exception {
  const AppException(this.message, {this.statusCode, this.cause});

  final String message;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() => message;
}

class NetworkDisconnectedException extends AppException {
  const NetworkDisconnectedException([
    super.message = 'No internet connection. Please check your network and try again.',
  ]);
}

class ApiTimeoutException extends AppException {
  const ApiTimeoutException([
    super.message = 'The request timed out. Please try again.',
  ]);
}

class UnauthorizedException extends AppException {
  const UnauthorizedException([
    super.message = 'Your session expired. Please try again.',
  ]) : super(statusCode: 401);
}

class UnexpectedResponseException extends AppException {
  const UnexpectedResponseException([
    super.message = 'Received an unexpected response from the server.',
    Object? cause,
  ]) : super(cause: cause);
}

class RideConflictException extends AppException {
  const RideConflictException(
    super.message, {
    int statusCode = 409,
  }) : super(statusCode: statusCode);
}

class ServerException extends AppException {
  const ServerException(
    super.message, {
    super.statusCode,
  });
}
