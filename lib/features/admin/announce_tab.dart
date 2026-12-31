import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../notifications/notification_bell.dart';
import '../notifications/notifications.dart';
import '../push/push.dart';
import 'admin_data.dart';

const _maxTitle = 100, _maxBody = 500, _maxPrompt = 1000;

typedef _Text = ({String title, String body});

/// Qaysi amal ketyapti: shu paytda forma qulflanadi.
enum _Busy { me, reach, all }

/// Uzunlik server kabi sanaladi (emoji ikki belgi), ortig'i qizil ko'rinadi.
InputDecoration _limited(
  BuildContext context,
  String label,
  String text,
  int max, {
  String? error,
  String? hint,
  bool multiline = false,
}) {
  OutlineInputBorder rounded(InputBorder? base) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(24),
    borderSide: base!.borderSide,
  );
  final theme = Theme.of(context).inputDecorationTheme;
  final decoration = InputDecoration(
    labelText: label,
    alignLabelWithHint: true,
    hintText: hint,
    hintMaxLines: 3,
    errorText: error,
    counterText: '${text.length}/$max',
    counterStyle: context.text.bodySmall!.copyWith(
      color: text.length > max
          ? context.colors.danger
          : context.colors.inkMuted,
    ),
  );
  if (!multiline) return decoration;
  // Umumiy maydon to'liq yumaloq: ko'p qatorda matn burchakka tegib qoladi
  return decoration.copyWith(
    enabledBorder: rounded(theme.enabledBorder),
    focusedBorder: rounded(theme.focusedBorder),
    errorBorder: rounded(theme.errorBorder),
    focusedErrorBorder: rounded(theme.focusedErrorBorder),
  );
}

/// E'lon: matnni yozish (xohlasa AI yordamida), o'ziga sinab ko'rish va
/// hammaga yuborish.
class AnnounceTab extends ConsumerStatefulWidget {
  const AnnounceTab({super.key});

  @override
  ConsumerState<AnnounceTab> createState() => _AnnounceTabState();
}

