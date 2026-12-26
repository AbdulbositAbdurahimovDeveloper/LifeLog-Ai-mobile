import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/api_error.dart';

/// Saytning Google client id'si (ochiq qiymat): server ID token'ni shu bilan
/// tekshiradi. Ilovaning o'zi Google Cloud'da paket nomi va imzosi bilan yozilgan.
const _webClientId =
    '1002955794129-23o2ongvm0digeqklp32i2c44k6ur5gr.apps.googleusercontent.com';

/// Google hisobini tanlash oynasi: server tekshiradigan ID token qaytaradi.
final googleIdTokenProvider = Provider<Future<String> Function()>((ref) {
  Future<void>? ready;
  return () async {
    final google = GoogleSignIn.instance;
    try {
      // initialize ilova ishlaguncha bir marta chaqiriladi
      await (ready ??= google.initialize(serverClientId: _webClientId));
      final token = (await google.authenticate()).authentication.idToken;
      if (token != null) return token;
    } catch (e) {
      // Sababi logcat'da qoladi (token yozilmaydi)
      debugPrint('Google bilan kirish: $e');
      if (e is! GoogleSignInException) ready = null;
    }
    throw const ApiError(0, 'GOOGLE_FAILED');
  };
});
