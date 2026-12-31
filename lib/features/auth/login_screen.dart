import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../core/api_error.dart';
import '../../core/widgets.dart';
import 'auth_controller.dart';
import 'telegram_code_view.dart';
import 'verify_code_view.dart';

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _registering = false;
  bool _busy = false;
  bool _showPassword = false;
  bool _emailTaken = false;
  String? _formError;
  Map<String, String> _fieldErrors = const {};
  PendingCode? _pending;
  TelegramLogin? _telegram;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Map<String, String> _validate(String email) {
    final password = _password.text;
    return {
      if (!_emailPattern.hasMatch(email)) 'email': "To'g'ri email kiriting",
      if (password.isEmpty)
        'password': 'Parolni kiriting'
      else if (_registering && password.length < 8)
        'password': "Parol kamida 8 ta belgi bo'lsin"
      else if (_registering && password.length > 72)
        'password': 'Parol 72 ta belgidan oshmasin',
    };
  }

  void _setMode({required bool registering}) => setState(() {
    _registering = registering;
    _formError = null;
    _emailTaken = false;
    _fieldErrors = const {};
  });

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim();
    final invalid = _validate(email);
    setState(() {
      _fieldErrors = invalid;
      _formError = null;
      _emailTaken = false;
      _busy = invalid.isEmpty;
    });
    if (invalid.isNotEmpty) return;

    final auth = ref.read(authProvider.notifier);
    try {
      if (_registering) {
        final ttl = await auth.register(
          email,
          _password.text,
          _name.text.trim(),
        );
        _pending = PendingCode.sent(email, seconds: ttl);
      } else {
        await auth.login(email, _password.text);
        TextInput.finishAutofillContext();
      }
    } on ApiError catch (e) {
      await _onError(e, email);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() => _external((auth) => auth.loginGoogle());

  Future<void> _startTelegram() =>
      _external((auth) async => _telegram = await auth.startTelegram());

  /// Email va parolsiz kirish yo'llari.
  Future<void> _external(Future<void> Function(AuthController) action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _formError = null;
      _emailTaken = false;
      _fieldErrors = const {};
    });
    try {
      await action(ref.read(authProvider.notifier));
    } on ApiError catch (e) {
      _formError = errorMessage(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onError(ApiError e, String email) async {
    switch (e.code) {
      case 'EMAIL_NOT_VERIFIED':
        try {
          await ref.read(authProvider.notifier).resendCode(email);
          _pending = PendingCode.sent(email);
        } on ApiError catch (resendError) {
          _pending = PendingCode.notSent(email, resendError);
        }
      // Akkaunt ochilgan, faqat xat ketmagan
      case 'MAIL_SEND_FAILED':
        _pending = PendingCode.notSent(email, e);
      default:
        _emailTaken = e.code == 'EMAIL_TAKEN';
        _fieldErrors = e.fieldErrors;
        if (e.fieldErrors.isEmpty) _formError = errorMessage(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _pending;
    final telegram = _telegram;
    final onForm = pending == null && telegram == null;
    final title = telegram != null
        ? 'Telegram kodi'
        : pending != null
        ? 'Emailni tasdiqlang'
        : _registering
        ? "Ro'yxatdan o'tish"
        : 'Kirish';

    return PopScope(
      // Kod oynasida "orqaga" ilovani yopmasin
      canPop: onForm,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _backToForm();
      },
      child: AppBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  spacing: 24,
                  children: [
                    const _Brand(),
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: context.text.headlineLarge,
                      ),
                    ),
                    GlassCard(
                      child: telegram != null
                          ? TelegramCodeView(
                              login: telegram,
                              onBack: _backToForm,
                            )
                          : pending != null
                          ? VerifyCodeView(
                              pending: pending,
                              onBack: _backToForm,
                            )
                          : _form(context),
                    ),
                    if (onForm) ...[
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _setMode(registering: !_registering),
                        child: Text(
                          _registering
                              ? 'Akkauntingiz bormi? Kiring'
                              : "Akkauntingiz yo'qmi? Ro'yxatdan o'ting",
                        ),
                      ),
                      Text(
                        "Botdan foydalanganmisiz? \"Telegram bilan kirish\"ni "
                        "bosing, ma'lumotlaringiz shu yerda chiqadi.",
                        textAlign: TextAlign.center,
                        style: context.text.bodySmall!.copyWith(
                          color: context.colors.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _backToForm() => setState(() {
    _pending = null;
    _telegram = null;
  });

  Widget _form(BuildContext context) => AutofillGroup(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (_registering)
          _Field(
            label: 'Ism (ixtiyoriy)',
            controller: _name,
            error: _fieldErrors['firstName'],
            enabled: !_busy,
            hints: const [AutofillHints.givenName],
            capitalization: TextCapitalization.words,
            maxLength: 100,
          ),
        _Field(
          label: 'Email',
          controller: _email,
          error: _fieldErrors['email'],
          enabled: !_busy,
          hints: const [AutofillHints.email],
          keyboard: TextInputType.emailAddress,
          maxLength: 254,
        ),
        _Field(
          label: 'Parol',
          controller: _password,
          error: _fieldErrors['password'],
          enabled: !_busy,
          hints: [
            _registering ? AutofillHints.newPassword : AutofillHints.password,
          ],
          obscure: !_showPassword,
          action: TextInputAction.done,
          onSubmitted: _submit,
          suffix: IconButton(
            tooltip: _showPassword ? 'Parolni yashirish' : "Parolni ko'rsatish",
            onPressed: () => setState(() => _showPassword = !_showPassword),
            icon: Icon(
              _showPassword
                  ? AppIcons.visibilityOffOutlined
                  : AppIcons.visibilityOutlined,
              color: context.colors.inkMuted,
            ),
          ),
        ),
        if (_formError != null) ErrorText(_formError!),
        if (_emailTaken)
          OutlinedButton(
            onPressed: () => _setMode(registering: false),
            child: const Text('Shu email bilan kirish'),
          ),
        const SizedBox(height: 4),
        PrimaryButton(
          label: _registering ? "Ro'yxatdan o'tish" : 'Kirish',
          busy: _busy,
          onPressed: _submit,
        ),
        OutlinedButton(
          onPressed: _busy ? null : _google,
          child: const Text('Google bilan kirish'),
        ),
        OutlinedButton(
          onPressed: _busy ? null : _startTelegram,
          child: const Text('Telegram bilan kirish'),
        ),
      ],
    ),
  );
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 8,
    children: [
      const CircleAvatar(radius: 5, backgroundColor: AppColors.accent),
      Flexible(child: Text('LifeLog AI', style: context.text.titleMedium)),
    ],
  );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    required this.error,
    required this.enabled,
    required this.hints,
    this.keyboard,
    this.capitalization = TextCapitalization.none,
    this.obscure = false,
    this.action = TextInputAction.next,
    this.maxLength,
    this.onSubmitted,
    this.suffix,
  });

  final String label;
  final TextEditingController controller;
  final String? error;
  final bool enabled;
  final List<String> hints;
  final TextInputType? keyboard;
  final TextCapitalization capitalization;
  final bool obscure;
  final TextInputAction action;
  final int? maxLength;
  final VoidCallback? onSubmitted;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(left: 18),
          child: Text(
            label,
            style: context.text.bodySmall!.copyWith(
              color: context.colors.inkMuted,
            ),
          ),
        ),
      ),
      Semantics(
        label: label,
        child: TextField(
          key: ValueKey(label),
          controller: controller,
          enabled: enabled,
          style: context.text.bodyLarge,
          autofillHints: hints,
          keyboardType: keyboard,
          textCapitalization: capitalization,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: !obscure,
          textInputAction: action,
          inputFormatters: [
            if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
          ],
          onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
          decoration: InputDecoration(errorText: error, suffixIcon: suffix),
        ),
      ),
    ],
  );
}
