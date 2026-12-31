import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

/// Xabar bosilganda ochiladigan sahifalar: manzillar saytdagi bilan bir xil.
/// Ilovada qaysi ekran ochilishi: `HomeShell._openLink`.
const appPages = {
  '/': 'Bosh sahifa',
  '/today': 'Bugun',
  '/history': 'Tarix',
  '/weight': 'Vazn',
  '/notifications': 'Xabarlar',
  '/profile': 'Profil',
  '/profile/security': 'Xavfsizlik',
  '/android': 'Android ilova',
};

/// Server yuboradigan bildirishnomalar. Faqat Android'da: iPhone'da `null`,
/// Firebase u yerda ishga tushirilmaydi.
final pushProvider = Provider<Push?>(
  (_) => defaultTargetPlatform == TargetPlatform.android
      ? const FirebasePush()
      : null,
);

typedef PushMessage = ({String title, String body, String? link});

abstract interface class Push {
  /// `false`: Firebase ishga tushmadi, ilova push'siz davom etadi.
  Future<bool> start();

  /// Android 13+ da tizim oynasi chiqadi, eskisida ruxsat bor deb qaytadi.
  Future<bool> askPermission();

  Future<String?> token();

  /// Firebase tokenni o'zi almashtirganda yangisi.
  Stream<String> get tokenChanges;

  /// Shundan keyin eski tokenga yuborilgan xabar bu telefonga kelmaydi.
  Future<void> deleteToken();

  /// Ilova ochiq turganda kelgan xabarlar: Android ularni o'zi ko'rsatmaydi.
  Stream<PushMessage> get messages;

  /// Yopiq ilovani ochgan xabarning havolasi. Bir marta qaytadi.
  Future<String?> initialLink();

  /// Ilova fonda turganda bosilgan xabarlarning havolasi.
  Stream<String?> get openedLinks;
}

class FirebasePush implements Push {
  const FirebasePush();

  // Token usullari eskirgan deb belgilangan, lekin ataylab qoldirilgan: o'rniga
  // kelgan register() token emas, Installation ID beradi. Unga xabar yuborish
  // uchun backend ham `token` dan `fid` ga o'tishi kerak.

  @override
  Future<bool> start() async {
    try {
      // Sozlama android/app/google-services.json dan olinadi
      await Firebase.initializeApp();
      return true;
    } catch (e) {
      debugPrint('Push ishga tushmadi: $e');
      return false;
    }
  }

  @override
  Future<bool> askPermission() async {
    final settings = await FirebaseMessaging.instance.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized;
  }

  @override
  // ignore: deprecated_member_use
  Future<String?> token() => FirebaseMessaging.instance.getToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenChanges => FirebaseMessaging.instance.onTokenRefresh;

  @override
  // ignore: deprecated_member_use
  Future<void> deleteToken() => FirebaseMessaging.instance.deleteToken();

  @override
  Future<String?> initialLink() async =>
      _link(await FirebaseMessaging.instance.getInitialMessage());

  @override
  Stream<String?> get openedLinks =>
      FirebaseMessaging.onMessageOpenedApp.map(_link);

  @override
  Stream<PushMessage> get messages => FirebaseMessaging.onMessage.map(
    (m) => (
      title:
          m.notification?.title ?? m.data['title'] as String? ?? 'LifeLog AI',
      body: m.notification?.body ?? m.data['body'] as String? ?? '',
      link: _link(m),
    ),
  );

  static String? _link(RemoteMessage? message) =>
      message?.data['link'] as String?;
}

final pushTokensProvider = Provider(
  (ref) => PushTokens(ref.watch(apiClientProvider), ref.watch(pushProvider)),
);

/// Tokenni server bilan bog'laydi. Tartib saytdagi bilan bir xil
/// (LifeLogAi-front, features/push/messaging.ts).
class PushTokens {
  PushTokens(this._api, this._push);

  final ApiClient _api;
  final Push? _push;

  /// Jimgina: yetib bormasa, ilova keyingi ochilganda yana yuboriladi.
  Future<void> save(String token) async {
    try {
      await _api.put('/me/push-token', {'token': token, 'platform': 'ANDROID'});
    } catch (e) {
      debugPrint('Push token yuborilmadi: $e');
    }
  }

  /// Hisobdan chiqishda: keyingi odamga oldingisining xabari bormasin.
  /// [server] false: seans serverda allaqachon yopilgan.
  Future<void> detach({bool server = true}) async {
    final push = _push;
    if (push == null) return;
    Future<void> quietly(Future<Object?> work) =>
        work.then<void>((_) {}, onError: (_) {});
    Future<void> drop() async {
      if (await push.start()) await push.deleteToken();
    }

    // Internet yoki Google xizmati javob bermasa, "Chiqish" osilib qolmasin
    await Future.wait([
      if (server) quietly(_api.delete('/me/push-token')),
      quietly(drop()),
    ]).timeout(const Duration(seconds: 3), onTimeout: () => const []);
  }
}
