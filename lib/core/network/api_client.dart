import 'package:dio/dio.dart';
import '../config/app_config.dart';
import 'api_exceptions.dart';

/// Thin wrapper around [Dio]. Repositories call [get]/[post] and get back
/// a decoded JSON map or a typed [ApiException] — they never touch Dio
/// directly, so retry/idempotency decisions can live in the sync engine
/// instead of being scattered across interceptors.
class ApiClient {
  final Dio _dio;

  ApiClient({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: const Duration(seconds: 5),
                receiveTimeout: const Duration(seconds: 5),
              ),
            );

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) {
    return _send(() => _dio.get(path, queryParameters: query));
  }

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> data, {Map<String, dynamic>? query}) {
    return _send(() => _dio.post(path, data: data, queryParameters: query));
  }

  Future<Map<String, dynamic>> _send(Future<Response> Function() request) async {
    try {
      final response = await request();
      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        throw const ApiTimeoutException();
      }
      if (e.type == DioExceptionType.connectionError) {
        throw const ApiOfflineException();
      }
      final response = e.response;
      if (response != null) {
        final body = response.data is Map ? Map<String, dynamic>.from(response.data as Map) : null;
        throw ApiServerException(
          response.statusCode ?? 0,
          body,
          (body?['reason'] as String?) ?? (body?['message'] as String?) ?? 'Server error (${response.statusCode}).',
        );
      }
      throw const ApiOfflineException();
    }
  }
}
