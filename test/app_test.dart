import 'package:calorie/core/api_client.dart';
import 'package:calorie/core/token_store.dart';
import 'package:calorie/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_backend.dart';

const _me = {
  'id': 1,
  'role': 'USER',
  'firstName': 'Ali',
  'email': 'ali@example.com',
};

Map<String, Object?> _day({
  num kcal = 1250,
  num? target = 2200,
  bool meals = true,
}) => {
  'summary': {
    'date': '2026-12-17',
    'kcalByType': {'LUNCH': kcal},
    'totals': {'kcal': kcal, 'protein': 63.5, 'fat': 40, 'carbs': 150},
    'target': target,
    'goal': 'LOSE',
    'meals': [
      if (meals) ...[
        {'mealId': 1, 'type': 'LUNCH', 'kcal': 850, 'title': 'Osh'},
        {'mealId': 2, 'type': 'SNACK', 'kcal': 400, 'title': null},
      ],
    ],
  },
  'previousDate': null,
  'nextDate': null,
};

void main() {
  late FakeBackend backend;

  Future<ResponseBody> healthy(RequestOptions r) async => switch (r.path) {
    '/auth/login' || '/auth/verify-email' || '/auth/refresh' => ok(tokens(1)),
    '/auth/register' => ok({'verificationRequired': true, 'expiresIn': 300}),
    '/me' => ok(_me),
    '/days/today' => ok(_day()),
    _ => ok(null),
  };

  /// [overrides]: ayrim yo'llar uchun boshqacha javob.
  Handler withOverrides(Map<String, ResponseBody Function()> overrides) =>
      (r) async => overrides[r.path]?.call() ?? await healthy(r);

  Future<void> start(
    WidgetTester tester, {
    Handler? handler,
    bool signedIn = false,
  }) async {
    FlutterSecureStorage.setMockInitialValues({
      if (signedIn) 'refreshToken': 'refresh0',
    });
    backend = FakeBackend(handler ?? healthy);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          apiClientProvider.overrideWith(
            (ref) => ApiClient(ref.watch(tokenStoreProvider), dio: backend.dio),
          ),
        ],
        child: const CalorieApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.byKey(ValueKey(label));
  Finder button(String label) => find.widgetWithText(FilledButton, label);

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> fillLogin(WidgetTester tester) async {
    await tester.enterText(field('Email'), ' ali@example.com ');
    await tester.enterText(field('Parol'), 'password123');
  }

  testWidgets("kirish: bosh sahifada bugungi ma'lumot chiqadi", (tester) async {
    await start(tester);
    await fillLogin(tester);
    await tap(tester, button('Kirish'));

    final login = backend.requests.firstWhere((r) => r.path == '/auth/login');
    expect(login.data, {'email': 'ali@example.com', 'password': 'password123'});
    expect(find.text('Salom, Ali'), findsOneWidget);
    expect(find.text('17 dekabr, Pay'), findsOneWidget);
    expect(find.text('1\u00A0250'), findsOneWidget);
    expect(find.text('2\u00A0200 kcal dan'), findsOneWidget);
    expect(find.text('63,5 g'), findsOneWidget);
    expect(find.text('Osh'), findsOneWidget);
    expect(find.text('Gazak'), findsOneWidget);
    expect(find.text('400 kcal'), findsOneWidget);
  });

  testWidgets("noto'g'ri maydonlar serverga yuborilmaydi", (tester) async {
    await start(tester);
    await tester.enterText(field('Email'), 'ali');
    await tap(tester, button('Kirish'));
    expect(find.text("To'g'ri email kiriting"), findsOneWidget);
    expect(find.text('Parolni kiriting'), findsOneWidget);
    expect(backend.requests, isEmpty);
  });

  testWidgets("parol xato: server matni ko'rinadi, ekran o'zgarmaydi", (
    tester,
  ) async {
    await start(
      tester,
      handler: withOverrides({
        '/auth/login': () => failure(
          401,
          'INVALID_CREDENTIALS',
          message: "Email yoki parol noto'g'ri.",
        ),
      }),
    );
    await fillLogin(tester);
    await tap(tester, button('Kirish'));
    expect(find.text("Email yoki parol noto'g'ri."), findsOneWidget);
    expect(button('Kirish'), findsOneWidget);
  });

  testWidgets("ro'yxatdan o'tish: kod kiritilgach bosh sahifa ochiladi", (
    tester,
  ) async {
    await start(tester);
    await tap(tester, find.text("Akkauntingiz yo'qmi? Ro'yxatdan o'ting"));
    await tester.enterText(field('Ism (ixtiyoriy)'), 'Ali');
    await fillLogin(tester);
    await tap(tester, button("Ro'yxatdan o'tish"));
    expect(find.text('Emailni tasdiqlang'), findsOneWidget);
    expect(find.textContaining('Kod amal qilish muddati'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123 456');
    await tester.pumpAndSettle();
    final verify = backend.requests.firstWhere(
      (r) => r.path == '/auth/verify-email',
    );
    expect(verify.data, {'email': 'ali@example.com', 'code': '123456'});
    expect(find.text('Salom, Ali'), findsOneWidget);
  });

  testWidgets("5 ta xato koddan keyin faqat yangi kod so'rash qoladi", (
    tester,
  ) async {
    await start(
      tester,
      handler: withOverrides({
        '/auth/login': () => failure(403, 'EMAIL_NOT_VERIFIED'),
        '/auth/verify-email': () => failure(
          400,
          'VERIFICATION_CODE_INVALID',
          message: "Kod noto'g'ri.",
        ),
      }),
    );
    await fillLogin(tester);
    await tap(tester, button('Kirish'));
    expect(backend.count('/auth/verify-email/resend'), 1);
    for (var i = 0; i < 5; i++) {
      await tester.enterText(find.byType(TextField), '00000$i');
      await tester.pumpAndSettle();
    }
    expect(find.textContaining("5 marta noto'g'ri"), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);

    // Bir daqiqadan keyin yangi kod so'rash ochiladi va maydon yana ishlaydi
    await tester.pump(const Duration(seconds: 61));
    await tap(tester, button('Kodni qayta yuborish'));
    expect(backend.count('/auth/verify-email/resend'), 2);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
  });

  testWidgets('band email: shu email bilan kirishga taklif', (tester) async {
    await start(
      tester,
      handler: withOverrides({
        '/auth/register': () =>
            failure(409, 'EMAIL_TAKEN', message: 'Bu email band.'),
      }),
    );
    await tap(tester, find.text("Akkauntingiz yo'qmi? Ro'yxatdan o'ting"));
    await fillLogin(tester);
    await tap(tester, button("Ro'yxatdan o'tish"));
    expect(find.text('Bu email band.'), findsOneWidget);
    await tap(tester, find.text('Shu email bilan kirish'));
    expect(button('Kirish'), findsOneWidget);
  });

  testWidgets("saqlangan seans: qayta kirish so'ralmaydi", (tester) async {
    await start(tester, signedIn: true);
    expect(find.text('Bugun'), findsOneWidget);
    expect(backend.requests.map((r) => r.path), [
      '/auth/refresh',
      '/me',
      '/days/today',
    ]);
  });

  testWidgets(
    "ochilishda internet yo'q: seans saqlanadi, qayta urinsa ochiladi",
    (tester) async {
      await start(
        tester,
        signedIn: true,
        handler: (r) async => throw DioException(requestOptions: r),
      );
      expect(find.textContaining("Internetga ulanib bo'lmadi"), findsOneWidget);
      backend.handler = healthy;
      await tap(tester, button('Qayta urinish'));
      expect(find.text('Salom, Ali'), findsOneWidget);
    },
  );

  testWidgets("yangilashda xato: eski ma'lumot ekranda qoladi", (tester) async {
    await start(tester, signedIn: true);
    backend.handler = withOverrides({
      '/days/today': () => failure(500, 'INTERNAL_ERROR'),
    });
    await tester.fling(find.text('Bugun'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.textContaining('Serverda xatolik'), findsOneWidget);
    expect(find.text('Osh'), findsOneWidget);
  });

  testWidgets("ilovaga qaytilganda ma'lumot yangilanadi", (tester) async {
    await start(tester, signedIn: true);
    backend.handler = withOverrides({
      '/days/today': () => ok(_day(kcal: 1900)),
    });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('1\u00A0900'), findsOneWidget);
  });

  testWidgets("norma va ovqat yo'q kun", (tester) async {
    await start(
      tester,
      signedIn: true,
      handler: withOverrides({
        '/days/today': () => ok(_day(kcal: 0, target: null, meals: false)),
      }),
    );
    expect(find.textContaining('Kunlik norma hisoblanmagan'), findsOneWidget);
    expect(find.textContaining("Bugun hali ovqat yo'q"), findsOneWidget);
  });

  testWidgets('chiqish: token serverda ham bekor qilinadi', (tester) async {
    await start(tester, signedIn: true);
    await tap(tester, find.byTooltip('Chiqish'));
    await tap(tester, find.widgetWithText(TextButton, 'Chiqish'));
    expect(button('Kirish'), findsOneWidget);
    expect(await TokenStore().readRefresh(), isNull);
    final logout = backend.requests.firstWhere((r) => r.path == '/auth/logout');
    expect(logout.data, {'refreshToken': 'refresh1'});
  });

  testWidgets("seans serverda bekor qilinsa, kirish ekrani ochiladi", (
    tester,
  ) async {
    await start(tester, signedIn: true);
    backend.handler = (_) async => failure(401, 'UNAUTHORIZED');
    await tester.fling(find.text('Bugun'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(button('Kirish'), findsOneWidget);
  });

  testWidgets('kichik ekran va katta shrift: hech narsa sig\'may qolmaydi', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await start(tester);
    await fillLogin(tester);
    await tap(tester, button('Kirish'));
    expect(find.text('Bugun'), findsOneWidget);
  });
}
