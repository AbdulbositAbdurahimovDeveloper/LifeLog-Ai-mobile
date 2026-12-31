import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../push/push.dart';
import 'google.dart';
import 'telegram_code_view.dart';

class Me {
  Me.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      role = j['role'] ?? 'USER',
      firstName = j['firstName'],
      email = j['email'],
      plan = j['plan'],
      telegramLinked = j['telegramLinked'] ?? false,
      googleLinked = j['googleLinked'] ?? false,
      pushTokenRequired = j['pushTokenRequired'] ?? false;

  final int id;
  final String role;
  final String? firstName;
  final String? email;
  final String? plan;
  final bool telegramLinked;
  final bool googleLinked;

  /// Serverda bu qurilmaning push tokeni yo'q: yuborish kerak.
  final bool pushTokenRequired;

  bool get isAdmin => role == 'ADMIN';
}

/// Kirgan odam yoki `null` (kirish ekrani ko'rsatiladi).
final authProvider = AsyncNotifierProvider<AuthController, Me?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<Me?> {
  ApiClient get _api => ref.read(apiClientProvider);

  @override
  Future<Me?> build() async {
    _api.onSessionExpired = () => state = const AsyncData(null);
    if (await ref.read(tokenStoreProvider).readRefresh() == null) return null;
    try {
      return await _loadMe();
    } on ApiError catch (e) {
      if (e.status == 401) return null;
      rethrow;
    }
  }

  Future<Me> _loadMe() async => Me.fromJson(await _api.get('/me'));

  Future<void> login(String email, String password) =>
      _signIn('/auth/login', {'email': email, 'password': password});

  Future<void> loginGoogle() async => _signIn('/auth/google', {
    'idToken': await ref.read(googleIdTokenProvider)(),
  });

  /// Telegram orqali kirish: so'rov ochiladi, kodni bot beradi.
  Future<TelegramLogin> startTelegram() async => TelegramLogin.fromJson(
    await _api.post('/auth/telegram-code', auth: false),
  );

  Future<void> verifyTelegram(String requestId, String code) => _signIn(
    '/auth/telegram-code/verify',
    {'requestId': requestId, 'code': code},
  );

  /// Kirgan akkauntga Google'ni ulaydi: keyin u bilan ham kiriladi.
  Future<void> linkGoogle() async {
    final idToken = await ref.read(googleIdTokenProvider)();
    await _api.post('/auth/link-google', json: {'idToken': idToken});
    await reload();
  }

  /// Emailga kod ketadi. Kod necha soniya yashashini qaytaradi.
  Future<int> register(String email, String password, String firstName) async {
    final data = await _api.post(
      '/auth/register',
      json: {
        'email': email,
        'password': password,
        if (firstName.isNotEmpty) 'firstName': firstName,
      },
      auth: false,
    );
    return data['expiresIn'];
  }

  Future<void> verifyEmail(String email, String code) =>
      _signIn('/auth/verify-email', {'email': email, 'code': code});

  Future<void> resendCode(String email) => _api.post(
    '/auth/verify-email/resend',
    json: {'email': email},
    auth: false,
  );

  /// Ulangan hisoblar o'zgargandan keyin.
  Future<void> reload() async => state = AsyncData(await _loadMe());

  /// Server hamma seansni yopgan (parol almashdi, "hamma joydan chiqish").
  Future<void> forget() async {
    await ref.read(pushTokensProvider).detach(server: false);
    await ref.read(tokenStoreProvider).clear();
    state = const AsyncData(null);
  }

  Future<void> logout() async {
    // Seans hali ochiqligida: server tokenni kimniki ekanini shundan biladi
    await ref.read(pushTokensProvider).detach();
    final store = ref.read(tokenStoreProvider);
    final refresh = await store.readRefresh();
    await store.clear();
    state = const AsyncData(null);
    // Internet bo'lmasa ham telefondan chiqiladi, serverdagi seans keyin eskiradi
    if (refresh != null) {
      unawaited(
        _api
            .post('/auth/logout', json: {'refreshToken': refresh}, auth: false)
            .then<void>((_) {}, onError: (_) {}),
      );
    }
  }

  Future<void> _signIn(String path, Map<String, String> json) async {
    final tokens = await _api.post(path, json: json, auth: false);
    await ref.read(tokenStoreProvider).save(tokens);
    state = AsyncData(await _loadMe());
  }
}
