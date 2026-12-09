import 'dart:io';
import 'package:dio/dio.dart';
import '../../../../core/errors/app_exception.dart';
import '../../services/auth_service.dart';
import '../../services/connectivity_service.dart';
import 'mock_backend_engine.dart';

class MockBackendInterceptor extends Interceptor {
  MockBackendInterceptor({
    required this.engine,
    required this.connectivityService,
    required this.authService,
    this.simulatedDelay = const Duration(milliseconds: 220),
  });

  final MockBackendEngine engine;
  final ConnectivityService connectivityService;
  final AuthService authService;
  final Duration simulatedDelay;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final onlineBefore = await connectivityService.checkNow();
    if (!onlineBefore) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: const SocketException('No internet connection'),
          message: 'No internet connection.',
        ),
      );
      return;
    }

    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
      if (!connectivityService.isOnline) {
        handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
            error: const SocketException('Connection lost during request'),
            message: 'Internet connection lost during request.',
          ),
        );
        return;
      }
    }

    final authHeader = options.headers['Authorization'] as String?;
    final token = authHeader?.replaceFirst('Bearer ', '').trim() ?? '';
    if (!authService.isTokenValid(token)) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: options,
            statusCode: 401,
            data: {'message': 'Invalid or missing authentication token.'},
          ),
        ),
      );
      return;
    }

    try {
      final result = engine.handleRequest(
        method: options.method.toUpperCase(),
        path: options.path,
        body: options.data is Map<String, dynamic>
            ? options.data as Map<String, dynamic>
            : null,
        query: options.queryParameters,
        idempotencyKey: options.headers['Idempotency-Key'] as String?,
      );

      final response = Response<Object?>(
        requestOptions: options,
        statusCode: result.statusCode,
        data: result.data,
      );

      if (result.statusCode >= 200 && result.statusCode < 300) {
        handler.resolve(response);
      } else {
        handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: response,
            message: (result.data is Map && (result.data as Map)['message'] != null)
                ? (result.data as Map)['message'].toString()
                : 'HTTP ${result.statusCode}',
          ),
        );
      }
    } on ApiTimeoutException catch (e) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
          error: e,
          message: e.message,
        ),
      );
    }
  }
}
