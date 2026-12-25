import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Access token faqat xotirada, refresh token qurilmaning himoyalangan xotirasida.
class TokenStore {
  TokenStore([this._storage = const FlutterSecureStorage()]);

  static const _key = 'refreshToken';
  final FlutterSecureStorage _storage;

  String? access;

  Future<String?> readRefresh() => _storage.read(key: _key);

  Future<void> save(Map<String, dynamic> tokens) async {
    // Avval refresh: eskisi 30 soniyadan keyin ishlamaydi, yangisini yo'qotib bo'lmaydi
    await _storage.write(key: _key, value: tokens['refreshToken'] as String);
    access = tokens['accessToken'] as String;
  }

  Future<void> clear() async {
    access = null;
    await _storage.delete(key: _key);
  }
}
