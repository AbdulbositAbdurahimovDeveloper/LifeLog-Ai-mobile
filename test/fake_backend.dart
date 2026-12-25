import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef Handler = Future<ResponseBody> Function(RequestOptions request);

/// Tarmoq o'rniga: so'rovlarni yozib boradi va [handler] javobini qaytaradi.
class FakeBackend implements HttpClientAdapter {
  FakeBackend(this.handler);

  Handler handler;
  final requests = <RequestOptions>[];

  int count(String path) => requests.where((r) => r.path == path).length;

  Dio get dio => Dio()..httpClientAdapter = this;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody ok(Object? data) =>
    ResponseBody.fromString(jsonEncode({'success': true, 'data': data}), 200);

ResponseBody failure(
  int status,
  String code, {
  String message = 'matn',
  List<Map<String, String>>? fieldErrors,
  int? retryAfter,
}) => ResponseBody.fromString(
  jsonEncode({
    'success': false,
    'error': {
      'status': status,
      'code': code,
      'message': message,
      'fieldErrors': ?fieldErrors,
    },
  }),
  status,
  headers: {
    if (retryAfter != null) 'retry-after': ['$retryAfter'],
  },
);

Map<String, Object> tokens(int n) => {
  'accessToken': 'access$n',
  'refreshToken': 'refresh$n',
  'expiresIn': 900,
};

String? bearer(RequestOptions r) => r.headers['Authorization'] as String?;
