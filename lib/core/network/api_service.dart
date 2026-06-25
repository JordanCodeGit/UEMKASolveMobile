import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/api_constants.dart';
import '../storage/secure_storage_service.dart';
import 'app_exception.dart';
import 'network_status_service.dart';

final apiServiceProvider = Provider<ApiService>((ref) {
  return ApiService(
    storage: ref.read(secureStorageServiceProvider),
  );
});

class ApiService {
  final SecureStorageService storage;
  late final Dio _dio;

  ApiService({required this.storage}) {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: const {
          'Accept': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await storage.readToken();

          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }

          if (options.data is FormData) {
            options.headers.remove('Content-Type');
            options.headers.remove(Headers.contentTypeHeader);
            options.contentType = 'multipart/form-data';
          } else {
            options.headers['Content-Type'] = 'application/json';
            options.contentType = Headers.jsonContentType;
          }

          debugPrint('API ${options.method} => ${options.uri}');
          debugPrint('API BODY => ${options.data}');

          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401) {
            await storage.clear();
          }

          handler.next(error);
        },
      ),
    );
  }

  Future<void> _ensureOnline() async {
    final isOnline = await InternetAccessGuard.isOnline();
    if (!isOnline) {
      throw AppException.noInternet();
    }
  }

  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? params,
  }) async {
    await _ensureOnline();

    try {
      return await _dio.get(
        path,
        queryParameters: params,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Uint8List> getBytes(
    String path, {
    Map<String, dynamic>? params,
  }) async {
    await _ensureOnline();

    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: params,
        options: Options(responseType: ResponseType.bytes),
      );

      final data = response.data;
      if (data == null) return Uint8List(0);
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Response<dynamic>> post(
    String path, {
    Object? body,
    Map<String, dynamic>? params,
  }) async {
    await _ensureOnline();

    try {
      return await _dio.post(
        path,
        data: body,
        queryParameters: params,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Response<dynamic>> put(
    String path, {
    Object? body,
    Map<String, dynamic>? params,
  }) async {
    await _ensureOnline();

    try {
      return await _dio.put(
        path,
        data: body,
        queryParameters: params,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Response<dynamic>> patch(
    String path, {
    Object? body,
    Map<String, dynamic>? params,
  }) async {
    await _ensureOnline();

    try {
      return await _dio.patch(
        path,
        data: body,
        queryParameters: params,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Response<dynamic>> delete(
    String path, {
    Object? body,
    Map<String, dynamic>? params,
  }) async {
    await _ensureOnline();

    try {
      return await _dio.delete(
        path,
        data: body,
        queryParameters: params,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }


  Future<Response<dynamic>> download(
    String path, {
    required String savePath,
    Map<String, dynamic>? params,
  }) async {
    await _ensureOnline();

    try {
      return await _dio.download(
        path,
        savePath,
        queryParameters: params,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: true,
        ),
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Response<dynamic>> postMultipart(
    String path, {
    required String filePath,
    required String fileField,
    Map<String, dynamic>? fields,
  }) async {
    await _ensureOnline();

    try {
      final formData = FormData.fromMap({
        ...?fields,
        fileField: await MultipartFile.fromFile(filePath),
      });

      return await _dio.post(
        path,
        data: formData,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  AppException _handleDioError(DioException e) {
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return AppException.noInternet();
    }

    final data = e.response?.data;
    final statusCode = e.response?.statusCode;
    final uri = e.requestOptions.uri.toString();

    String message = 'Terjadi kesalahan.';
    dynamic errors;

    if (data is Map) {
      final mapData = Map<String, dynamic>.from(data);

      message = mapData['message']?.toString() ??
          mapData['error']?.toString() ??
          message;

      errors = mapData['errors'];
    } else if (data is String && data.isNotEmpty) {
      final lowerData = data.toLowerCase();

      if (statusCode == 404 && lowerData.contains('<html')) {
        message =
            'Endpoint tidak ditemukan. URL yang dipanggil: $uri. Pastikan API_BASE_URL berisi /api dan backend yang dijalankan adalah backend terbaru.';
      } else {
        message = data;
      }
    } else if (e.message != null && e.message!.isNotEmpty) {
      message = e.message!;
    }

    debugPrint('API ERROR STATUS => $statusCode');
    debugPrint('API ERROR URL => $uri');
    debugPrint('API ERROR DATA => $data');
    debugPrint('API ERROR MESSAGE => $message');

    switch (statusCode) {
      case 401:
        return AppException.unauthorized(message);
      case 403:
        return AppException.forbidden(message);
      case 404:
        return AppException.unknown(message, statusCode: 404);
      case 422:
        return AppException.validation(message, errors: errors);
      case 500:
        return AppException.server(message);
      default:
        return AppException.unknown(
          message,
          statusCode: statusCode,
        );
    }
  }
}