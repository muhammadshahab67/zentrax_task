import 'package:dio/dio.dart';
import '../../features/booking/services/auth_service.dart';
import '../config/app_environment.dart';
import '../errors/app_exception.dart';

class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.authService, required this.dio});

  final AuthService authService;
  final Dio dio;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await authService.getAccessToken();
    options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 401 &&
        err.requestOptions.extra['auth_retried'] != true) {
      final newToken = await authService.refreshToken();
      final options = err.requestOptions;
      options.headers['Authorization'] = 'Bearer $newToken';
      options.extra['auth_retried'] = true;
      try {
        final response = await dio.fetch<Object?>(options);
        handler.resolve(response);
        return;
      } on DioException catch (retryErr) {
        handler.next(retryErr);
        return;
      }
    }
    handler.next(err);
  }
}

class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required this.dio,
    this.maxRetries = AppEnvironment.maxRetries,
    this.baseDelay = const Duration(milliseconds: 250),
  });

  final Dio dio;
  final int maxRetries;
  final Duration baseDelay;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final attempt = (err.requestOptions.extra['retry_attempt'] as int?) ?? 0;
    final canRetryMethod = err.requestOptions.method.toUpperCase() == 'GET' ||
        err.requestOptions.headers.containsKey('Idempotency-Key') ||
        err.requestOptions.path.endsWith('/estimate');

    final isTransient = err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        (err.response?.statusCode != null && err.response!.statusCode! >= 500);

    if (canRetryMethod && isTransient && attempt < maxRetries) {
      final nextAttempt = attempt + 1;
      err.requestOptions.extra['retry_attempt'] = nextAttempt;
      if (baseDelay > Duration.zero) {
        await Future<void>.delayed(baseDelay * nextAttempt);
      }
      try {
        final response = await dio.fetch<Object?>(err.requestOptions);
        handler.resolve(response);
        return;
      } on DioException catch (retryErr) {
        handler.next(retryErr);
        return;
      }
    }
    handler.next(err);
  }
}

class ApiClient {
  ApiClient({
    required AuthService authService,
    Dio? dio,
    Interceptor? mockInterceptor,
    Duration retryDelay = const Duration(milliseconds: 250),
  }) : dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppEnvironment.apiBaseUrl,
                connectTimeout: AppEnvironment.connectTimeout,
                receiveTimeout: AppEnvironment.receiveTimeout,
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            ) {
    this.dio.interceptors.addAll([
      AuthInterceptor(authService: authService, dio: this.dio),
      RetryInterceptor(dio: this.dio, baseDelay: retryDelay),
      if (mockInterceptor != null) mockInterceptor,
    ]);
  }

  final Dio dio;

  static AppException mapDioError(DioException err) {
    if (err.type == DioExceptionType.connectionError) {
      return const NetworkDisconnectedException();
    }
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.sendTimeout) {
      return const ApiTimeoutException();
    }

    final status = err.response?.statusCode;
    final data = err.response?.data;
    final serverMsg = data is Map && data['message'] != null
        ? data['message'].toString()
        : err.message ?? 'Request failed';

    if (status == 401) {
      return UnauthorizedException(serverMsg);
    }
    if (status == 409) {
      return RideConflictException(serverMsg);
    }
    if (status != null && status >= 400) {
      return ServerException(serverMsg, statusCode: status);
    }
    return UnexpectedResponseException(serverMsg, err);
  }
}
