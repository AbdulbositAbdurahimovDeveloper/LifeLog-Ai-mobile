import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/api_error.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import 'auth_controller.dart';

/// Kod kutilayotgan email.
class PendingCode {
  /// Server `resend` da muddatni qaytarmaydi, hujjatda 5 daqiqa.
  PendingCode.sent(this.email, {int seconds = 300})
    : expiresAt = clock.now().add(Duration(seconds: seconds)),
      resendAt = clock.now().add(const Duration(seconds: 60)),
      error = null;

  PendingCode.notSent(this.email, ApiError e)
    : expiresAt = null,
      resendAt = clock.now().add(Duration(seconds: e.retryAfter ?? 0)),
      error = errorMessage(e);

  final String email;

  /// `null`: kod yuborilmagan
  final DateTime? expiresAt;
  final DateTime resendAt;
  final String? error;
}

/// Emailga kelgan 6 xonali kodni kiritish.
class VerifyCodeView extends ConsumerStatefulWidget {
  const VerifyCodeView({
    super.key,
    required this.pending,
    required this.onBack,
  });

  final PendingCode pending;
  final VoidCallback onBack;

  @override
  ConsumerState<VerifyCodeView> createState() => _VerifyCodeViewState();
}

class _VerifyCodeViewState extends ConsumerState<VerifyCodeView> {
  static const _length = 6;
  static const _maxAttempts = 5; // server shundan keyin kodni bekor qiladi

  final _code = TextEditingController();
  final _focus = FocusNode();
  late final Timer _ticker;
  late PendingCode _pending = widget.pending;
  late String? _error = widget.pending.error;
  int _attempts = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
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
      // Xat ketmadi: server eski kodni ham bekor qilgan
      if (e.code == 'MAIL_SEND_FAILED') {
        _pending = PendingCode.notSent(_pending.email, e);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _code.clear();
        _focus.requestFocus();
      }
    }
  }

  void _verify() =>
      _run((auth) => auth.verifyEmail(_pending.email, _code.text));

  void _resend() => _run((auth) async {
    await auth.resendCode(_pending.email);
    _pending = PendingCode.sent(_pending.email);
    _attempts = 0;
  });

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final expiresAt = _pending.expiresAt;
    final sent = expiresAt != null;
    final expired = sent && !now.isBefore(expiresAt);
    final exhausted = _attempts >= _maxAttempts;
    final cooldown = _pending.resendAt.difference(now);
    final waiting = cooldown > Duration.zero;
    final muted = context.text.bodySmall!.copyWith(
      color: context.colors.inkMuted,
    );
    final resendLabel = waiting
        ? 'Kodni qayta yuborish (${formatClock(cooldown)})'
        : 'Kodni qayta yuborish';
    final onResend = _busy || waiting ? null : _resend;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Text.rich(
          TextSpan(
            children: [
              if (sent) const TextSpan(text: 'Kod '),
              TextSpan(
                text: _pending.email,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              TextSpan(
                text: sent
                    ? ' manziliga yuborildi'
                    : ' manziliga kod yuborilmadi',
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: context.text.bodyLarge,
        ),
        CodeField(
          controller: _code,
          focus: _focus,
          length: _length,
          enabled: !_busy && !exhausted,
          onCompleted: _verify,
        ),
        if (_error != null) ErrorText(_error!),
        if (exhausted)
          const ErrorText(
            "5 marta noto'g'ri kod kiritildi. Endi bu kod ishlamaydi, yangisini so'rang.",
          )
        else if (expired)
          const ErrorText("Kod eskirdi, yangisini so'rang")
        else if (sent)
          Text(
            'Kod amal qilish muddati: ${formatClock(expiresAt.difference(now))}',
            textAlign: TextAlign.center,
            style: muted,
          ),
        if (exhausted || expired || !sent)
          PrimaryButton(label: resendLabel, busy: _busy, onPressed: onResend)
        else
          OutlinedButton(onPressed: onResend, child: Text(resendLabel)),
        TextButton(
          onPressed: _busy ? null : widget.onBack,
          child: const Text("Emailni o'zgartirish"),
        ),
      ],
    );
  }
}

/// Ko'rinishda 6 katak, aslida bitta maydon: xatdan nusxa qo'yish va klaviatura
/// taklif qilgan kod o'zi ishlaydi.
class CodeField extends StatelessWidget {
  const CodeField({
    super.key,
    required this.controller,
    required this.focus,
    required this.length,
    required this.enabled,
    required this.onCompleted,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final int length;
  final bool enabled;
  final VoidCallback onCompleted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stack(
      children: [
        ExcludeSemantics(
          child: ListenableBuilder(
            listenable: Listenable.merge([controller, focus]),
            builder: (context, _) => Row(
              spacing: 8,
              children: [
                for (var i = 0; i < length; i++)
                  Expanded(
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.tile,
                        borderRadius: BorderRadius.circular(11),
                        border:
                            focus.hasFocus &&
                                i == controller.text.length.clamp(0, length - 1)
                            ? Border.all(color: AppColors.accent, width: 2)
                            : Border.all(color: c.hairline),
                      ),
                      child: Text(
                        i < controller.text.length ? controller.text[i] : '',
                        style: context.text.titleMedium!.copyWith(fontSize: 24),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            alwaysIncludeSemantics: true,
            child: Semantics(
              label: 'Tasdiqlash kodi',
              child: TextField(
                controller: controller,
                focusNode: focus,
                autofocus: true,
                enabled: enabled,
                showCursor: false,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(length),
                ],
                onChanged: (v) {
                  if (v.length == length) onCompleted();
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