class _AnnounceTabState extends ConsumerState<AnnounceTab> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _link = appPages.keys.first;

  /// AI almashtirgan matnlar: "Ortga" oxirgisini qaytaradi.
  final _history = <_Text>[];
  Map<String, String> _fieldErrors = const {};
  String? _error;
  String? _notice;
  _Busy? _busy;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _canSend =>
      _busy == null &&
      _title.text.trim().isNotEmpty &&
      _body.text.trim().isNotEmpty &&
      _title.text.length <= _maxTitle &&
      _body.text.length <= _maxBody;

  /// Bir vaqtda bitta so'rov: ikki marta bosilsa xabar ikki marta borar edi.
  Future<void> _run(_Busy kind, Future<void> Function(ApiClient) action) async {
    if (_busy != null) return;
    setState(() {
      _busy = kind;
      _error = _notice = null;
      _fieldErrors = const {};
    });
    try {
      await action(ref.read(apiClientProvider));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ApiError) {
          _fieldErrors = {
            for (final f in e.fieldErrors.entries)
              if (f.key == 'title' || f.key == 'body') f.key: f.value,
          };
        }
        final lost = e is ApiError && (e.status == 0 || e.status >= 500);
        if (kind != _Busy.reach && lost) {
          // Javob yo'qolgan, xabar esa ketgan bo'lishi mumkin
          _error =
              "Serverdan tasdiq kelmadi, lekin xabar ketgan bo'lishi mumkin. "
              "Qayta yuborishdan oldin 🔔 bo'limini tekshiring.";
        } else if (_fieldErrors.isEmpty) {
          _error = errorMessage(e);
        }
      });
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<Json> _send(ApiClient api, String audience) async => await api.post(
    '/admin/notifications',
    json: {
      'title': _title.text.trim(),
      'body': _body.text.trim(),
      'link': _link,
      'audience': audience,
    },
  ) as Json;

  Future<void> _sendToMe() => _run(_Busy.me, (api) async {
    final sent = await _send(api, 'ME');
    if (!mounted) return;
    ref.invalidate(unreadProvider);
    setState(
      () => _notice = sent['devices'] == 0
          ? "Shu akkauntda push yoqilgan qurilma yo'q, xabar faqat 🔔 ga tushdi."
          : "O'zingizga yuborildi: ${sent['devices']} ta qurilma ✓",
    );
  });

  Future<void> _sendToAll() async {
    Json? reach;
    await _run(
      _Busy.reach,
      (api) async =>
          reach = await api.get('/admin/notifications/reach?audience=ALL'),
    );
    if (reach == null || !mounted) return;
    final sure = await confirmDialog(
      context,
      title: 'Hammaga yuborilsinmi?',
      message:
          "${reach!['users']} kishi, ${reach!['devices']} qurilma. Qaytarib bo'lmaydi.",
      action: 'Ha, hammaga yuborish',
    );
    if (!sure || !mounted) return;
    await _run(_Busy.all, (api) async {
      final sent = await _send(api, 'ALL');
      if (!mounted) return;
      ref.invalidate(unreadProvider);
      setState(() {
        _notice =
            'Hammaga yuborildi: ${sent['users']} kishi, ${sent['devices']} qurilma ✓';
        // Yuborilgan e'lon formada qolmaydi: bilmasdan ikkinchi marta ketmasin
        _title.clear();
        _body.clear();
        _link = appPages.keys.first;
        _history.clear();
      });
    });
  }

  Future<void> _editWithAi() async {
    final before = (title: _title.text, body: _body.text);
    final text = await showSheet<_Text>(
      context,
      title: 'AI orqali tahrirlash',
      child: _AiEdit(text: before),
    );
    if (text == null || !mounted) return;
    _history.add(before);
    _setText(text);
  }

  void _setText(_Text text) => setState(() {
    _title.text = text.title;
    _body.text = text.body;
    _fieldErrors = const {};
  });

  @override
  Widget build(BuildContext context) {
    final idle = _busy == null;
    return AppPage(
      actions: const [NotificationBell()],
      title: "E'lon yuborish",
      children: [
        _PhonePreview(title: _title.text, body: _body.text),
        const SizedBox(height: 12),
        Section(
          title: 'Xabar',
          action: TextButton.icon(
            onPressed: idle ? _editWithAi : null,
            icon: Icon(AppIcons.memory, size: 18),
            label: const Text('AI orqali tahrirlash'),
          ),
          children: [
            if (_history.isNotEmpty)
              Row(
                children: [
                  Expanded(
                    child: Text("AI matni qo'yildi.", style: context.muted),
                  ),
                  TextButton(
                    onPressed: idle
                        ? () => _setText(_history.removeLast())
                        : null,
                    child: const Text('Ortga'),
                  ),
                ],
              ),
            TextField(
              key: const ValueKey('Sarlavha'),
              controller: _title,
              readOnly: !idle,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              decoration: _limited(
                context,
                'Sarlavha',
                _title.text,
                _maxTitle,
                error: _fieldErrors['title'],
              ),
            ),
            TextField(
              key: const ValueKey('Matn'),
              controller: _body,
              readOnly: !idle,
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: _limited(
                context,
                'Matn',
                _body.text,
                _maxBody,
                error: _fieldErrors['body'],
                multiline: true,
              ),
            ),
            Select<String>(
              label: 'Xabar bosilganda ochiladigan sahifa',
              options: appPages,
              value: _link,
              onChanged: idle ? (link) => setState(() => _link = link) : null,
            ),
            if (_error != null) ErrorText(_error!),
            if (_notice != null)
              Semantics(
                liveRegion: true,
                child: Text(_notice!, textAlign: TextAlign.center),
              ),
            OutlinedButton(
              onPressed: _canSend ? _sendToMe : null,
              child: Text(
                _busy == _Busy.me ? 'Yuborilmoqda…' : "O'zimga yuborish",
              ),
            ),
            PrimaryButton(
              label: 'Hammaga yuborish',
              busy: _busy == _Busy.reach || _busy == _Busy.all,
              onPressed: _canSend ? _sendToAll : null,
            ),
          ],
        ),
      ],
    );
  }
}

