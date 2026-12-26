import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/api_error.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import 'auth_controller.dart';
import 'verify_code_view.dart';

/// Havolani ilovadan tashqarida ochadi. `false`: ochadigan ilova yo'q.
final openUrlProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (url) => launchUrl(url, mode: LaunchMode.externalApplication),
);

/// Serverda ochilgan so'rov: botni shu havola bilan ochgan odamga kod keladi.
class TelegramLogin {
  TelegramLogin.fromJson(Map<String, dynamic> j)
    : requestId = j['requestId'],
      botUrl = Uri.parse(j['botUrl']),
      expiresAt = clock.now().add(Duration(seconds: j['expiresIn']));

  final String requestId;
  final Uri botUrl;
  final DateTime expiresAt;
}

/// Botdan kelgan 6 xonali kodni kiritish.
class TelegramCodeView extends ConsumerStatefulWidget {
  const TelegramCodeView({
    super.key,
    required this.login,
    required this.onBack,
  });

  final TelegramLogin login;
  final VoidCallback onBack;

  @override
  ConsumerState<TelegramCodeView> createState() => _TelegramCodeViewState();
}

class _TelegramCodeViewState extends ConsumerState<TelegramCodeView> {
  static const _length = 6;
  static const _maxAttempts = 5; // server shundan keyin so'rovni o'chiradi

  final _code = TextEditingController();
  final _focus = FocusNode();
  late final Timer _ticker;
  late TelegramLogin _login = widget.login;
  String? _error;
  int _attempts = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
    unawaited(_openBot());
  }

  @override
  void dispose() {
    _ticker.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _openBot() async {
    var opened = false;
    try {
      opened = await ref.read(openUrlProvider)(_login.botUrl);
    } catch (e) {
      debugPrint('Telegram ochilmadi: $e');
    }
    if (!mounted) return;
    setState(
      () => _error = opened ? null : "Telegram'ni ochib bo'lmadi. Telefonda Telegram borligini tekshiring.",
    );
  }

  Future<void> _run(Future<void> Function(AuthController) action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(ref.read(authProvider.notifier));
    } on ApiError catch (e) {
      _error = errorMessage(e);
      if (e.code == 'VERIFICATION_CODE_INVALID') _attempts++;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _code.clear();
        _focus.requestFocus();
      }
    }
  }

  void _verify() =>
      _run((auth) => auth.verifyTelegram(_login.requestId, _code.text));

  void _restart() => _run((auth) async {
    _login = await auth.startTelegram();
    _attempts = 0;
    await _openBot();
  });

  @override
  Widget build(BuildContext context) {
    final left = _login.expiresAt.difference(clock.now());
    final expired = left <= Duration.zero;
    final exhausted = _attempts >= _maxAttempts;
    final dead = expired || exhausted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Text(
          "Telegram'da Start tugmasini bosing. Bot yuborgan 6 xonali kodni "
          'shu yerga yozing.',
          textAlign: TextAlign.center,
          style: context.text.bodyLarge,
        ),
        CodeField(
          controller: _code,
          focus: _focus,
          length: _length,
          enabled: !_busy && !dead,
          onCompleted: _verify,
        ),
        if (_error != null) ErrorText(_error!),
        if (exhausted)
          const ErrorText("5 marta noto'g'ri kod kiritildi. Yangi kod oling.")
        else if (expired)
          const ErrorText('Kod eskirdi, yangisini oling')
        else
          Text(
            'Kod amal qilish muddati: ${formatClock(left)}',
            textAlign: TextAlign.center,
            style: context.text.bodySmall!.copyWith(
              color: context.colors.inkMuted,
            ),
          ),
        if (dead)
          PrimaryButton(
            label: 'Yangi kod olish',
            busy: _busy,
            onPressed: _busy ? null : _restart,
          )
        else
          OutlinedButton(
            onPressed: _busy ? null : _openBot,
            child: const Text("Telegram'ni ochish"),
          ),
        TextButton(
          onPressed: _busy ? null : widget.onBack,
          child: const Text('Orqaga'),
        ),
      ],
    );
  }
}
