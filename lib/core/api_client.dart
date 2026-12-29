import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_error.dart';
import 'token_store.dart';

/// Boshqa backend uchun: flutter run --dart-define=API_URL=http://10.0.2.2:8080/api/v1
const apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'https://api.lifelogai.abdulbosit.uz/api/v1',
);

final tokenStoreProvider = Provider((_) => TokenStore());
final apiClientProvider = Provider(
  (ref) => ApiClient(ref.watch(tokenStoreProvider)),
);

class ApiClient {
  ApiClient(this._tokens, {Dio? dio}) : _dio = dio ?? Dio() {
    _dio.options = BaseOptions(
      baseUrl: apiUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      responseType: ResponseType.plain,
      validateStatus: (_) => true,
    );
  }

  final Dio _dio;
  final TokenStore _tokens;

  /// Seans server tomonidan tugatilganda chaqiriladi.
  void Function()? onSessionExpired;

  Future<void>? _refreshing;

  Future<dynamic> get(String path) => _authorized('GET', path);

  /// [auth] false: token yuborilmaydi va 401 da yangilanmaydi (kirish so'rovlari).
  /// [slow]: AI javobi kutiladigan so'rovlar.
  Future<dynamic> post(
    String path, {
    Object? json,
    bool auth = true,
    bool slow = false,
  }) => auth
      ? _authorized('POST', path, body: () => json, slow: slow)
      : _send('POST', path, body: json);

  Future<dynamic> patch(String path, Object json) =>
      _authorized('PATCH', path, body: () => json, slow: true);

  Future<dynamic> put(String path, Object json) =>
      _authorized('PUT', path, body: () => json);

  Future<dynamic> delete(String path) => _authorized('DELETE', path);

  /// Rasm yuklash. [form] funksiya: `FormData` faqat bir marta yuboriladi,
  /// token yangilangach qayta qurish kerak.
  Future<dynamic> upload(String path, Future<FormData> Function() form) =>
      _authorized('POST', path, body: form, slow: true);

  Future<dynamic> _authorized(
    String method,
    String path, {
    FutureOr<Object?> Function()? body,
    bool slow = false,
  }) async {
    if (_tokens.access == null) await _refresh();
    final used = _tokens.access;
    Future<dynamic> send() async => _send(
      method,
      path,
      body: await body?.call(),
      access: _tokens.access,
      slow: slow,
    );
    try {
      return await send();
    } on ApiError catch (e) {
      // INVALID_CREDENTIALS: joriy parol noto'g'ri, seans joyida
      if (e.status != 401 || e.code == 'INVALID_CREDENTIALS') rethrow;
      // Shu orada boshqa so'rov tokenni yangilagan bo'lsa, yana yangilash kerak emas
      if (_tokens.access == used) await _refresh();
      return send();
    }
  }

  /// Bir vaqtda faqat bitta refresh: kech qolgan ikkinchisi seansni bekor qiladi.
  Future<void> _refresh() =>
      _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<void> _doRefresh() async {
    final token = await _tokens.readRefresh();
    if (token == null) throw const ApiError.unauthorized();
    try {
      final data = await _send(
        'POST',
        '/auth/refresh',
        body: {'refreshToken': token},
      );
      // Javob kelguncha odam chiqib ketgan bo'lsa, tokenni qayta yozmaymiz
      if (await _tokens.readRefresh() != token) {
        throw const ApiError.unauthorized();
      }
      await _tokens.save(data as Map<String, dynamic>);
    } on ApiError catch (e) {
      // Internet yoki server xatosida seans saqlanib qoladi
      final ended = e.status == 401 || e.code == 'ACCOUNT_BLOCKED';
      if (ended && await _tokens.readRefresh() == token) {
        await _tokens.clear();
        onSessionExpired?.call();
      }
      rethrow;
    }
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    String? access,
    bool slow = false,
  }) async {
    final Response<String> res;
    try {
      res = await _dio.request<String>(
        path,
        data: body,
        options: Options(
          method: method,
          // AI tahlili va rasm yuklash sekin tarmoqda uzoq davom etadi
          sendTimeout: body is FormData ? const Duration(seconds: 120) : null,
          receiveTimeout: slow ? const Duration(seconds: 150) : null,
          headers: {if (access != null) 'Authorization': 'Bearer $access'},
        ),
      );
    } on DioException {
      throw const ApiError.network();
    }

    final status = res.statusCode ?? 0;
    final reply = _decode(res.data);
    if (status >= 200 && status < 300 && reply?['success'] == true) {
      return reply!['data'];
    }
    final error = reply?['error'];
    if (error is! Map) throw ApiError(status, 'INTERNAL_ERROR');
    throw ApiError(
      status,
      error['code'] as String? ?? 'INTERNAL_ERROR',
      message: error['message'] as String?,
      fieldErrors: {
        for (final f in (error['fieldErrors'] as List?) ?? const [])
          f['field'] as String: f['message'] as String,
      },
      retryAfter: int.tryParse(res.headers.value('retry-after') ?? ''),
    );
  }

  /// Oldidagi server (nginx) JSON o'rniga HTML qaytarishi mumkin.
  static Map<String, dynamic>? _decode(String? text) {
    try {
      final value = jsonDecode(text ?? '');
      return value is Map<String, dynamic> ? value : null;
    } on FormatException {
      return null;
    }
  }
}
