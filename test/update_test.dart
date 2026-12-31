import 'dart:convert';
import 'dart:io';

import 'package:calorie/core/api_client.dart';
import 'package:calorie/core/open_url.dart';
import 'package:calorie/features/update/update.dart';
import 'package:calorie/main.dart';
import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_backend.dart';

const _channel = MethodChannel('uz.abdulbosit.calorie/update');

void main() {
  late Directory dir;
  late FakeBackend github;
  late String manifest;
  late ResponseBody Function() notes;
  final installed = <String>[];
  final opened = <String>[];

  setUp(() {
    dir = Directory.systemTemp.createTempSync('update_test');
    installed.clear();
    opened.clear();
    manifest = '';
    notes = () => ResponseBody.fromString(
      jsonEncode({
        'body':
            'Android uchun (arm64 telefonlar).\r\n\r\n'
            '**Yangi:**\n- `Profil` da belgi\n\n'
            "**O'rnatish:** `KaloriyaAI-0.5.0.apk` ni yuklab, telefonda oching.\n",
        'assets': [
          {'name': 'KaloriyaAI-0.5.0.apk', 'size': 20815646},
          {'name': 'version.json', 'size': 47},
        ],
      }),
      200,
    );
    github = FakeBackend(
      (r) async => r.uri.path.contains('/tags/')
          ? notes()
          : ResponseBody.fromString(manifest, 200),
    );
    FlutterSecureStorage.setMockInitialValues({});
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          if (call.method == 'info') {
            return {'version': '0.4.0', 'dir': '${dir.path}/updates'};
          }
          installed.add(call.arguments as String);
          return null;
        });
  });

  tearDown(() {
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
    dir.deleteSync(recursive: true);
  });

  void release(String latest, String minSupported) =>
      manifest = jsonEncode({'latest': latest, 'minSupported': minSupported});

  Future<void> start(
    WidgetTester tester, {
    ApkDownload? download,
    bool signedIn = false,
  }) async {
    if (signedIn) {
      await const FlutterSecureStorage().write(
        key: 'refreshToken',
        value: 'refresh0',
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        // Har ishga tushirish: ilova qaytadan ochilgandek
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides: [
          apiClientProvider.overrideWith(
            (ref) => ApiClient(
              ref.watch(tokenStoreProvider),
              dio: FakeBackend(
                (r) async => switch (r.path) {
                  '/auth/refresh' => ok(tokens(1)),
                  '/me' => ok({'id': 1, 'role': 'USER', 'firstName': 'Ali'}),
                  _ => failure(500, 'INTERNAL_ERROR'),
                },
              ).dio,
            ),
          ),
          updateDioProvider.overrideWithValue(github.dio),
          if (download != null) apkDownloadProvider.overrideWithValue(download),
          openUrlProvider.overrideWithValue((url) async {
            opened.add('$url');
            return true;
          }),
        ],
        child: const CalorieApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> resume(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  final update = find.widgetWithText(FilledButton, 'Yangilash');
  final later = find.text('Keyinroq');
  final login = find.widgetWithText(FilledButton, 'Kirish');

  test('versiyalar son sifatida solishtiriladi', () {
    expect(isOlder('0.9.0', '0.10.0'), isTrue);
    expect(isOlder('0.4.0', '0.4.1'), isTrue);
    expect(isOlder('0.4.0', '0.4.0'), isFalse);
    expect(isOlder('1.0.0', '0.9.9'), isFalse);
    expect(() => isOlder('0.4.0', '../0.5'), throwsFormatException);
  });

  test('version.json reliz versiyasiga mos', () {
    final json = jsonDecode(
      File('version.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final app = RegExp(
      r'^version: (.+)\+',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())![1]!;
    expect(json['latest'], app);
    expect(isOlder(app, json['minSupported'] as String), isFalse);
  });

  testWidgets('majburiy: yopilmaydi, ilova ochilmaydi', (tester) async {
    release('0.6.0', '0.5.0');
    await start(tester);
    expect(github.requests.single.uri.toString(), endsWith('/version.json'));
    expect(find.text('0.4.0 → 0.6.0'), findsOneWidget);
    expect(update, findsOneWidget);
    expect(later, findsNothing);
    expect(login, findsNothing);
  });

  testWidgets('tavsiya: "Keyinroq" bosilsa ertasigacha chiqmaydi', (
    tester,
  ) async {
    release('0.5.0', '0.4.0');
    var now = DateTime(2026, 12, 30, 12);
    await withClock(Clock(() => now), () async {
      await start(tester);
      expect(update, findsOneWidget);
      await tester.tap(later);
      await tester.pumpAndSettle();
      expect(login, findsOneWidget);

      await start(tester);
      expect(update, findsNothing);

      now = DateTime(2026, 12, 31, 8);
      await start(tester);
      expect(update, findsOneWidget);
    });
  });

  testWidgets("\"Keyinroq\" dan keyin o'sha kuni chiqqan yangi versiya ko'rinadi", (
    tester,
  ) async {
    release('0.5.0', '0.4.0');
    await start(tester);
    await tester.tap(later);
    await tester.pumpAndSettle();
    await start(tester);
    expect(update, findsNothing);

    release('0.6.0', '0.4.0');
    await start(tester);
    expect(find.text('0.4.0 → 0.6.0'), findsOneWidget);
    expect(update, findsOneWidget);
  });

  testWidgets('"Keyinroq" majburiy yangilashni yashirmaydi', (tester) async {
    release('0.5.0', '0.4.0');
    await start(tester);
    await tester.tap(later);
    await tester.pumpAndSettle();
    release('0.6.0', '0.6.0');
    await resume(tester);
    expect(update, findsOneWidget);
    expect(later, findsNothing);
  });

  testWidgets("eng yangi versiyada va xato faylda ekran chiqmaydi", (
    tester,
  ) async {
    release('0.4.0', '0.4.0');
    await start(tester);
    expect(login, findsOneWidget);
    // Chegara xato yozilsa ham eng yangi ilova qulflanmaydi
    release('0.4.0', '0.9.0');
    await start(tester);
    expect(login, findsOneWidget);
    manifest = '<html>';
    await start(tester);
    expect(login, findsOneWidget);
  });

  testWidgets("internet yo'q: ilova odatdagidek ochiladi", (tester) async {
    github.handler = (_) async => throw const SocketException('yoq');
    await start(tester);
    expect(login, findsOneWidget);
  });

  testWidgets("qaytilganda tekshiriladi, yozilgan matn yo'qolmaydi", (
    tester,
  ) async {
    release('0.4.0', '0.4.0');
    await start(tester);
    await tester.enterText(
      find.byKey(const ValueKey('Email')),
      'ali@example.com',
    );
    release('0.5.0', '0.4.0');
    await resume(tester);
    expect(login, findsNothing);
    await tester.tap(later);
    await tester.pumpAndSettle();
    expect(find.text('ali@example.com'), findsOneWidget);
  });

  testWidgets("ochiq sahifa ustidan chiqmaydi, yopilgach ko'rinadi", (
    tester,
  ) async {
    release('0.4.0', '0.4.0');
    await start(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Ovqat')),
      ),
    );
    await tester.pumpAndSettle();
    release('0.6.0', '0.6.0');
    await resume(tester);
    expect(find.text('Ovqat'), findsOneWidget);
    expect(update, findsNothing);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(update, findsOneWidget);
  });

  testWidgets("uzilsa qayta uriniladi, keyin o'rnatish oynasi ochiladi", (
    tester,
  ) async {
    release('0.6.0', '0.6.0');
    var fail = true;
    await start(
      tester,
      download: (version, {onProgress, cancel}) async {
        if (fail) throw const SocketException('uzildi');
        return '/apk/$version.apk';
      },
    );
    await tester.tap(update);
    await tester.pumpAndSettle();
    expect(find.textContaining("Yuklab bo'lmadi"), findsOneWidget);
    await tester.tap(find.text('Brauzerda yuklab olish'));
    await tester.pumpAndSettle();
    expect(opened.single, endsWith('/releases/latest'));

    fail = false;
    await tester.tap(find.widgetWithText(FilledButton, 'Qayta urinish'));
    await tester.pumpAndSettle();
    expect(installed, ['/apk/0.6.0.apk']);
  });

  group('Profil', () {
    final badge = find.widgetWithText(Badge, '1');
    final menu = find.text('Ilovani yangilash');

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets(
      '"Keyinroq" dan keyin belgi chiqadi va shu yerdan yangilanadi',
      (tester) async {
        release('0.5.0', '0.4.0');
        await start(
          tester,
          signedIn: true,
          download: (version, {onProgress, cancel}) async =>
              '/apk/$version.apk',
        );
        await tap(tester, later);
        expect(badge, findsOneWidget);

        await tap(tester, find.text('Profil'));
        expect(find.text('0.5.0 versiyasi chiqdi'), findsOneWidget);
        expect(
          tester.getTopLeft(menu).dy,
          lessThan(tester.getTopLeft(find.text('Xavfsizlik')).dy),
        );
        await tap(tester, menu);
        expect(find.text('0.4.0'), findsOneWidget);
        expect(find.text('0.5.0'), findsOneWidget);
        expect(find.text('20 MB'), findsOneWidget);
        expect(find.text('Yangi:\n• Profil da belgi'), findsOneWidget);
        await tap(tester, find.text('Yuklab olish sahifasi'));
        expect(opened.single, endsWith('/releases/tag/v0.5.0'));
        await tap(tester, update);
        expect(installed, ['/apk/0.5.0.apk']);
      },
    );

    testWidgets("eng yangi versiyada belgi ham, tugma ham yo'q", (
      tester,
    ) async {
      release('0.4.0', '0.4.0');
      await start(tester, signedIn: true);
      expect(badge, findsNothing);
      await tap(tester, find.text('Profil'));
      await tap(tester, menu);
      expect(find.text("Eng yangi versiya o'rnatilgan"), findsOneWidget);
      expect(update, findsNothing);
    });

    testWidgets("tavsif kelmasa ham yangilasa bo'ladi", (tester) async {
      release('0.5.0', '0.4.0');
      notes = () => ResponseBody.fromString('limit', 403);
      await start(tester, signedIn: true);
      await tap(tester, later);
      await tap(tester, find.text('Profil'));
      await tap(tester, menu);
      expect(find.textContaining("Tavsifni yuklab bo'lmadi"), findsOneWidget);
      expect(update, findsOneWidget);
    });
  });

  testWidgets(
    "iPhone: APK o'rniga noutbukka ulash aytiladi",
    (tester) async {
      final laptop = find.textContaining('noutbuk');
      release('0.6.0', '0.5.0');
      await start(tester, signedIn: true);
      expect(find.text('0.4.0 → 0.6.0'), findsOneWidget);
      expect(laptop, findsOneWidget);
      expect(update, findsNothing);
      expect(later, findsNothing);

      release('0.5.0', '0.4.0');
      await resume(tester);
      expect(laptop, findsOneWidget);
      await tester.tap(later);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ilovani yangilash'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ilovani yangilash'));
      await tester.pumpAndSettle();
      expect(laptop, findsOneWidget);
      expect(find.text('Yangi:\n• Profil da belgi'), findsOneWidget);
      // APK ga oid narsalar iPhone'da ko'rinmaydi
      expect(update, findsNothing);
      expect(find.text('20 MB'), findsNothing);
      expect(find.text('Yuklab olish sahifasi'), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('kichik ekran va katta shrift: hammasi sig\'adi', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    release('0.5.0', '0.4.0');
    await start(tester);
    await tester.ensureVisible(later);
    expect(tester.takeException(), isNull);
  });

  group('yuklash', () {
    late ProviderContainer container;
    setUp(() {
      container = ProviderContainer(
        overrides: [updateDioProvider.overrideWithValue(github.dio)],
      );
      addTearDown(container.dispose);
    });

    test("to'liq fayl saqlanadi, ikkinchi marta yuklanmaydi", () async {
      final old = File('${dir.path}/updates/KaloriyaAI-0.4.0.apk')
        ..createSync(recursive: true);
      github.handler = (_) async => ResponseBody.fromBytes([1, 2, 3], 200);
      final download = container.read(apkDownloadProvider);
      final path = await download('0.6.0');
      expect(File(path).readAsBytesSync(), [1, 2, 3]);
      expect(old.existsSync(), isFalse);
      expect(
        github.requests.single.uri.path,
        endsWith('/releases/download/v0.6.0/KaloriyaAI-0.6.0.apk'),
      );
      expect(await download('0.6.0'), path);
      expect(github.requests, hasLength(1));
    });

    test("xatodan keyin chala fayl tayyor deb olinmaydi", () async {
      github.handler = (_) async => ResponseBody.fromString('yoq', 404);
      final download = container.read(apkDownloadProvider);
      await expectLater(download('0.6.0'), throwsA(isA<DioException>()));
      github.handler = (_) async => ResponseBody.fromBytes([7], 200);
      expect(File(await download('0.6.0')).readAsBytesSync(), [7]);
    });
  });
}
