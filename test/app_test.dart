import 'package:calorie/app/theme.dart';
import 'package:calorie/core/api_client.dart';
import 'package:calorie/core/api_error.dart';
import 'package:calorie/core/glass.dart';
import 'package:calorie/core/open_url.dart';
import 'package:calorie/core/pickers.dart';
import 'package:calorie/core/token_store.dart';
import 'package:calorie/core/ui.dart';
import 'package:calorie/features/auth/google.dart';
import 'package:calorie/features/day/history_screen.dart';
import 'package:calorie/features/day/today_screen.dart';
import 'package:calorie/features/notifications/notifications_screen.dart';
import 'package:calorie/features/profile/profile_screen.dart';
import 'package:calorie/features/profile/security_screen.dart';
import 'package:calorie/features/push/push.dart';
import 'package:calorie/features/update/update_page.dart';
import 'package:calorie/features/weight/weight_screen.dart';
import 'package:calorie/main.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoDatePicker, CupertinoIcons;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassModalSheet;
import 'package:material_ui/material_ui.dart';

import 'fake_backend.dart';
import 'fake_camera.dart';
import 'fake_push.dart';

const _me = {
  'id': 1,
  'role': 'USER',
  'firstName': 'Ali',
  'email': 'ali@example.com',
  'plan': 'FREE',
  'pushTokenRequired': true,
};

const _profile = {
  'sex': 'MALE',
  'age': 25,
  'heightCm': 175,
  'weightKg': 80,
  'activity': 'MODERATE',
  'goal': 'LOSE',
  'dailyTargetKcal': 2200,
  'targetManual': false,
  'belowFloor': false,
  'onboardingCompleted': true,
  'timezone': 'Asia/Tashkent',
  'reminderEnabled': true,
  'reminderTime': '20:30:00',
};

List<Object?> _week() => [
  for (var d = 11; d <= 17; d++)
    (_day(kcal: d * 100)['summary'] as Map)..['date'] = '2026-12-$d',
];

Map<String, Object?> _meal({
  int id = 7,
  bool question = false,
  String status = 'DRAFT',
}) => {
  'id': id,
  'status': status,
  'mealType': 'LUNCH',
  'inputType': 'TEXT',
  'items': [
    {'position': 0, 'name': 'Palov', 'grams': 200, 'kcal': 400},
  ],
  'totals': {'kcal': 400, 'protein': 10, 'fat': 12, 'carbs': 55},
  'currentQuestion': question
      ? {
          'key': 3,
          'itemIndex': 0,
          'type': 'GRAMS',
          'text': 'Qancha yedingiz?',
          'options': ['200', '300'],
          'optionLabels': ['Kichik likop · 200 g', 'Katta likop · 300 g'],
        }
      : null,
};

