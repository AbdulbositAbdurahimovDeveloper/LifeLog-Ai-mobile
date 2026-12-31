import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../core/api_error.dart';
import '../../core/data.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import 'meal.dart';
import 'meal_editor.dart';
import 'pick_photos.dart';

/// Ovqat qo'shish: rasm yoki matn, AI tahlili, savollar, tekshirish, "Yedim".
class MealFlowScreen extends ConsumerStatefulWidget {
  const MealFlowScreen({
    super.key,
    this.photos = const [],
    this.text = '',
    this.maxPhotos = 1,
  });

  final List<XFile> photos;
  final String text;

  /// Tarifga qarab nechta rasm yuborish mumkin.
  final int maxPhotos;

  @override
  ConsumerState<MealFlowScreen> createState() => _MealFlowScreenState();
}

class _MealFlowScreenState extends ConsumerState<MealFlowScreen> {
  late final _photos = [...widget.photos];
  late final _text = TextEditingController(text: widget.text);
  final _answer = TextEditingController();

  /// Tekshirilayotgan qoralamalar: birinchisi ekranda.
  List<Meal> _drafts = [];
  int _total = 0;
  bool _analyzing = false;
  bool _busy = false;
  String? _error;

  MealsApi get _api => ref.read(mealsApiProvider);

  @override
  void dispose() {
    _text.dispose();
    _answer.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    final text = _text.text.trim();
    if (text.isEmpty && _photos.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _analyzing = true;
      _error = null;
    });
    try {
      final meals = _photos.isEmpty
          ? await _api.fromText(text)
          : await _api.fromPhotos([for (final p in _photos) p.path], text);
      if (!mounted) return;
      setState(() {
        _drafts = meals;
        _total = meals.length;
      });
      if (meals.isEmpty) _error = "Bu ovqatga o'xshamaydi.";
    } catch (e) {
      _error = errorMessage(e);
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  /// Joriy qoralama ustida amal. `false`: bajarilmadi.
  Future<bool> _run(Future<Meal> Function(MealsApi) action) async {
    if (_busy || _drafts.isEmpty) return false;
    final id = _drafts.first.id;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final meal = await action(_api);
      if (mounted) setState(() => _drafts = [meal, ..._drafts.skip(1)]);
      _answer.clear();
      return true;
    } catch (e) {
      _error = errorMessage(e);
      // Muddati o'tgan yoki boshqa qurilmada yakunlangan qoralama
      if (e is ApiError && e.code == 'MEAL_NOT_ACTIVE') await _drop(id);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _drop(int id) async {
    final fresh = await _api
        .get(id)
        .then<Meal?>((m) => m)
        .catchError((_) => null);
    if (!mounted) return;
    setState(() {
      _drafts = [
        if (fresh?.status == 'DRAFT') fresh!,
        ..._drafts.where((d) => d.id != id),
      ];
    });
  }

  /// "Yedim" yoki "Bekor qilish": keyingi qoralamaga o'tadi yoki yopiladi.
  Future<void> _finish({required bool save}) async {
    if (_busy || _drafts.isEmpty) return;
    final id = _drafts.first.id;
    final revision = ref.read(revisionProvider.notifier);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      save ? await _api.confirm(id) : await _api.cancel(id);
      revision.bump();
      if (save) HapticFeedback.mediumImpact();
      if (!mounted) return;
      if (_drafts.length == 1) {
        if (save) context.toast('Saqlandi');
        Navigator.pop(context);
        return;
      }
      setState(() => _drafts = _drafts.sublist(1));
    } catch (e) {
      _error = errorMessage(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addPhoto() async {
    final picked = await pickPhotos(
      context,
      ImageSource.gallery,
      widget.maxPhotos - _photos.length,
    );
    if (mounted) setState(() => _photos.addAll(picked));
  }

  Future<void> _leave() async {
    final leave = await confirmDialog(
      context,
      title: 'Chiqilsinmi?',
      message: 'Ovqat hali saqlanmadi.',
      action: 'Chiqish',
      danger: true,
    );
    if (leave && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final meal = _drafts.firstOrNull;
    final question = meal?.question;
    return PopScope(
      canPop: !_analyzing && meal == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: AppPage(
        title: _analyzing
            ? 'Tahlil qilinmoqda'
            : meal == null
            ? "Ovqat qo'shish"
            : question != null
            ? 'Aniqlashtirish'
            : 'Tekshiring',
        subtitle: _total > 1 && meal != null
            ? '${_total - _drafts.length + 1}-ovqat, jami $_total ta'
            : null,
        bottom: _bottom(meal),
        children: [
          if (_error != null) ...[
            ErrorText(_error!),
            const SizedBox(height: 12),
          ],
          if (_analyzing)
            const _Analyzing()
          else if (meal == null)
            ..._input(context)
          else if (question != null)
            ..._question(context, meal, question)
          else
            MealEditor(meal: meal, busy: _busy, run: _run),
        ],
      ),
    );
  }

  Widget? _bottom(Meal? meal) {
    if (_analyzing) return null;
    if (meal == null) {
      return ListenableBuilder(
        listenable: _text,
        builder: (context, _) => PrimaryButton(
          label: 'Tahlil qilish',
          onPressed: _text.text.trim().isEmpty && _photos.isEmpty
              ? null
              : _analyze,
        ),
      );
    }
    if (meal.question != null) return null;
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: _busy ? null : () => _finish(save: false),
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Bekor qilish'),
            ),
          ),
        ),
        Expanded(
          child: PrimaryButton(
            label: 'Yedim',
            busy: _busy,
            onPressed: () => _finish(save: true),
          ),
        ),
      ],
    );
  }

