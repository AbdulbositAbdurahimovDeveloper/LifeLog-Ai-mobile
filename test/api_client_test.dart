import 'dart:async';

import 'package:calorie/core/api_client.dart';
import 'package:calorie/core/api_error.dart';
import 'package:calorie/core/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TokenStore store;
  late FakeBackend backend;
  late ApiClient api;
  late int expired;

  void setUpWith(
    Handler handler, {
    String? refresh = 'refresh1',
    String? access,
  }) {
    FlutterSecureStorage.setMockInitialValues({'refreshToken': ?refresh});
    store = TokenStore()..access = access;
    backend = FakeBackend(handler);
    expired = 0;
    api = ApiClient(store, dio: backend.dio)
      ..onSessionExpired = () => expired++;
  }

  /// access2 yaroqli, undan oldingisi eskirgan.
  Future<ResponseBody> rotating(RequestOptions r) async {
    if (r.path == '/auth/refresh') {
      return (r.data as Map)['refreshToken'] == 'refresh1'
          ? ok(tokens(2))
          : failure(401, 'UNAUTHORIZED');
    }
    return bearer(r) == 'Bearer access2'
        ? ok(r.path)
        : failure(401, 'UNAUTHORIZED');
  }

  Matcher throwsCode(String code) =>
      throwsA(isA<ApiError>().having((e) => e.code, 'code', code));

  test("401 da token yangilanadi, saqlanadi va so'rov qaytariladi", () async {
    setUpWith(rotating, access: 'access1');
    expect(await api.get('/me'), '/me');
    expect(store.access, 'access2');
    expect(await store.readRefresh(), 'refresh2');
  });

  test(
    "ilova qayta ochilganda avval refresh ketadi, bekorga 401 bo'lmaydi",
    () async {
      setUpWith(rotating);
      await api.get('/me');
      expect(backend.requests.map((r) => r.path), ['/auth/refresh', '/me']);
    },
  );

  test('parallel 401 larda faqat bitta refresh yuboriladi', () async {
    setUpWith(rotating, access: 'access1');
    final got = await Future.wait([
      api.get('/a'),
      api.get('/b'),
      api.get('/c'),
    ]);
    expect(got, ['/a', '/b', '/c']);
    expect(backend.count('/auth/refresh'), 1);
  });

  test('kechikkan 401 yangilangan tokenni yana yangilamaydi', () async {
    final slow = Completer<void>();
    setUpWith((r) async {
      if (r.path == '/slow' && bearer(r) == 'Bearer access1') await slow.future;
      return rotating(r);
    }, access: 'access1');
    final late = api.get('/slow');
    await api.get('/fast');
    slow.complete();
    expect(await late, '/slow');
    expect(backend.count('/auth/refresh'), 1);
  });

  test("refresh ham 401 bo'lsa seans tugaydi", () async {
    setUpWith((_) async => failure(401, 'UNAUTHORIZED'), access: 'access1');
    await expectLater(api.get('/me'), throwsCode('UNAUTHORIZED'));
    expect(await store.readRefresh(), isNull);
    expect(store.access, isNull);
    expect(expired, 1);
  });

  test("internet uzilsa yoki server yiqilsa, token o'chmaydi", () async {
    setUpWith((r) async => throw DioException(requestOptions: r));
    await expectLater(api.get('/me'), throwsCode('NETWORK'));
    backend.handler = (_) async =>
        ResponseBody.fromString('<html>502</html>', 502);
    await expectLater(api.get('/me'), throwsCode('INTERNAL_ERROR'));
    expect(await store.readRefresh(), 'refresh1');
    expect(expired, 0);
  });

  test(
    "refresh javobi kelguncha chiqib ketilsa, token qayta yozilmaydi",
    () async {
      final gate = Completer<void>();
      setUpWith((r) async {
        await gate.future;
        return rotating(r);
      });
      final call = expectLater(api.get('/me'), throwsCode('UNAUTHORIZED'));
      await pumpEventQueue();
      await store.clear();
      gate.complete();
      await call;
      expect(await store.readRefresh(), isNull);
      expect(expired, 0);
    },
  );

  test("INVALID_CREDENTIALS refresh boshlamaydi", () async {
    setUpWith(
      (_) async => failure(401, 'INVALID_CREDENTIALS'),
      access: 'access1',
    );
    await expectLater(
      api.post('/me/password'),
      throwsCode('INVALID_CREDENTIALS'),
    );
    expect(backend.count('/auth/refresh'), 0);
  });

  test(
    "kirish so'rovida token yuborilmaydi, xato tafsiloti o'qiladi",
    () async {
      setUpWith(
        (_) async => failure(
          429,
          'RATE_LIMITED',
          message: "Juda ko'p urinish.",
          fieldErrors: [
            {'field': 'email', 'message': 'xato'},
          ],
          retryAfter: 30,
        ),
        access: 'access1',
      );
      try {
        await api.post('/auth/login', json: {}, auth: false);
        fail('xato kutilgan edi');
      } on ApiError catch (e) {
        expect(bearer(backend.requests.single), isNull);
        expect(e.fieldErrors, {'email': 'xato'});
        expect(
          errorMessage(e),
          "Juda ko'p urinish. 30 soniyadan keyin urinib ko'ring.",
        );
      }
    },
  );

  test(
    "rasm yuklashda 401: token yangilanib, forma qayta qurib yuboriladi",
    () async {
      backend.handler = (r) async => r.path == '/auth/refresh'
          ? ok(tokens(2))
          : bearer(r) == 'Bearer access2'
          ? ok('tayyor')
          : failure(401, 'UNAUTHORIZED');
      await store.save(tokens(1).cast<String, dynamic>());
      var built = 0;
      final data = await api.upload('/meals', () async {
        built++;
        return FormData.fromMap({'caption': 'osh'});
      });
      expect(data, 'tayyor');
      // FormData bir martalik: har urinishga yangisi
      expect(built, 2);
      expect(backend.count('/meals'), 2);
    },
  );
}
