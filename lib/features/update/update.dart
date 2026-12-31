import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Sayt va bot ham APK ni shu yerdan oladi. Sinov uchun: --dart-define=RELEASES_URL=...
const releasesUrl = String.fromEnvironment(
  'RELEASES_URL',
  defaultValue: 'https://github.com/AbdulbositAbdurahimovDeveloper/LifeLog-Ai-mobile/releases',
);

const _channel = MethodChannel('uz.abdulbosit.calorie/update');

/// iPhone ilovani o'zi yangilay olmaydi: noutbukka ulab, `tool/iphone.sh` bilan
/// yangilanadi. App Store'ga chiqqach, shu yer do'kon havolasiga almashadi.
bool get updatesFromLaptop => defaultTargetPlatform == TargetPlatform.iOS;

class AppUpdate {
  const AppUpdate({
    required this.installed,
    required this.latest,
    required this.required,
    required this.later,
  });

  final String installed, latest;

  /// O'rnatilgan versiya server bilan endi ishlay olmaydi.
  final bool required;

  /// Bugun shu versiyaga "Keyinroq" bosilgan: ekran chiqmaydi, Profil'da belgi turadi.
  final bool later;

  bool get available => isOlder(installed, latest);

  bool get showScreen => available && (required || !later);
}

/// "0.9.0" < "0.10.0". Boshqa ko'rinishdagi yozuv [FormatException] beradi.
bool isOlder(String a, String b) {
  final x = _numbers(a), y = _numbers(b);
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i] < y[i];
  }
  return false;
}

List<int> _numbers(String version) {
  final m = RegExp(r'^(\d+)\.(\d+)\.(\d+)$').firstMatch(version);
  if (m == null) throw FormatException('Versiya', version);
  return [for (var i = 1; i <= 3; i++) int.parse(m[i]!)];
}

final updateDioProvider = Provider(
  (_) => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  ),
);

/// `null`: yangi versiyani bilib bo'lmadi (internet yo'q).
final updateProvider = NotifierProvider<UpdateController, AppUpdate?>(
  UpdateController.new,
);

class UpdateController extends Notifier<AppUpdate?> {
  static const _laterKey = 'updateLater';
  static const _storage = FlutterSecureStorage();

  /// Sana va versiya: o'sha kuni undan yangisi chiqsa, ekran yana ko'rinadi.
  static String _laterMark(String latest) =>
      '${clock.now().toIso8601String().substring(0, 10)} $latest';

  @override
  AppUpdate? build() {
    check();
    return null;
  }

  Future<void> check() async {
    try {
      final info = await _channel.invokeMapMethod<String, String>('info');
      final res = await ref
          .read(updateDioProvider)
          .get<String>(
            '$releasesUrl/latest/download/version.json',
            options: Options(responseType: ResponseType.plain),
          );
      final json = jsonDecode(res.data!) as Map<String, dynamic>;
      final installed = info!['version']!;
      final latest = json['latest'] as String;
      final found = AppUpdate(
        installed: installed,
        latest: latest,
        // Chegara xato yozilsa ham eng yangi ilova qulflanmaydi
        required:
            isOlder(installed, latest) &&
            isOlder(installed, json['minSupported'] as String),
        later: await _storage.read(key: _laterKey) == _laterMark(latest),
      );
      if (ref.mounted) state = found;
    } catch (e) {
      // Internet yo'q yoki fayl buzuq: ilova ishlayveradi
      debugPrint('Yangi versiya tekshirilmadi: $e');
    }
  }

  /// Shu versiya haqidagi tavsiya ertasigacha qayta chiqmaydi.
  void later() {
    final u = state!;
    state = AppUpdate(
      installed: u.installed,
      latest: u.latest,
      required: u.required,
      later: true,
    );
    _storage.write(key: _laterKey, value: _laterMark(u.latest));
  }
}

/// Reliz sahifasidagi tavsif va APK hajmi.
class ReleaseInfo {
  ReleaseInfo.fromJson(Map<String, dynamic> j)
    : notes = _plain(j['body'] as String? ?? ''),
      apkBytes =
          (j['assets'] as List)
                  .where((a) => (a['name'] as String).endsWith('.apk'))
                  .firstOrNull?['size']
              as int?;

  final String notes;
  final int? apkBytes;

  /// Tavsif markdown'da yoziladi, ilovada oddiy matn bo'lib chiqadi. Boshidagi
  /// "Android uchun (...)." va oxiridagi "O'rnatish:" faqat yuklab olish sahifasi uchun.
  static String _plain(String markdown) => markdown
      .replaceFirst(RegExp(r'^Android uchun \([^)]*\)\.\s*'), '')
      .replaceFirst(RegExp(r"\*\*O'rnatish:\*\*[\s\S]*"), '')
      .replaceAll(RegExp(r'\*\*|`|^#+ +', multiLine: true), '')
      .replaceAll(RegExp(r'^[-*] +', multiLine: true), '• ')
      .trim();
}

/// Faqat yangilash sahifasi ochilganda so'raladi: GitHub API'da limit bor
/// (har IP uchun soatiga 60), mobil internetda bitta IP ko'pchilikniki.
final releaseInfoProvider = FutureProvider.autoDispose
    .family<ReleaseInfo, String>((ref, version) async {
      final api = releasesUrl.replaceFirst(
        'https://github.com/',
        'https://api.github.com/repos/',
      );
      final res = await ref
          .read(updateDioProvider)
          .get<String>(
            '$api/tags/v$version',
            options: Options(responseType: ResponseType.plain),
          );
      return ReleaseInfo.fromJson(
        jsonDecode(res.data!) as Map<String, dynamic>,
      );
    });

String formatMb(int bytes) => '${(bytes / 1024 / 1024).round()}';

typedef ApkDownload = Future<String> Function(
  String version, {
  ProgressCallback? onProgress,
  CancelToken? cancel,
});

/// APK ni yuklab, telefondagi yo'lini qaytaradi.
final apkDownloadProvider = Provider<ApkDownload>(
  (ref) => (version, {onProgress, cancel}) async {
    final info = await _channel.invokeMapMethod<String, String>('info');
    final dir = Directory(info!['dir']!);
    // Ilovaning eski nomi: o'rnatilgan ilovalar shu nomni qidiradi, o'zgartirilmaydi
    final name = 'KaloriyaAI-$version.apk';
    final file = File('${dir.path}/$name');
    // O'rnatish bekor qilingan bo'lsa, ikkinchi marta yuklanmaydi
    if (await file.exists()) return file.path;
    // Oldingi versiyalar joy egallab turmasin
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    // Chala fayl tayyor deb olinmasligi uchun nomi oxirida beriladi
    final part = '${file.path}.part';
    await ref
        .read(updateDioProvider)
        .download(
          '$releasesUrl/download/v$version/$name',
          part,
          onReceiveProgress: onProgress,
          cancelToken: cancel,
        );
    await File(part).rename(file.path);
    return file.path;
  },
);

/// Tizimning o'rnatish oynasini ochadi.
Future<void> installApk(String path) =>
    _channel.invokeMethod<void>('install', path);
