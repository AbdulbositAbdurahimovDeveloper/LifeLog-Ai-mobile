import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';
import '../auth/verify_code_view.dart';

class SecurityScreen extends ConsumerStatefulWidget {
  const SecurityScreen({super.key});

  @override
  ConsumerState<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends ConsumerState<SecurityScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _current = TextEditingController();
  final _code = TextEditingController();
  final _focus = FocusNode();

  /// Google bilan ochilgan akkauntda parol yo'q: uni o'rnatish kerak.
  bool _setting = false;

  /// Kod yuborilgan email.
  String? _waiting;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_email, _password, _current, _code]) {
      c.dispose();
    }
    _focus.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      _error = errorMessage(e);
      if (e is ApiError && e.code == 'CREDENTIALS_ALREADY_SET') {
        _setting = false;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _validPassword() {
    final length = _password.text.length;
    if (length >= 8 && length <= 72) return true;
    setState(() => _error = "Parol 8 dan 72 belgigacha bo'lsin");
    return false;
  }

  Future<void> _saveCredentials(String? knownEmail) async {
    final email = knownEmail ?? _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = "To'g'ri email kiriting");
      return;
    }
    if (!_validPassword()) return;
    await _run(() async {
      await ref
          .read(apiClientProvider)
          .post(
            '/me/credentials',
            json: {'email': email, 'password': _password.text},
          );
      _waiting = email;
    });
  }

  Future<void> _verify() async {
    final auth = ref.read(authProvider.notifier);
    await _run(() async {
      await ref
          .read(apiClientProvider)
          .post('/me/credentials/verify', json: {'code': _code.text});
      await auth.reload();
      _waiting = null;
      _setting = false;
      _password.clear();
      if (mounted) context.toast('Email va parol saqlandi');
    });
    _code.clear();
  }

  Future<void> _changePassword() async {
    if (_current.text.isEmpty) {
      setState(() => _error = 'Joriy parolni kiriting');
      return;
    }
    if (!_validPassword()) return;
    final auth = ref.read(authProvider.notifier);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await _run(() async {
      await ref
          .read(apiClientProvider)
          .post(
            '/me/password',
            json: {
              'currentPassword': _current.text,
              'newPassword': _password.text,
            },
          );
      navigator.popUntil((route) => route.isFirst);
      await auth.forget();
      messenger.showSnackBar(
        const SnackBar(content: Text('Parol almashtirildi. Qayta kiring.')),
      );
    });
  }

  Future<void> _logoutAll() async {
    final sure = await confirmDialog(
      context,
      title: 'Hamma qurilmadan chiqilsinmi?',
      message: 'Sayt va telefonlarda qayta kirish kerak bo\'ladi.',
      action: 'Chiqish',
      danger: true,
    );
    if (!sure || !mounted) return;
    final auth = ref.read(authProvider.notifier);
    final navigator = Navigator.of(context);
    await runSafely(context, () async {
      await ref.read(apiClientProvider).post('/auth/logout-all');
      navigator.popUntil((route) => route.isFirst);
      await auth.forget();
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authProvider).value;
    if (me == null) return const AppBackground(child: SizedBox());
    final needsEmail = me.email == null;
    final setting = needsEmail || _setting;

    return AppPage(
      title: 'Xavfsizlik',
      children: [
        Section(
          title: 'Kirish usullari',
          children: [
            _linked('Email', me.email ?? "Qo'shilmagan", me.email != null),
            _linked(
              'Google',
              me.googleLinked ? 'Ulangan' : 'Ulanmagan',
              me.googleLinked,
            ),
            if (!me.googleLinked)
              OutlinedButton(
                onPressed: () => runSafely(
                  context,
                  ref.read(authProvider.notifier).linkGoogle,
                ),
                child: const Text("Google'ni ulash"),
              ),
            _linked(
              'Telegram',
              me.telegramLinked ? 'Ulangan' : 'Ulanmagan',
              me.telegramLinked,
            ),
            Text(
              "Telegram'ni ulash hozircha saytda qilinadi.",
              style: context.muted,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Section(
          title: setting ? "Email va parol o'rnatish" : 'Parolni almashtirish',
          children: _waiting != null
              ? _codeForm()
              : _passwordForm(me.email, setting),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _logoutAll,
          style: OutlinedButton.styleFrom(
            foregroundColor: context.colors.danger,
          ),
          child: const Text('Hamma qurilmadan chiqish'),
        ),
      ],
    );
  }

  Widget _linked(String name, String value, bool on) => Row(
    spacing: 10,
    children: [
      Icon(
        on ? AppIcons.checkCircle : AppIcons.circleOutlined,
        size: 20,
        color: on ? context.colors.link : context.colors.inkMuted,
      ),
      Text(name, style: context.text.titleMedium),
      Expanded(
        child: Text(value, textAlign: TextAlign.end, style: context.muted),
      ),
    ],
  );

  List<Widget> _codeForm() => [
    Text('Kod $_waiting manziliga yuborildi', textAlign: TextAlign.center),
    CodeField(
      controller: _code,
      focus: _focus,
      length: 6,
      enabled: !_busy,
      onCompleted: _verify,
    ),
    if (_error != null) ErrorText(_error!),
    TextButton(
      onPressed: () => setState(() {
        _waiting = null;
        _error = null;
      }),
      child: const Text("Emailni o'zgartirish"),
    ),
  ];

  List<Widget> _passwordForm(String? email, bool setting) => [
    if (email == null)
      TextField(
        key: const ValueKey('Email'),
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        decoration: const InputDecoration(labelText: 'Email'),
      ),
    if (!setting)
      TextField(
        key: const ValueKey('Joriy parol'),
        controller: _current,
        obscureText: true,
        autofillHints: const [AutofillHints.password],
        decoration: const InputDecoration(labelText: 'Joriy parol'),
      ),
    TextField(
      key: const ValueKey('Yangi parol'),
      controller: _password,
      obscureText: true,
      autofillHints: const [AutofillHints.newPassword],
      decoration: const InputDecoration(
        labelText: 'Yangi parol',
        helperText: 'Kamida 8 belgi',
      ),
    ),
    if (_error != null) ErrorText(_error!),
    PrimaryButton(
      label: setting ? 'Kod yuborish' : 'Parolni almashtirish',
      busy: _busy,
      onPressed: () => setting ? _saveCredentials(email) : _changePassword(),
    ),
    if (email != null)
      TextButton(
        onPressed: () => setState(() {
          _setting = !_setting;
          _error = null;
        }),
        child: Text(
          setting ? 'Parolim bor, almashtirish' : "Parolim yo'q, o'rnatish",
        ),
      ),
  ];
}
