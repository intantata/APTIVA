import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'config.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  static const _tokenKey = 'aptiva_token';
  final _storage = const FlutterSecureStorage();
  String? _token;

  /// Dipanggil saat server menjawab 401 padahal sudah login (token kedaluwarsa/dicabut).
  void Function()? onUnauthorized;

  bool get hasToken => _token != null && _token!.isNotEmpty;

  late final Dio _dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 90),
      receiveTimeout: const Duration(seconds: 120), // server gratis bisa "tidur" + verifikasi wajah
      headers: {'Accept': 'application/json'},
    ),
  )..interceptors.add(
      InterceptorsWrapper(onRequest: (options, handler) {
        if (hasToken) options.headers['Authorization'] = 'Bearer $_token';
        handler.next(options);
      }),
    );

  Future<void> loadToken() async {
    try {
      _token = await _storage.read(key: _tokenKey);
    } catch (_) {
      _token = null;
    }
  }

  Future<void> saveToken(String token) async {
    _token = token;
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<void> clearToken() async {
    _token = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
  }

  Future<Map<String, dynamic>> get(String path) => _send(() => _dio.get(path));

  Future<Map<String, dynamic>> post(String path, {Object? data}) =>
      _send(() => _dio.post(path, data: data));

  Future<Map<String, dynamic>> _send(Future<Response> Function() call) async {
    try {
      final res = await call();
      final body = res.data;
      return body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  ApiException _toException(DioException e) {
    final code = e.response?.statusCode;
    final data = e.response?.data;

    if (code == 401 && hasToken) onUnauthorized?.call();

    if (data is Map) {
      final errors = data['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) {
          return ApiException(first.first.toString(), code);
        }
      }
      if (data['message'] != null) {
        return ApiException(data['message'].toString(), code);
      }
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return ApiException(
          'Tidak dapat terhubung ke server. Periksa koneksi internet / alamat API.',
          code,
        );
      default:
        return ApiException('Terjadi kesalahan (${code ?? '-'}). Coba lagi.', code);
    }
  }
}
