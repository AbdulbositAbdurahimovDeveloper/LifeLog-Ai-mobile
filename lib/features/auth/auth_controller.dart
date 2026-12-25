import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';

class Me {
  const Me({required this.id, this.firstName, this.email});

  Me.fromJson(Map<String, dynamic> j)
    : this(id: j['id'], firstName: j['firstName'], email: j['email']);

  final int id;
  final String? firstName;
  final String? email;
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

  Future<void> logout() async {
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
