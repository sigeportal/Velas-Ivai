import 'package:dio/dio.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';

class DioClient {
  static const Map<String, dynamic> defaultHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'ngrok-skip-browser-warning': 'true',
  };

  static BaseOptions getBaseOptions({
    String? baseUrl,
    Duration connectTimeout = const Duration(milliseconds: 50000),
    Duration receiveTimeout = const Duration(milliseconds: 50000),
    Map<String, dynamic>? extraHeaders,
    ValidateStatus? validateStatus,
  }) {
    final headers = Map<String, dynamic>.from(defaultHeaders);
    if (extraHeaders != null) {
      headers.addAll(extraHeaders);
    }
    return BaseOptions(
      baseUrl: baseUrl ?? '',
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      headers: headers,
      validateStatus: validateStatus,
    );
  }

  static Future<Dio> createDio({
    String? baseUrl,
    Duration connectTimeout = const Duration(milliseconds: 50000),
    Duration receiveTimeout = const Duration(milliseconds: 50000),
    Map<String, dynamic>? extraHeaders,
    ValidateStatus? validateStatus,
  }) async {
    final effectiveBaseUrl =
        baseUrl ?? await ConfigController.instance.getUrlBase();
    final options = getBaseOptions(
      baseUrl: effectiveBaseUrl,
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      extraHeaders: extraHeaders,
      validateStatus: validateStatus,
    );
    final dio = Dio(options);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers['ngrok-skip-browser-warning'] = 'true';
          return handler.next(options);
        },
      ),
    );
    return dio;
  }
}