/// Xabar telefonning qulflangan ekranida taxminan shunday ko'rinadi.
class _PhonePreview extends StatelessWidget {
  const _PhonePreview({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => GlassCard(
    child: Column(
      spacing: 12,
      children: [
        Text("Telefonda shunday ko'rinadi", style: context.muted),
        Ink(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
            color: context.colors.tile,
            shape: tileShape,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              const SizedBox.square(
                dimension: 38,
                child: CustomPaint(painter: _Logo()),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            title.isEmpty ? 'Sarlavha' : title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.titleSmall,
                          ),
                        ),
                        Text(
                          'hozir',
                          style: context.text.bodySmall!.copyWith(
                            color: context.colors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      body.isEmpty ? 'Xabar matni shu yerda chiqadi' : body,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Ilova belgisi: to'q fonda ochiq halqa va nuqta.
class _Logo extends CustomPainter {
  const _Logo();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()..color = const Color(0xFF0B2A2A);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      paint,
    );
    canvas.drawCircle(
      center,
      size.width * .07,
      paint..color = AppColors.accent,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: size.width * .27),
      -pi / 2,
      pi * 1.5,
      false,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * .08
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Logo old) => false;
}

/// AI javobi shu varaqda ko'rinadi, "Qo'llash" bosilmaguncha forma o'zgarmaydi.
class _AiEdit extends ConsumerStatefulWidget {
  const _AiEdit({required this.text});

  final _Text text;

  @override
  ConsumerState<_AiEdit> createState() => _AiEditState();
}

class _AiEditState extends ConsumerState<_AiEdit> {
  late final _prompt = TextEditingController(
    text: [
      widget.text.title.trim(),
      widget.text.body.trim(),
    ].where((s) => s.isNotEmpty).join('\n\n'),
  );
  Json? _draft;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _prompt.dispose();
    super.dispose();
  }

  static String _message(Object e) => switch (e) {
    ApiError(code: 'AI_NOT_CONFIGURED') =>
      "AI modeli tanlanmagan. Uni «AI model» bo'limida tanlang.",
    ApiError(:final fieldErrors) when fieldErrors.isNotEmpty =>
      fieldErrors.values.first,
    _ => errorMessage(e),
  };

  Future<void> _prepare() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final draft = await ref
          .read(apiClientProvider)
          .post(
            '/admin/notifications/draft',
            json: {
              'title': widget.text.title,
              'body': widget.text.body,
              'prompt': _prompt.text.trim(),
            },
            slow: true,
          );
      if (mounted) setState(() => _draft = draft as Json);
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final ready =
        !_busy &&
        _prompt.text.trim().isNotEmpty &&
        _prompt.text.length <= _maxPrompt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        TextField(
          key: const ValueKey("AI ko'rsatma"),
          controller: _prompt,
          readOnly: _busy,
          minLines: 4,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: _limited(
            context,
            "AI uchun matn va ko'rsatma",
            _prompt.text,
            _maxPrompt,
            multiline: true,
            hint: 'Masalan: ovqat rasmidan kaloriya hisoblash tezlashganini iliq ohangda ayting',
          ),
        ),
        if (draft != null)
          Opacity(
            opacity: _busy ? .5 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text('Tayyor matn', style: context.muted),
                Text(draft['title'], style: context.text.titleMedium),
                Text(draft['body']),
                if (draft['aiUsed'] != true)
                  Text(
                    "Bu safar AI ishlatilmadi. Matnni o'zingiz ko'rib chiqing.",
                    style: context.muted,
                  ),
              ],
            ),
          ),
        if (_error != null) ErrorText(_error!),
        if (draft == null)
          PrimaryButton(
            label: 'Tayyorlash',
            busy: _busy,
            onPressed: ready ? _prepare : null,
          )
        else ...[
          OutlinedButton(
            onPressed: ready ? _prepare : null,
            child: Text(_busy ? 'Tayyorlanmoqda…' : 'Qayta tayyorlash'),
          ),
          PrimaryButton(
            label: "Qo'llash",
            onPressed: _busy
                ? null
                : () => Navigator.pop<_Text>(context, (
                    title: draft['title'],
                    body: draft['body'],
                  )),
          ),
        ],
      ],
    );
  }
}