const _user = {
  'id': 2,
  'firstName': 'Vali',
  'email': 'vali@example.com',
  'role': 'USER',
  'plan': 'FREE',
  'telegramId': null,
  'createdAt': '2026-12-01T10:00:00Z',
  'blocked': false,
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
  // Ilova tashqarida ochgan havolalar
  final opened = <String>[];
  var canOpen = true;

  setUp(() {
    opened.clear();
    canOpen = true;
    // Telefon vaqt mintaqasi (platforma kanali)
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          (_) async => 'Asia/Tashkent',
        );
  });

  Future<ResponseBody> healthy(RequestOptions r) async => switch (r.path
      .split('?')
      .first) {
    '/auth/login' ||
    '/auth/google' ||
    '/auth/verify-email' ||
    '/auth/refresh' => ok(tokens(1)),
    '/auth/register' => ok({'verificationRequired': true, 'expiresIn': 300}),
    '/auth/telegram-code' => ok({
      'requestId': 'req1',
      'botUrl': 'https://t.me/MyCalorieAIBot?start=login_req1',
      'expiresIn': 300,
    }),
    '/auth/telegram-code/verify' => ok(tokens(1)),
    '/me' => ok(_me),
    '/me/profile' => ok(_profile),
    '/me/limits' => ok({'dailyTokenLimit': 1000, 'usedToday': 250}),
    '/days/today' => ok(_day()),
    '/days/week' => ok(_week()),
    '/weight' when r.method == 'GET' => ok([
      {'date': '2026-12-10', 'kg': 81},
      {'date': '2026-12-17', 'kg': 80},
    ]),
    '/weight' => ok({'current': 80.1, 'newTarget': 2190}),
    '/meals' => ok([_meal(question: true)]),
    '/meals/7/answers' => ok(_meal()),
    '/meals/1' => ok(_meal(id: 1, status: 'SAVED')),
    '/meals/1/items/0' => ok(_meal(id: 1, status: 'SAVED')),
    '/meals/1/photos' => ok(<Object>[]),
    '/admin/users' => ok({
      'content': [_user],
      'page': 0,
      'totalPages': 1,
      'totalElements': 1,
    }),
    '/admin/users/2' => ok(_user),
    '/admin/users/2/audit' ||
    '/admin/audit' => ok({'content': <Object>[], 'page': 0, 'totalPages': 0}),
    _ => ok(null),
  };

  /// [overrides]: ayrim yo'llar uchun boshqacha javob.
  Handler withOverrides(Map<String, ResponseBody Function()> overrides) =>
      (r) async => overrides[r.path]?.call() ?? await healthy(r);

  Future<void> start(
    WidgetTester tester, {
    Handler? handler,
    bool signedIn = false,
    Future<String> Function()? google,
    Push? push,
  }) async {
    FlutterSecureStorage.setMockInitialValues({
      if (signedIn) 'refreshToken': 'refresh0',
    });
    backend = FakeBackend(handler ?? healthy);
    // Baland ekran: ro'yxatdagi hamma narsa quriladi
    if (tester.view.devicePixelRatio != 1) {
      tester.view.physicalSize = const Size(500, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          apiClientProvider.overrideWith(
            (ref) => ApiClient(ref.watch(tokenStoreProvider), dio: backend.dio),
          ),
          if (google != null) googleIdTokenProvider.overrideWithValue(google),
          pushProvider.overrideWithValue(push),
          openUrlProvider.overrideWithValue((url) async {
            opened.add('$url');
            return canOpen;
          }),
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

  /// Chizg'ich yoki ro'yxatni [value] gacha suradi.
  Future<void> slide(WidgetTester tester, num value) async {
    final picker = find.byType(NumberPicker);
    final spec = tester.widget<NumberPicker>(picker).spec;
    final gap = spec.kind == PickerKind.wheel ? 68.0 : 12.0;
    tester
        .state<ScrollableState>(
          find.descendant(of: picker, matching: find.byType(Scrollable)),
        )
        .position
        .jumpTo((value - spec.min) / spec.step * gap);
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
    expect(find.text('Yana 950 kcal mumkin'), findsOneWidget);
  });

  group('push', () {
    testWidgets('ruxsat faqat kirgandan keyin so\'raladi', (tester) async {
      final push = FakePush();
      await start(tester, push: push);
      expect(push.asked, 0);
      await fillLogin(tester);
      await tap(tester, button('Kirish'));
      expect(push.asked, 1);
    });

    testWidgets("xabar bosilsa ochiq sahifa yopilib, Bugun ochiladi", (
      tester,
    ) async {
      final push = FakePush();
      await start(tester, signedIn: true, push: push);
      await tap(tester, find.text('Osh'));
      expect(find.text('Salom, Ali'), findsNothing);

      push.opened.add('/today');
      await tester.pumpAndSettle();
      expect(find.text('Salom, Ali'), findsOneWidget);
    });

    testWidgets("xabar bosilsa boshqa bo'limdan Bugun'ga qaytadi", (
      tester,
    ) async {
      final push = FakePush();
      await start(tester, signedIn: true, push: push);
      await tap(tester, find.text('Vazn').last);
      expect(find.text('Salom, Ali'), findsNothing);

      // Notanish yoki bo'sh havola joyidan qo'zg'atmaydi
      push.opened
        ..add('/boshqa')
        ..add(null);
      await tester.pumpAndSettle();
      expect(find.text('Salom, Ali'), findsNothing);

      push.opened.add('/today');
      await tester.pumpAndSettle();
      expect(find.text('Salom, Ali'), findsOneWidget);
    });

    testWidgets("saytdagi har bir sahifa havolasi o'z ekranini ochadi", (
      tester,
    ) async {
      final screens = <String, Type>{
        '/': TodayScreen,
        '/today': TodayScreen,
        '/history': HistoryScreen,
        '/weight': WeightScreen,
        '/profile': ProfileScreen,
        '/profile/security': SecurityScreen,
        '/android': UpdatePage,
        '/notifications': NotificationsScreen,
      };
      // Yangi sahifa qo'shilsa, bu yerda ham ko'rinsin
      expect(screens.keys.toSet(), appPages.keys.toSet());

      final push = FakePush();
      await start(tester, signedIn: true, push: push);
      for (final MapEntry(key: link, value: screen) in screens.entries) {
        push.opened.add(link);
        await tester.pumpAndSettle();
        expect(find.byType(screen).hitTestable(), findsOneWidget, reason: link);
      }
      // Ustma-ust ochilgan sahifalar yig'ilib qolmaydi
      push.opened.add('/weight');
      await tester.pumpAndSettle();
      expect(find.byType(UpdatePage), findsNothing);
      expect(find.byType(SecurityScreen), findsNothing);
    });

    testWidgets('yopiq ilovani ochgan xabar va ishlamagan Firebase', (
      tester,
    ) async {
      await start(tester, signedIn: true, push: FakePush(initial: '/today'));
      expect(find.text('Salom, Ali'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      final broken = FakePush(works: false);
      await start(tester, signedIn: true, push: broken);
      expect(find.text('Salom, Ali'), findsOneWidget);
      expect(broken.asked, 0);
    });

    List<RequestOptions> sent(String method) => backend.requests
        .where((r) => r.path == '/me/push-token' && r.method == method)
        .toList();

    testWidgets('token kirgach va almashganda serverga boradi', (tester) async {
      final push = FakePush();
      await start(tester, push: push);
      expect(sent('PUT'), isEmpty);
      await fillLogin(tester);
      await tap(tester, button('Kirish'));
      expect(sent('PUT').single.data, {'token': 'fcm1', 'platform': 'ANDROID'});

      push.refreshed.add('fcm2');
      await tester.pumpAndSettle();
      expect(sent('PUT').last.data, {'token': 'fcm2', 'platform': 'ANDROID'});
    });

    testWidgets('server tokenni bilsa faqat almashgani yuboriladi', (
      tester,
    ) async {
      final push = FakePush();
      await start(
        tester,
        signedIn: true,
        push: push,
        handler: withOverrides({
          '/me': () => ok({..._me, 'pushTokenRequired': false}),
        }),
      );
      expect(push.asked, 1);
      expect(sent('PUT'), isEmpty);

      push.refreshed.add('fcm2');
      await tester.pumpAndSettle();
      expect(sent('PUT').single.data, {'token': 'fcm2', 'platform': 'ANDROID'});
    });

    testWidgets('ruxsat berilmasa token yuborilmaydi', (tester) async {
      await start(tester, signedIn: true, push: FakePush(allowed: false));
      expect(find.text('Salom, Ali'), findsOneWidget);
      expect(sent('PUT'), isEmpty);
    });

    testWidgets("token yetib bormasa ilova ishlayveradi", (tester) async {
      await start(
        tester,
        signedIn: true,
        push: FakePush(),
        handler: withOverrides({
          '/me/push-token': () => failure(500, 'INTERNAL_ERROR'),
        }),
      );
      expect(sent('PUT'), hasLength(1));
      expect(find.text('Salom, Ali'), findsOneWidget);
    });

    Future<void> leave(WidgetTester tester) async {
      await tap(tester, find.text('Profil'));
      await tap(tester, find.text('Chiqish'));
      await tap(tester, find.text('Chiqish').last);
    }

    testWidgets("chiqishda token seans yopilishidan oldin o'chadi", (
      tester,
    ) async {
      final push = FakePush();
      await start(tester, signedIn: true, push: push);
      await leave(tester);

      expect(button('Kirish'), findsOneWidget);
      expect(push.deleted, 1);
      expect(bearer(sent('DELETE').single), 'Bearer access1');
      final paths = [for (final r in backend.requests) r.path];
      expect(
        paths.lastIndexOf('/me/push-token'),
        lessThan(paths.indexOf('/auth/logout')),
      );
      // Chiqqandan keyin almashgan token yuborilmaydi
      push.refreshed.add('fcm3');
      await tester.pumpAndSettle();
      expect(sent('PUT'), hasLength(1));
    });

    testWidgets("Google javob bermasa ham chiqish 3 soniyada tugaydi", (
      tester,
    ) async {
      await start(tester, signedIn: true, push: FakePush(stuck: true));
      await leave(tester);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(button('Kirish'), findsOneWidget);
      expect(backend.count('/auth/logout'), 1);
    });

    test("iPhone'da Firebase ishlatilmaydi", () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(pushProvider), isNull);
    });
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
    expect(find.text('Salom, Ali'), findsOneWidget);
    expect(
      backend.requests.map((r) => r.path),
      unorderedEquals([
        '/auth/refresh',
        '/me',
        '/me/profile',
        '/days/today',
        '/days/week',
        '/me/notifications/unread-count',
      ]),
    );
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
    await tester.fling(find.text('Salom, Ali'), const Offset(0, 400), 1000);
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
    expect(
      find.textContaining('Kunlik norma hali hisoblanmagan'),
      findsOneWidget,
    );
    expect(find.textContaining("Bugun hali ovqat yo'q"), findsOneWidget);
  });

  testWidgets('chiqish: token serverda ham bekor qilinadi', (tester) async {
    await start(tester, signedIn: true);
    await tap(tester, find.text('Profil').last);
    await tap(tester, find.text('Chiqish'));
    // Endi dialogdagi tugma
    await tap(tester, find.text('Chiqish').last);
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
    await tester.fling(find.text('Salom, Ali'), const Offset(0, 400), 1000);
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
    expect(find.text('Salom, Ali'), findsOneWidget);
    for (final tab in ['Tarix', 'Vazn', 'Profil']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(CustomScrollView).last,
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byType(GlassFanButton));
    await tester.pumpAndSettle();
    expect(find.text('Kamera'), findsOneWidget);
  });

  testWidgets("matn bilan ovqat qo'shish: savol, tekshirish, Yedim", (
    tester,
  ) async {
    await start(tester, signedIn: true);
    await tap(tester, find.byType(GlassFanButton));
    await tap(tester, find.text('Yozish'));
    await tester.enterText(field('Ovqat matni'), 'palov');
    await tester.pumpAndSettle();
    await tap(tester, button('Tahlil qilish'));
    expect(find.text('Qancha yedingiz?'), findsOneWidget);

    await tap(tester, find.text('Katta likop · 300 g'));
    final answer = backend.requests.firstWhere(
      (r) => r.path == '/meals/7/answers',
    );
    expect(answer.data, {'questionKey': 3, 'optionIndex': 1});
    expect(find.text('Tekshiring'), findsOneWidget);

    await tap(tester, button('Yedim'));
    expect(backend.count('/meals/7/confirm'), 1);
    expect(find.text('Saqlandi'), findsOneWidget);
    expect(find.text('Salom, Ali'), findsOneWidget);
    // Tasdiqlangach kun qayta yuklanadi
    expect(backend.count('/days/today'), 2);
  });

  testWidgets("saqlangan ovqatda grammni o'zgartirish", (tester) async {
    await start(tester, signedIn: true);
    await tap(tester, find.text('Osh'));
    await tap(tester, find.text('Palov'));
    await tester.enterText(field('Gramm'), '150');
    await tap(tester, button('Saqlash'));
    final patch = backend.requests.firstWhere((r) => r.method == 'PATCH');
    expect(patch.path, '/meals/1/items/0');
    expect(patch.data, {'grams': 150});
  });

  testWidgets("tarix: oldingi hafta so'raladi", (tester) async {
    await start(tester, signedIn: true);
    await tap(tester, find.text('Tarix').last);
    expect(find.text("Kunlik o'rtacha 1\u00A0400 kcal"), findsOneWidget);
    await tap(tester, find.byTooltip('Oldingi hafta'));
    expect(backend.count('/days/week?end=2026-12-10'), 1);
  });

  testWidgets("vazn: oxirgisi tayyor turadi, bir bosishda yoziladi", (
    tester,
  ) async {
    await start(tester, signedIn: true);
    await tap(tester, find.text('Vazn'));
    await tap(tester, find.byTooltip("Bugungi vazn (kg): ko'paytirish"));
    await tap(tester, button('Saqlash'));
    final post = backend.requests.firstWhere(
      (r) => r.path == '/weight' && r.method == 'POST',
    );
    expect(post.data, {'kg': 80.1});
    expect(find.text('Saqlandi. Yangi norma: 2\u00A0190 kcal'), findsOneWidget);
  });

  testWidgets("profil: bitta ko'rsatkich alohida o'zgaradi", (tester) async {
    await start(tester, signedIn: true);
    await tap(tester, find.text('Profil').last);
    await tap(tester, find.text('Maqsad'));
    await tap(tester, find.text('Saqlash'));
    final patch = backend.requests.firstWhere((r) => r.method == 'PATCH');
    expect(patch.data, {'goal': 'MAINTAIN'});
  });

  testWidgets("vazn profilda o'zgarsa: yangi o'lchovmi so'raladi", (
    tester,
  ) async {
    await start(tester, signedIn: true);
    await tap(tester, find.text('Profil').last);
    await tap(tester, find.text('80 kg'));
    await slide(tester, 79.5);
    expect(find.textContaining('79,5 kg'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    await tap(tester, find.text("Yangi o'lchov"));
    await tap(tester, find.text('Xato yozgan edim'));
    await tap(tester, button('Saqlash'));
    final patch = backend.requests.firstWhere((r) => r.method == 'PATCH');
    expect(patch.data, {'weightKg': 79.5, 'weightIsNew': false});
  });

  testWidgets("profil: sonlar barmoq bilan suriladi, klaviatura chiqmaydi", (
    tester,
  ) async {
    await start(tester, signedIn: true);
    await tap(tester, find.text('Profil').last);
    List<Object?> patches() => [
      for (final r in backend.requests)
        if (r.method == 'PATCH') r.data,
    ];
    num value() => tester.widget<NumberPicker>(find.byType(NumberPicker)).value;

    // Tez surilganda ham chiziq ustida to'xtaydi
    await tap(tester, find.text('80 kg'));
    await tester.fling(find.byType(NumberPicker), const Offset(-120, 0), 1500);
    await tester.pumpAndSettle();
    final kg = value();
    expect(kg, greaterThan(81));
    final position = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(NumberPicker),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    expect(position.pixels, moreOrLessEquals((kg - 25) * 120, epsilon: .5));
    // Oxiridan o'tib ketmaydi
    await slide(tester, 299.5);
    await tester.fling(find.byType(NumberPicker), const Offset(-200, 0), 4000);
    await tester.pumpAndSettle();
    expect(value(), 300);
    await tap(tester, button('Saqlash'));
    expect(patches().last, {'weightKg': 300, 'weightIsNew': true});

    await tap(tester, find.text("Bo'y"));
    await tester.drag(find.byType(NumberPicker), const Offset(0, 100));
    await tester.pumpAndSettle();
    final cm = value();
    expect(cm, inInclusiveRange(165, 170));
    await tap(tester, button('Saqlash'));
    expect(patches().last, {'heightCm': cm});

    await tap(tester, find.text('Yosh'));
    await tester.drag(find.byType(NumberPicker), const Offset(0, -150));
    await tester.pumpAndSettle();
    final age = value();
    expect(age, inInclusiveRange(26, 28));
    // Ekran o'qigich bilan bittalab
    final node = tester.getSemantics(find.bySemanticsLabel('Yosh').last);
    expect(node.value, '$age yosh');
    node.owner!.performAction(node.id, SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(value(), age + 1);
    await tap(tester, button('Saqlash'));
    expect(patches().last, {'age': age + 1});

    // Norma chiziqqa tushmasa ham surilmaguncha o'zgarmaydi
    await tap(tester, find.text("Normani o'zgartirish"));
    await tap(tester, find.text('Avtomatik'));
    await tap(tester, find.text("O'zim belgilayman"));
    expect(value(), 2200);
    await slide(tester, 1950);
    expect(find.byType(EditableText), findsNothing);
    await tap(tester, button('Saqlash'));
    expect(patches().last, {'manualTarget': 1950});
  });

  testWidgets("birinchi kirish: so'rovnoma norma bilan tugaydi", (
    tester,
  ) async {
    await start(
      tester,
      signedIn: true,
      handler: (r) async => r.path == '/me/profile' && r.method == 'GET'
          ? ok({'onboardingCompleted': false})
          : r.path == '/me/profile'
          ? ok(_profile)
          : await healthy(r),
    );
    expect(find.text('Jinsingiz?'), findsOneWidget);
    await tap(tester, find.text('Erkak'));
    // Yosh surilmaydi: ekranda turgan 25 olinadi
    for (final value in [null, 175, 80]) {
      if (value != null) await slide(tester, value);
      await tap(tester, button('Davom etish'));
    }
    await tap(tester, find.text("O'rtacha"));
    await tap(tester, find.text('Vazn tashlash'));
    final patch = backend.requests.firstWhere((r) => r.method == 'PATCH');
    expect(patch.data, {
      'sex': 'MALE',
      'age': 25,
      'heightCm': 175,
      'weightKg': 80,
      'activity': 'MODERATE',
      'goal': 'LOSE',
      'timezone': 'Asia/Tashkent',
    });
    expect(find.text('Kunlik normangiz: 2\u00A0200 kcal'), findsOneWidget);
  });

  testWidgets('"+" menyusi telefonning pastki tugmalari ostida qolmaydi', (
    tester,
  ) async {
    await start(tester, signedIn: true);
    // Uch tugmali navigatsiya paneli
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    await tester.pumpAndSettle();
    final plus = find.byType(GlassFanButton);
    expect(tester.getRect(plus).bottom, lessThanOrEqualTo(2400 - 48));

    await tap(tester, plus);
    for (final way in ['Galereya', 'Kamera', 'Yozish']) {
      expect(tester.getRect(find.text(way)).bottom, lessThan(2400 - 48));
    }
    await tap(tester, plus);

    // Pastdan chiqadigan varaq ham
    await tap(tester, find.text('Profil').last);
    await tap(tester, find.text('Vaqti'));
    expect(
      tester.getRect(button('Tanlash')).bottom,
      lessThanOrEqualTo(2400 - 48),
    );
  });

  Future<void> openCamera(WidgetTester tester, FakeCamera camera) async {
    CameraPlatform.instance = camera;
    await start(tester, signedIn: true);
    await tap(tester, find.byType(GlassFanButton));
    await tap(tester, find.text('Kamera'));
  }

  testWidgets('kamera ilova ichida ochiladi, rasm tahlilga tayyor turadi', (
    tester,
  ) async {
    final camera = FakeCamera();
    await openCamera(tester, camera);
    expect(camera.opened, 1);

    await tap(tester, find.byTooltip('Rasmga olish'));
    expect(find.byTooltip('Rasmni olib tashlash'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(button('Tahlil qilish')).enabled,
      isTrue,
    );
    expect(camera.closed, 1);
  });

  testWidgets('kamera: ilova yashirilsa bo\'shatiladi, qaytganda ochiladi', (
    tester,
  ) async {
    final camera = FakeCamera();
    await openCamera(tester, camera);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(camera.closed, 1);

    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(camera.opened, 2);
    expect(find.byTooltip('Rasmga olish'), findsOneWidget);
  });

  testWidgets('kameraga ruxsat berilmasa nima qilish aytiladi', (tester) async {
    await openCamera(tester, FakeCamera(denied: true));
    expect(find.textContaining('kamera ruxsatini yoqing'), findsOneWidget);
    expect(find.byTooltip('Rasmga olish'), findsNothing);

    await tap(tester, find.byIcon(CupertinoIcons.xmark));
    expect(find.text('Salom, Ali'), findsOneWidget);
  });

  Future<void> tapProfileTwice(WidgetTester tester, Duration gap) async {
    // Oxirgi "Profil" matni pastki paneldagisi
    await tester.tap(find.text('Profil').last);
    await tester.pump(gap);
    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
  }

  testWidgets('admin: Profil ikki marta bosilsa admin panel ochiladi', (
    tester,
  ) async {
    await start(
      tester,
      signedIn: true,
      handler: withOverrides({
        '/me': () => ok({..._me, 'role': 'ADMIN'}),
      }),
    );

    await tapProfileTwice(tester, const Duration(milliseconds: 600));
    expect(find.text('Foydalanuvchilar'), findsNothing);

    await tapProfileTwice(tester, const Duration(milliseconds: 100));
    expect(find.text('Foydalanuvchilar'), findsOneWidget);

    // Orqaga qaytgach bitta bosish panelni qayta ochmaydi
    await tap(tester, find.byIcon(CupertinoIcons.back));
    await tap(tester, find.text('Profil').last);
    expect(find.text('Foydalanuvchilar'), findsNothing);
  });

  testWidgets('oddiy foydalanuvchi: ikki marta bosish hech narsa ochmaydi', (
    tester,
  ) async {
    await start(tester, signedIn: true);
    await tapProfileTwice(tester, const Duration(milliseconds: 100));
    expect(find.text('Foydalanuvchilar'), findsNothing);
    expect(backend.requests.where((r) => r.path.startsWith('/admin')), isEmpty);
  });

  testWidgets('admin: foydalanuvchini bloklash va id bilan o\'chirish', (
    tester,
  ) async {
    await start(
      tester,
      signedIn: true,
      handler: withOverrides({
        '/me': () => ok({..._me, 'role': 'ADMIN'}),
      }),
    );
    await tap(tester, find.text('Profil').last);
    await tap(tester, find.text('Admin panel'));
    await tap(tester, find.text('Vali'));
    await tap(tester, find.widgetWithText(OutlinedButton, 'Bloklash'));
    await tester.enterText(field('Sababi'), 'spam');
    await tap(tester, find.widgetWithText(OutlinedButton, 'Bloklash').last);
    final block = backend.requests.firstWhere((r) => r.method == 'PUT');
    expect(block.path, '/admin/users/2/block');
    expect(block.data, {'blocked': true, 'reason': 'spam'});

    await tap(tester, find.text("Foydalanuvchini o'chirish"));
    final confirm = find.widgetWithText(OutlinedButton, "Butunlay o'chirish");
    expect(tester.widget<OutlinedButton>(confirm).enabled, isFalse);
    await tester.enterText(field('Id'), '2');
    await tester.pumpAndSettle();
    await tap(tester, confirm);
    final delete = backend.requests.firstWhere((r) => r.method == 'DELETE');
    expect(delete.path, '/admin/users/2?confirm=2');
    expect(find.text('Foydalanuvchilar'), findsOneWidget);
  });

  testWidgets("admin: rol va saralash select'dan tanlanadi", (tester) async {
    await start(
      tester,
      signedIn: true,
      handler: (r) async => r.path.startsWith('/admin/users?')
          ? ok({
              'content': [_user],
              'page': 0,
              'totalPages': 1,
              'totalElements': 1,
            })
          : r.path == '/me'
          ? ok({..._me, 'role': 'ADMIN'})
          : await healthy(r),
    );
    await tap(tester, find.text('Profil').last);
    await tap(tester, find.text('Admin panel'));
    Map<String, String> query() => Uri.parse(
      backend.requests
          .lastWhere((r) => r.path.startsWith('/admin/users?'))
          .path,
    ).queryParameters;
    // Ro'yxat bosilmaguncha yopiq
    expect(find.text('Bloklangan'), findsNothing);

    await tap(tester, find.text('Hammasi'));
    await tap(tester, find.text('Bloklangan'));
    expect(query()['role'], 'BLOCKED');
    expect(find.text('Hammasi'), findsNothing);

    await tap(tester, find.text('Yangilar'));
    await tap(tester, find.text('Ism').last);
    expect(query(), containsPair('sort', 'name,asc'));
    expect(query(), containsPair('role', 'BLOCKED'));
  });

  group('xabarlar', () {
    const list = '/me/notifications?page=0&size=20';
    late int unread;
    Map<String, Object?> notice(int id, {bool read = true, String? link}) => {
      'id': id,
      'type': id.isEven ? 'ANNOUNCEMENT' : 'DAILY_REMINDER',
      'title': 'Xabar $id',
      'body': 'Matn $id',
      'link': link,
      'read': read,
      'createdAt': '2026-12-17T10:00:00Z',
    };
    ResponseBody page(List<Object> content, {int page = 0, int pages = 1}) =>
        ok({'content': content, 'page': page, 'totalPages': pages});

    setUp(() => unread = 0);
    Future<void> open(
      WidgetTester tester,
      Map<String, ResponseBody Function()> overrides, {
      Push? push,
    }) => start(
      tester,
      signedIn: true,
      push: push,
      handler: withOverrides({
        '/me/notifications/unread-count': () => ok({'count': unread}),
        '/me/notifications/read': () {
          unread = 0;
          return ok(null);
        },
        ...overrides,
      }),
    );
    final bell = find.byTooltip(RegExp('^Bildirishnomalar')).hitTestable();

    testWidgets("soni ko'rinadi, ochilganda hammasi o'qilgan bo'ladi", (
      tester,
    ) async {
      unread = 2;
      await open(tester, {
        list: () => page([
          notice(3, read: false, link: '/history'),
          notice(2, read: false),
          notice(1, link: '/admin/users'),
        ]),
      });
      expect(find.text('2').hitTestable(), findsOneWidget);
      await tap(tester, bell);
      expect(find.textContaining('Xabar 3'), findsOneWidget);
      expect(backend.count('/me/notifications/read'), 1);
      // Ro'yxat qayta yuklanmaydi: yangilari ajralib turadi
      expect(backend.count(list), 1);
      expect(find.bySemanticsLabel(RegExp('yangi')), findsWidgets);
      // Faqat ilovada bor sahifaga havola bosiladi
      expect(find.byIcon(CupertinoIcons.chevron_forward), findsOneWidget);

      await tap(tester, find.textContaining('Xabar 3'));
      expect(find.byType(HistoryScreen).hitTestable(), findsOneWidget);
      expect(find.byType(NotificationsScreen), findsNothing);
      expect(find.byTooltip('Bildirishnomalar').hitTestable(), findsOneWidget);
    });

    testWidgets("pastga tushganda eskilari yuklanadi, takrori ko'rinmaydi", (
      tester,
    ) async {
      await open(tester, {
        list: () => page([for (var i = 40; i > 20; i--) notice(i)], pages: 2),
        '/me/notifications?page=1&size=20': () =>
            page([for (var i = 21; i > 10; i--) notice(i)], page: 1, pages: 2),
      });
      tester.view.physicalSize = const Size(500, 900);
      await tester.pumpAndSettle();
      await tap(tester, bell);
      expect(backend.count('/me/notifications/read'), 0);
      for (var i = 0; i < 4; i++) {
        await tester.drag(
          find.byType(Scrollable).hitTestable().first,
          const Offset(0, -2000),
        );
        await tester.pumpAndSettle();
      }
      expect(find.text('Xabar 11'), findsOneWidget);
      expect(find.text('Xabar 21').evaluate().length, lessThan(2));
      expect(backend.count('/me/notifications?page=1&size=20'), 1);
    });

    testWidgets("xatodan keyin qayta urinish, bo'sh ro'yxat", (tester) async {
      var broken = true;
      await open(tester, {
        list: () => broken ? failure(500, 'INTERNAL_ERROR') : page([]),
      });
      await tap(tester, bell);
      expect(find.text("Hozircha xabar yo'q"), findsNothing);
      broken = false;
      await tap(tester, find.text('Qayta urinish'));
      expect(find.text("Hozircha xabar yo'q"), findsOneWidget);
    });

    testWidgets("ilova ochiq turganda kelgan push ko'rinadi va ochiladi", (
      tester,
    ) async {
      final push = FakePush();
      await open(tester, push: push, {
        list: () => page([notice(9, read: unread == 0)]),
      });
      unread = 1;
      push.received.add((title: 'Yangilik', body: 'Batafsil', link: null));
      await tester.pumpAndSettle();
      expect(find.text('Yangilik\nBatafsil'), findsOneWidget);
      expect(
        find.byTooltip('Bildirishnomalar, 1 ta yangi').hitTestable(),
        findsOneWidget,
      );
      await tap(tester, find.text('Ochish'));
      expect(find.byType(NotificationsScreen), findsOneWidget);
      expect(backend.count('/me/notifications/read'), 1);

      // Sahifa ochiq turganda kelsa, ro'yxat o'zi yangilanadi
      unread = 1;
      push.received.add((title: 'Yana', body: '', link: '/weight'));
      await tester.pumpAndSettle();
      expect(backend.count(list), 2);
      expect(backend.count('/me/notifications/read'), 2);
      // 6 soniyadan keyin o'zi yopiladi
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.text('Yana'), findsNothing);
    });
  });

  group("admin: e'lon", () {
    const path = '/admin/notifications';
    List<RequestOptions> posts() => backend.requests
        .where((r) => r.path == path && r.method == 'POST')
        .toList();
    final toMe = find.widgetWithText(OutlinedButton, "O'zimga yuborish");

    Future<void> open(
      WidgetTester tester, [
      Map<String, ResponseBody Function()> overrides = const {},
    ]) async {
      await start(
        tester,
        signedIn: true,
        handler: withOverrides({
          '/me': () => ok({..._me, 'role': 'ADMIN'}),
          path: () => ok({'users': 12, 'devices': 15}),
          '$path/reach?audience=ALL': () => ok({'users': 12, 'devices': 15}),
          ...overrides,
        }),
      );
      await tap(tester, find.text('Profil').last);
      await tap(tester, find.text('Admin panel'));
      await tap(tester, find.text("E'lon").last);
    }

    Future<void> write(WidgetTester tester) async {
      await tester.enterText(field('Sarlavha'), ' Yangilik ');
      await tester.enterText(field('Matn'), 'Ilova yangilandi');
      await tester.pumpAndSettle();
    }

    testWidgets("o'zimga: tanlangan sahifa bilan ketadi", (tester) async {
      await open(tester);
      expect(tester.widget<OutlinedButton>(toMe).enabled, isFalse);
      await write(tester);
      await tap(tester, find.text('Bosh sahifa'));
      await tap(tester, find.text('Tarix').last);
      await tap(tester, toMe);
      expect(posts().single.data, {
        'title': 'Yangilik',
        'body': 'Ilova yangilandi',
        'link': '/history',
        'audience': 'ME',
      });
      expect(find.textContaining('15 ta qurilma'), findsOneWidget);

      // Uzun sarlavha yuborilmaydi
      await tester.enterText(field('Sarlavha'), 'a' * 101);
      await tester.pumpAndSettle();
      expect(find.text('101/100'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(toMe).enabled, isFalse);
    });

    testWidgets('hammaga: faqat tasdiqdan keyin ketadi, forma tozalanadi', (
      tester,
    ) async {
      await open(tester);
      await write(tester);
      await tap(tester, button('Hammaga yuborish'));
      expect(find.textContaining('12 kishi, 15 qurilma'), findsOneWidget);
      await tap(tester, find.text('Bekor qilish'));
      expect(posts(), isEmpty);

      await tap(tester, button('Hammaga yuborish'));
      await tap(tester, find.text('Ha, hammaga yuborish'));
      expect(posts().single.data['audience'], 'ALL');
      expect(posts().single.data['link'], '/');
      expect(find.textContaining('Hammaga yuborildi: 12'), findsOneWidget);
      expect(tester.widget<TextField>(field('Matn')).controller!.text, '');
    });

    testWidgets("javob yo'qolsa: ko'r-ko'rona qayta yubormaslik aytiladi", (
      tester,
    ) async {
      await open(tester, {path: () => failure(502, 'INTERNAL_ERROR')});
      await write(tester);
      await tap(tester, toMe);
      expect(find.textContaining("ketgan bo'lishi mumkin"), findsOneWidget);
      expect(
        tester.widget<TextField>(field('Matn')).controller!.text,
        'Ilova yangilandi',
      );
    });

    testWidgets("AI: matn qo'llanadi va ortga qaytariladi", (tester) async {
      await open(tester, {
        '$path/draft': () =>
            ok({'title': 'AI sarlavha', 'body': 'AI matn', 'aiUsed': true}),
      });
      await write(tester);
      await tap(tester, find.text('AI orqali tahrirlash'));
      await tap(tester, button('Tayyorlash'));
      final draft = backend.requests.firstWhere((r) => r.path == '$path/draft');
      expect(draft.data['prompt'], 'Yangilik\n\nIlova yangilandi');
      await tap(tester, button("Qo'llash"));
      String body() => tester.widget<TextField>(field('Matn')).controller!.text;
      expect(body(), 'AI matn');
      expect(posts(), isEmpty);

      await tap(tester, find.text('Ortga'));
      expect(body(), 'Ilova yangilandi');
      expect(find.text('Ortga'), findsNothing);
    });
  });

  testWidgets('parol almashgach kirish ekrani ochiladi', (tester) async {
    await start(tester, signedIn: true);
    await tap(tester, find.text('Profil').last);
    await tap(tester, find.text('Xavfsizlik'));
    await tester.enterText(field('Joriy parol'), 'password123');
    await tester.enterText(field('Yangi parol'), 'password456');
    await tap(tester, button('Parolni almashtirish'));
    final post = backend.requests.firstWhere((r) => r.path == '/me/password');
    expect(post.data, {
      'currentPassword': 'password123',
      'newPassword': 'password456',
    });
    expect(button('Kirish'), findsOneWidget);
    expect(await TokenStore().readRefresh(), isNull);
  });

  testWidgets('Telegram bilan kirish: bot ochiladi, kod bilan kiriladi', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, find.text('Telegram bilan kirish'));
    expect(opened, ['https://t.me/MyCalorieAIBot?start=login_req1']);
    expect(find.text('Telegram kodi'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    final verify = backend.requests.firstWhere(
      (r) => r.path == '/auth/telegram-code/verify',
    );
    expect(verify.data, {'requestId': 'req1', 'code': '123456'});
    expect(find.text('Salom, Ali'), findsOneWidget);
  });

  testWidgets("Telegram kodi 5 marta xato: yangi so'rov ochiladi", (
    tester,
  ) async {
    await start(
      tester,
      handler: withOverrides({
        '/auth/telegram-code/verify': () => failure(
          400,
          'VERIFICATION_CODE_INVALID',
          message: "Kod noto'g'ri.",
        ),
      }),
    );
    await tap(tester, find.text('Telegram bilan kirish'));
    await tester.enterText(find.byType(TextField), '000000');
    await tester.pumpAndSettle();
    expect(find.text("Kod noto'g'ri."), findsOneWidget);
    for (var i = 1; i < 5; i++) {
      await tester.enterText(find.byType(TextField), '00000$i');
      await tester.pumpAndSettle();
    }
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);

    await tap(tester, button('Yangi kod olish'));
    expect(backend.count('/auth/telegram-code'), 2);
    expect(opened, hasLength(2));
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
  });

  testWidgets('Telegram kodi eskirsa: yangisini olish taklif qilinadi', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, find.text('Telegram bilan kirish'));
    await tap(tester, find.text("Telegram'ni ochish"));
    expect(opened, hasLength(2));
    expect(backend.count('/auth/telegram-code'), 1);

    await tester.pump(const Duration(seconds: 301));
    expect(find.text('Kod eskirdi, yangisini oling'), findsOneWidget);
    expect(button('Yangi kod olish'), findsOneWidget);
  });

  testWidgets("Telegram ochilmasa: xabar chiqadi, orqaga qaytsa bo'ladi", (
    tester,
  ) async {
    canOpen = false;
    await start(tester);
    await tap(tester, find.text('Telegram bilan kirish'));
    expect(find.textContaining("Telegram'ni ochib bo'lmadi"), findsOneWidget);
    await tap(tester, find.text('Orqaga'));
    expect(button('Kirish'), findsOneWidget);
  });

  testWidgets('Google bilan kirish: ID token serverga yuboriladi', (
    tester,
  ) async {
    await start(tester, google: () async => 'g-token');
    await tap(tester, find.text('Google bilan kirish'));

    final login = backend.requests.firstWhere((r) => r.path == '/auth/google');
    expect(login.data, {'idToken': 'g-token'});
    expect(find.text('Salom, Ali'), findsOneWidget);
  });

  testWidgets('Google oynasi yopilsa: xabar chiqadi, serverga hech narsa', (
    tester,
  ) async {
    await start(
      tester,
      google: () async => throw const ApiError(0, 'GOOGLE_FAILED'),
    );
    await tap(tester, find.text('Google bilan kirish'));

    expect(find.textContaining('yakunlanmadi'), findsOneWidget);
    expect(backend.requests.where((r) => r.path == '/auth/google'), isEmpty);
    expect(button('Kirish'), findsOneWidget);
  });

  testWidgets('xavfsizlik: Google akkaunt ulanadi', (tester) async {
    await start(tester, signedIn: true, google: () async => 'g-token');
    await tap(tester, find.text('Profil').last);
    await tap(tester, find.text('Xavfsizlik'));
    await tap(tester, find.text("Google'ni ulash"));

    final link = backend.requests.firstWhere(
      (r) => r.path == '/auth/link-google',
    );
    expect(link.data, {'idToken': 'g-token'});
  });

  // Liquid Glass ko'rinishi iPhone va Android'da bir xil ishlaydi
  const phones = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.android,
  });

  /// iPhone 14 Pro Max: kamera o'yig'i va pastki chiziq bilan.
  void phone(WidgetTester tester, {Size size = const Size(430, 932)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);
  }

  /// Paneldagi [index]-bo'limni bosadi: yozuvlari linza uchun ikki nusxada.
  Future<void> tapTab(
    WidgetTester tester,
    int index, {
    bool settle = true,
  }) async {
    final bar = tester.getRect(find.byType(GlassTabs));
    final action = find.descendant(
      of: find.byType(GlassTabs),
      matching: find.byType(GlassCircleButton),
    );
    final right = action.evaluate().isEmpty
        ? bar.right - 16
        : tester.getRect(action).left - 8;
    final left = bar.left + 16;
    await tester.tapAt(
      Offset(left + (right - left) * (index + .5) / 4, bar.top + 45),
    );
    settle ? await tester.pumpAndSettle() : await tester.pump();
  }

  testWidgets("shisha: bo'limlar shisha panel bilan almashadi", (tester) async {
    phone(tester);
    await start(tester, signedIn: true);
    expect(find.text('Salom, Ali'), findsOneWidget);
    await tapTab(tester, 1);
    expect(find.text("Kunlik o'rtacha 1\u00A0400 kcal"), findsOneWidget);
    await tapTab(tester, 2);
    expect(find.text('Oxirgi yozuvlar'), findsOneWidget);

    // Eng oxirgi qator suzuvchi panel ostida qolib ketmaydi
    await tapTab(tester, 3);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Chiqish')).bottom,
      lessThan(tester.getRect(find.byType(GlassTabs)).top + 12),
    );
  }, variant: phones);

  const ways = ['Galereya', 'Kamera', 'Yozish'];

  Future<void> openFan(WidgetTester tester) async {
    await tester.tap(find.byType(GlassFanButton));
    await tester.pumpAndSettle();
  }

  /// Yozuv kengligi haqiqiy shriftda o'lchansin.
  Future<void> loadInter() => (FontLoader(
    'Inter',
  )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();

  /// Uchala tugma to'liq ekranda, bir-birini va yozuvlarni to'smaydi.
  void expectFanFits(WidgetTester tester, Size screen) {
    final circles = [
      tester.getRect(find.byType(GlassFanButton)),
      for (final icon in [
        CupertinoIcons.photo_on_rectangle,
        CupertinoIcons.camera,
        CupertinoIcons.pencil,
      ])
        tester.getRect(
          find
              .ancestor(
                of: find.byIcon(icon),
                matching: find.byType(GlassCircleButton),
              )
              .first,
        ),
    ];
    final labels = [
      for (final way in ways)
        // Yozuv atrofidagi oq fon bilan birga
        const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 4,
        ).inflateRect(tester.getRect(find.text(way))),
    ];
    for (final rect in [...circles, ...labels]) {
      expect((Offset.zero & screen).expandToInclude(rect).size, screen);
    }
    for (final (i, a) in circles.indexed) {
      for (final b in circles.skip(i + 1)) {
        final gap = (a.center - b.center).distance - (a.width + b.width) / 2;
        expect(gap, greaterThan(4));
      }
      for (final label in labels) {
        final nearest = Offset(
          a.center.dx.clamp(label.left, label.right),
          a.center.dy.clamp(label.top, label.bottom),
        );
        final gap = (a.center - nearest).distance - a.width / 2;
        expect(gap, greaterThan(2), reason: '$a va $label');
      }
    }
  }

  testWidgets('shisha: "+" dan uchta tugma chiqadi, matn bilan qo\'shiladi', (
    tester,
  ) async {
    await tester.runAsync(loadInter);
    phone(tester);
    await start(tester, signedIn: true);
    await openFan(tester);
    expectFanFits(tester, const Size(430, 932));

    await tester.tap(find.text('Yozish'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Ovqat matni'), 'palov');
    await tester.pumpAndSettle();
    await tester.tap(button('Tahlil qilish'));
    await tester.pumpAndSettle();
    expect(find.text('Qancha yedingiz?'), findsOneWidget);
  }, variant: phones);

  // Fonni har kadrda qayta xiralashtirish Android'da ilovani qotiradi
  testWidgets("shisha: tanlov varaqda ochiladi, varaq ichida ham", (
    tester,
  ) async {
    phone(tester);
    String? page = '/';
    Widget select() => StatefulBuilder(
      builder: (context, setState) => Select<String>(
        label: 'Sahifa',
        options: appPages,
        value: page,
        onChanged: (v) => setState(() => page = v),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        builder: glassBridge,
        home: Builder(
          builder: (context) => AppPage(
            title: 'Sinov',
            children: [
              select(),
              TextButton(
                onPressed: () =>
                    showSheet<void>(context, title: 'Forma', child: select()),
                child: const Text('Forma ochish'),
              ),
            ],
          ),
        ),
      ),
    );
    final sheet = defaultTargetPlatform == TargetPlatform.iOS
        ? find.byType(GlassModalSheet)
        : find.byType(BottomSheet);

    await tap(tester, find.text('Bosh sahifa'));
    expect(sheet, findsOneWidget);
    // Hammasi ekranda, iPhone'ning pastki chizig'iga (919 dan) tegmaydi
    for (final name in appPages.values) {
      final tile = tester.getRect(find.widgetWithText(RowTile, name));
      expect(tile.bottom, lessThan(915), reason: name);
    }
    await tap(tester, find.widgetWithText(RowTile, 'Vazn'));
    expect(sheet, findsNothing);
    expect(page, '/weight');

    // Tashqarisi bosilsa hech narsa o'zgarmaydi
    await tap(tester, find.text('Vazn'));
    await tester.tapAt(const Offset(200, 70));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(page, '/weight');

    // Forma varag'i ustida: tanlangach forma ochiq qoladi
    await tap(tester, find.text('Forma ochish'));
    await tap(tester, find.text('Vazn').last);
    await tap(tester, find.widgetWithText(RowTile, 'Tarix'));
    expect(page, '/history');
    expect(find.text('Forma'), findsOneWidget);
    expect(sheet, findsOneWidget);
  }, variant: phones);

  testWidgets("shisha: Android'da xiralashtirish qatlami yo'q", (tester) async {
    phone(tester, size: const Size(430, 800));
    await start(tester, signedIn: true);
    void expectNoBlur() => expect(find.byType(BackdropFilter), findsNothing);
    for (final tab in [1, 2, 3]) {
      await tapTab(tester, tab);
      expectNoBlur();
    }
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    expectNoBlur();
    await tester.tap(find.byType(GlassFanButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expectNoBlur();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yozish'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expectNoBlur();
    await tester.pumpAndSettle();
    expectNoBlur();
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('shisha: "+" menyusi × va tashqariga bosib yopiladi', (
    tester,
  ) async {
    phone(tester);
    await start(tester, signedIn: true);
    final plus = tester.getCenter(find.byType(GlassFanButton));
    for (final outside in [
      plus,
      const Offset(60, 880),
      const Offset(60, 300),
    ]) {
      await openFan(tester);
      expect(find.text('Kamera'), findsOneWidget);
      await tester.tapAt(outside);
      // Yopilayotganda yana bosilsa ham ostidagi sahifa yopilmaydi
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(plus);
      await tester.pumpAndSettle();
      if (find.text('Kamera').evaluate().isNotEmpty) {
        await tester.tapAt(plus);
        await tester.pumpAndSettle();
      }
      expect(find.text('Kamera'), findsNothing);
      expect(find.text('Salom, Ali'), findsOneWidget);
    }
  }, variant: phones);

  testWidgets('shisha: ikki marta tez bosilsa ham bitta sahifa ochiladi', (
    tester,
  ) async {
    phone(tester);
    await start(tester, signedIn: true);
    await openFan(tester);
    final write = tester.getCenter(find.text('Yozish'));
    await tester.tapAt(write);
    await tester.tapAt(write);
    await tester.pumpAndSettle();
    expect(field('Ovqat matni'), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.back));
    await tester.pumpAndSettle();
    expect(find.text('Salom, Ali'), findsOneWidget);
    expect(find.byType(GlassFanButton).hitTestable(), findsOneWidget);
  }, variant: phones);

  testWidgets("shisha: avval yegan ovqati menyudan bir bosishda", (
    tester,
  ) async {
    phone(tester);
    // Harakatni kamaytirish yoqilgan: menyu aylanmasdan ochiladi
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await start(tester, signedIn: true);
    await openFan(tester);
    await tester.tap(find.widgetWithText(ActionChip, 'Osh'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'Osh',
    );
  }, variant: phones);

  testWidgets('shisha: shisha tugma sahifadan orqaga qaytaradi', (
    tester,
  ) async {
    phone(tester);
    await start(tester, signedIn: true);
    await tester.tap(find.text('Osh'));
    await tester.pumpAndSettle();
    expect(find.text('Ovqatni bekor qilish'), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.back));
    await tester.pumpAndSettle();
    expect(find.text('Salom, Ali'), findsOneWidget);
  }, variant: phones);

  testWidgets("shisha: tortilganda ma'lumot yangilanadi", (tester) async {
    phone(tester);
    await start(tester, signedIn: true);
    final before = backend.count('/days/today');
    await tester.fling(find.text('Bugun').first, const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(backend.count('/days/today'), greaterThan(before));
  }, variant: phones);

  testWidgets('shisha: eslatma kaliti va vaqti', (tester) async {
    phone(tester, size: const Size(430, 2400));
    await start(tester, signedIn: true);
    await tapTab(tester, 3);
    await tester.tap(find.text('Vaqti'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    await tester.tap(button('Tanlash'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(GlassToggleSwitch));
    await tester.pumpAndSettle();
    final sent = [
      for (final r in backend.requests)
        if (r.method == 'PATCH') r.data,
    ];
    expect(sent, [
      {'reminderTime': '20:30'},
      {'reminderEnabled': false},
    ]);
  }, variant: phones);

  testWidgets("shisha: klaviatura varaqdagi maydonni to'smaydi", (
    tester,
  ) async {
    phone(tester);
    await start(tester, signedIn: true);
    await tapTab(tester, 3);
    await tester.tap(find.text("Bo'y"));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(button('Saqlash').last).bottom,
      lessThanOrEqualTo(932 - 336),
    );
  }, variant: phones);

  testWidgets('shisha: chiqish shisha dialogda tasdiqlanadi', (tester) async {
    phone(tester, size: const Size(430, 2400));
    await start(tester, signedIn: true);
    await tapTab(tester, 3);
    await tester.tap(find.text('Chiqish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bekor qilish'));
    await tester.pumpAndSettle();
    expect(find.text('Profil'), findsWidgets);
    await tester.tap(find.text('Chiqish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chiqish').last);
    await tester.pumpAndSettle();
    expect(button('Kirish'), findsOneWidget);
  }, variant: phones);

  testWidgets('shisha: admin panel Profil ikki marta bosilganda ochiladi', (
    tester,
  ) async {
    phone(tester);
    await start(
      tester,
      signedIn: true,
      handler: withOverrides({
        '/me': () => ok({..._me, 'role': 'ADMIN'}),
      }),
    );
    await tapTab(tester, 3, settle: false);
    await tester.pump(const Duration(milliseconds: 100));
    await tapTab(tester, 3);
    expect(find.text('Odamlar'), findsWidgets);
    await tapTab(tester, 3);
    expect(find.text('Jurnal'), findsWidgets);
  }, variant: phones);

  testWidgets("shisha: e'lon kichik ekran va katta shriftda sig'adi", (
    tester,
  ) async {
    await tester.runAsync(loadInter);
    phone(tester, size: const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await start(
      tester,
      signedIn: true,
      handler: withOverrides({
        '/me': () => ok({..._me, 'role': 'ADMIN'}),
      }),
    );
    await tapTab(tester, 3, settle: false);
    await tester.pump(const Duration(milliseconds: 100));
    await tapTab(tester, 3);
    await tester.tapAt(
      Offset(
        16 + (320 - 32) * 3.5 / 5,
        tester.getCenter(find.byType(GlassTabs)).dy,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("E'lon yuborish"), findsWidgets);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(button('Hammaga yuborish').hitTestable(), findsOneWidget);
  }, variant: phones);

  testWidgets('shisha: kichik ekran va katta shrift', (tester) async {
    await tester.runAsync(loadInter);
    phone(tester, size: const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await start(tester, signedIn: true);
    for (final i in [1, 2, 3]) {
      await tapTab(tester, i);
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -3000));
      await tester.pumpAndSettle();
    }
    await openFan(tester);
    expectFanFits(tester, const Size(320, 568));
  }, variant: phones);

  testWidgets('shisha: kamera shisha tugmalar bilan ochiladi va yopiladi', (
    tester,
  ) async {
    CameraPlatform.instance = FakeCamera();
    phone(tester);
    await start(tester, signedIn: true);
    await tester.tap(find.byType(GlassCircleButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kamera'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Rasmga olish'), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.bolt_fill));
    await tester.pumpAndSettle();
    expect(find.byIcon(CupertinoIcons.bolt_slash_fill), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Rasmga olish'), findsNothing);
  }, variant: phones);
}