  List<Widget> _input(BuildContext context) => [
    if (_photos.isNotEmpty) ...[
      SizedBox(
        height: 220,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final photo in _photos)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.file(
                        File(photo.path),
                        height: 220,
                        width: _photos.length == 1 ? 300 : 190,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => SizedBox(
                          width: 190,
                          child: Icon(AppIcons.imageNotSupportedOutlined),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: IconButton.filled(
                        tooltip: 'Rasmni olib tashlash',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => setState(() => _photos.remove(photo)),
                        icon: Icon(AppIcons.close),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
    ],
    if (_photos.length < widget.maxPhotos) ...[
      OutlinedButton.icon(
        onPressed: _addPhoto,
        icon: Icon(AppIcons.addPhotoAlternateOutlined),
        label: const Text("Rasm qo'shish"),
      ),
      const SizedBox(height: 14),
    ],
    TextField(
      key: const ValueKey('Ovqat matni'),
      controller: _text,
      autofocus: _photos.isEmpty && widget.text.isEmpty,
      maxLength: 1000,
      minLines: 3,
      maxLines: 6,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: _photos.isEmpty ? 'Nima yedingiz?' : 'Izoh (ixtiyoriy)',
        hintText: _photos.isEmpty
            ? 'Masalan: 2 ta olma va choy'
            : 'Masalan: tushlik, 2 ta kotlet',
        alignLabelWithHint: true,
        enabledBorder: _box(context.colors.border),
        focusedBorder: _box(AppColors.accent, 2),
      ),
    ),
  ];

  static OutlineInputBorder _box(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: color, width: width),
      );

  List<Widget> _question(BuildContext context, Meal meal, Question q) {
    final item = q.itemIndex < meal.items.length
        ? meal.items[q.itemIndex]
        : null;
    final free = q.type == 'TEXT' || q.type == 'GRAMS';
    void sendText() {
      final text = _answer.text.trim();
      if (text.isNotEmpty) {
        _run((api) => api.answer(meal.id, q.key, text: text));
      }
    }

    return [
      GlassCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            if (item != null) Text(item.name, style: context.text.titleLarge),
            Text(q.text, style: context.text.bodyLarge),
            if (q.type != 'TEXT')
              for (var i = 0; i < q.options.length; i++)
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(
                          (api) => api.answer(meal.id, q.key, option: i),
                        ),
                  child: Text(q.label(i)),
                ),
            if (free) ...[
              TextField(
                key: const ValueKey('Javob'),
                controller: _answer,
                keyboardType: q.type == 'GRAMS'
                    ? TextInputType.number
                    : TextInputType.text,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => sendText(),
                decoration: InputDecoration(
                  labelText: q.type == 'GRAMS' ? 'Boshqa gramm' : 'Javobingiz',
                  suffixIcon: IconButton(
                    tooltip: 'Yuborish',
                    onPressed: _busy ? null : sendText,
                    icon: Icon(AppIcons.send),
                  ),
                ),
              ),
            ],
            if (_busy)
              const LinearProgressIndicator(semanticsLabel: 'Yuborilmoqda'),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run((api) => api.skip(meal.id, q.key)),
              child: const Text("O'tkazib yuborish"),
            ),
          ],
        ),
      ),
    ];
  }
}

class _Analyzing extends StatelessWidget {
  const _Analyzing();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 72),
    child: Column(
      spacing: 20,
      children: [
        const SizedBox.square(
          dimension: 72,
          child: CircularProgressIndicator(strokeWidth: 6),
        ),
        Text('AI taomni aniqlayapti', style: context.text.titleLarge),
        Text(
          'Odatda 10-30 soniya davom etadi.',
          textAlign: TextAlign.center,
          style: context.muted,
        ),
      ],
    ),
  );
}
