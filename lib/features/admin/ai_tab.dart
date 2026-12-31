import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../notifications/notification_bell.dart';
import 'admin_data.dart';

const _providers = ['OPENAI', 'OPENROUTER', 'ANTHROPIC', 'GEMINI'];

/// AI modelni almashtirish: tanlash, sinash, narx, yoqish.
class AiTab extends ConsumerWidget {
  const AiTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(
    actions: const [NotificationBell()],
    title: 'AI model',
    onRefresh: () async => ref.read(revisionProvider.notifier).bump(),
    children: [
      Loaded<dynamic>(
        value: ref.watch(adminProvider('/ai')),
        builder: (data) => _Steps(settings: (data as Json)['settings']),
      ),
    ],
  );
}

class _Steps extends ConsumerWidget {
  const _Steps({required this.settings});

  final Json settings;

  static String _model(Json? m) =>
      m == null ? "yo'q" : '${m['provider']}: ${m['model']}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final candidate = settings['candidate'] as Json?;
    final tested = candidate != null && settings['candidateTestOk'] == true;
    Future<void> post(String path, [String? done]) => adminAction(
      context,
      ref,
      (api) => api.post('/admin/ai/$path'),
      done: done,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Section(
          title: 'Hozirgi model',
          children: [Text(_model(settings['active']))],
        ),
        Section(
          title: '1. Nomzod model',
          children: [
            Text(
              candidate == null
                  ? "Yangi modelni tanlang. Faol model o'zgarmaydi."
                  : _model(candidate),
              style: context.muted,
            ),
            OutlinedButton(
              onPressed: () => showSheet<void>(
                context,
                title: 'Model tanlash',
                child: const _ModelPicker(),
              ),
              child: Text(
                candidate == null ? 'Model tanlash' : 'Nomzodni almashtirish',
              ),
            ),
          ],
        ),
        if (candidate != null)
          Section(
            title: '2. Sinov',
            children: [
              Text(
                tested ? "Sinovdan o'tgan." : "Sinovni yoqing va botga rasm yuboring. Shu so'rovlar faqat nomzod modelda ishlaydi.",
                style: context.muted,
              ),
              ActionButton(
                label: 'Sinovni yoqish',
                action: () => post('test-mode/start', 'Sinov yoqildi'),
                secondary: true,
              ),
              ActionButton(
                label: "Sinovni o'chirish",
                action: () => post('test-mode/stop', "Sinov o'chirildi"),
                secondary: true,
              ),
            ],
          ),
        if (tested) ...[
          const Section(title: '3. Narx', children: [_PriceForm()]),
          Section(
            title: '4. Faollashtirish',
            children: [
              Text(
                "Nomzod hamma foydalanuvchilar uchun faol model bo'ladi.",
                style: context.muted,
              ),
              PrimaryButton(
                label: 'Faollashtirish',
                onPressed: () async {
                  final sure = await confirmDialog(
                    context,
                    title: 'Model yoqilsinmi?',
                    message: _model(candidate),
                    action: 'Faollashtirish',
                  );
                  if (sure && context.mounted) {
                    await post('activate', 'Model yoqildi');
                  }
                },
              ),
            ],
          ),
        ],
        if (candidate != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.colors.danger),
            onPressed: () => adminAction(
              context,
              ref,
              (api) => api.delete('/admin/ai/candidate'),
            ),
            child: const Text('Nomzodni bekor qilish'),
          ),
      ],
    );
  }
}

class _PriceForm extends ConsumerStatefulWidget {
  const _PriceForm();

  @override
  ConsumerState<_PriceForm> createState() => _PriceFormState();
}

class _PriceFormState extends ConsumerState<_PriceForm> {
  final _input = TextEditingController();
  final _output = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    _output.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final input = parseNumber(_input.text);
    final output = parseNumber(_output.text);
    bool valid(double? n) => n != null && n >= 0 && n <= 1000;
    if (!valid(input) || !valid(output)) {
      setState(() => _error = 'Ikkala narx ham 0 dan 1000 gacha');
      return;
    }
    setState(() => _error = null);
    await adminAction(
      context,
      ref,
      (api) => api.put('/admin/ai/prices', {
        'inputPerMillion': input,
        'outputPerMillion': output,
      }),
      done: 'Narx saqlandi',
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Text('USD, 1 million token uchun', style: context.muted),
      for (final (label, controller) in [
        ('Kirish narxi', _input),
        ('Chiqish narxi', _output),
      ])
        TextField(
          key: ValueKey(label),
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
        ),
      if (_error != null) ErrorText(_error!),
      ActionButton(label: 'Narxni saqlash', action: _save, secondary: true),
    ],
  );
}

class _ModelPicker extends ConsumerStatefulWidget {
  const _ModelPicker();

  @override
  ConsumerState<_ModelPicker> createState() => _ModelPickerState();
}

class _ModelPickerState extends ConsumerState<_ModelPicker> {
  final _query = TextEditingController();
  Timer? _debounce;
  String _provider = _providers.first;
  final _models = <String>[];
  int _page = 0;
  bool _more = false;
  bool _loading = false;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    final request = ++_request;
    final page = reset ? 0 : _page + 1;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) _models.clear();
    });
    try {
      final data = await ref
          .read(apiClientProvider)
          .get(
            '/admin/ai/providers/$_provider/models'
            '?query=${Uri.encodeQueryComponent(_query.text.trim())}&page=$page',
          );
      if (!mounted || request != _request) return;
      setState(() {
        _models.addAll((data['models'] as List).cast<String>());
        _page = page;
        _more = page + 1 < (data['totalPages'] as int);
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = errorMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _pick(String model) async {
    final ok = await adminAction(
      context,
      ref,
      (api) => api.put('/admin/ai/candidate', {
        'provider': _provider,
        'model': model,
      }),
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Select<String>(
        label: 'Provayder',
        options: {for (final p in _providers) p: p},
        value: _provider,
        onChanged: (p) {
          _provider = p;
          _load(reset: true);
        },
      ),
      TextField(
        key: const ValueKey('Model qidirish'),
        controller: _query,
        decoration: const InputDecoration(labelText: 'Model qidirish'),
        onChanged: (_) {
          _debounce?.cancel();
          _debounce = Timer(
            const Duration(milliseconds: 500),
            () => _load(reset: true),
          );
        },
      ),
      if (_error != null) ErrorText(_error!),
      for (final model in _models)
        RowTile(title: model, onTap: () => _pick(model)),
      if (_loading)
        const Center(child: CircularProgressIndicator())
      else if (_more)
        TextButton(onPressed: _load, child: const Text("Yana ko'rsatish")),
    ],
  );
}
