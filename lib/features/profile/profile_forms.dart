import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../core/api_client.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import 'profile.dart';

/// Profilning bitta ko'rsatkichini o'zgartirish uchun pastki varaqlar.
Future<void> editChoice(
  BuildContext context, {
  required String title,
  required String field,
  required Map<String, String> options,
  required String? value,
  Map<String, String> hints = const {},
}) => showSheet<void>(
  context,
  title: title,
  child: _ChoiceForm(
    field: field,
    options: options,
    value: value,
    hints: hints,
  ),
);

Future<void> editNumber(
  BuildContext context, {
  required String title,
  required String field,
  required num? value,
  required double min,
  required double max,
  required double start,
  required String unit,
  double step = 1,
  bool whole = true,
  bool askWeightKind = false,
}) => showSheet<void>(
  context,
  title: title,
  child: _NumberForm(
    title: title,
    field: field,
    value: value,
    min: min,
    max: max,
    start: start,
    unit: unit,
    step: step,
    whole: whole,
    askWeightKind: askWeightKind,
  ),
);

Future<void> saveProfile(WidgetRef ref, Map<String, Object> patch) async {
  final api = ref.read(apiClientProvider);
  final revision = ref.read(revisionProvider.notifier);
  await api.patch('/me/profile', patch);
  revision.bump();
}

class _ChoiceForm extends ConsumerWidget {
  const _ChoiceForm({
    required this.field,
    required this.options,
    required this.value,
    required this.hints,
  });

  final String field;
  final Map<String, String> options;
  final String? value;
  final Map<String, String> hints;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      for (final entry in options.entries)
        RowTile(
          title: entry.value,
          subtitle: hints[entry.key],
          chevron: false,
          leading: Icon(
            entry.key == value
                ? AppIcons.radioButtonChecked
                : AppIcons.radioButtonOff,
          ),
          onTap: () async {
            final ok = await runSafely(
              context,
              () => saveProfile(ref, {field: entry.key}),
            );
            if (ok && context.mounted) Navigator.pop(context);
          },
        ),
    ],
  );
}

class _NumberForm extends ConsumerStatefulWidget {
  const _NumberForm({
    required this.title,
    required this.field,
    required this.value,
    required this.min,
    required this.max,
    required this.start,
    required this.unit,
    required this.step,
    required this.whole,
    required this.askWeightKind,
  });

  final String title, field, unit;
  final num? value;
  final double min, max, start, step;
  final bool whole, askWeightKind;

  @override
  ConsumerState<_NumberForm> createState() => _NumberFormState();
}

class _NumberFormState extends ConsumerState<_NumberForm> {
  late final _text = TextEditingController(
    text: widget.value == null
        ? ''
        : formatNumber(widget.value!).replaceAll('\u00A0', ''),
  );
  String? _error;

  /// Vazn o'zgarganda: yangi o'lchovmi yoki xatoni tuzatishmi.
  bool _newMeasure = true;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = parseNumber(_text.text);
    if (n == null ||
        n < widget.min ||
        n > widget.max ||
        (widget.whole && n != n.roundToDouble())) {
      setState(
        () => _error =
            '${formatNumber(widget.min)} dan ${formatNumber(widget.max)} gacha son kiriting',
      );
      return;
    }
    setState(() => _busy = true);
    final ok = await runSafely(
      context,
      () => saveProfile(ref, {
        widget.field: widget.whole ? n.round() : n,
        if (widget.askWeightKind) 'weightIsNew': _newMeasure,
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      NumberStepper(
        label: widget.title,
        controller: _text,
        step: widget.step,
        min: widget.min,
        max: widget.max,
        start: widget.start,
        suffix: widget.unit,
        error: _error,
      ),
      if (widget.askWeightKind)
        Select<bool>(
          label: "Nega o'zgardi?",
          options: const {true: "Yangi o'lchov", false: 'Xato yozgan edim'},
          value: _newMeasure,
          onChanged: (v) => setState(() => _newMeasure = v),
        ),
      PrimaryButton(label: 'Saqlash', busy: _busy, onPressed: _save),
    ],
  );
}

/// Kunlik norma: avtomatik hisob yoki o'zi belgilagan son.
class TargetForm extends ConsumerStatefulWidget {
  const TargetForm({super.key, required this.profile});

  final Profile profile;

  @override
  ConsumerState<TargetForm> createState() => _TargetFormState();
}

class _TargetFormState extends ConsumerState<TargetForm> {
  late bool _manual = widget.profile.targetManual;
  late final _text = TextEditingController(
    text: widget.profile.target?.toString() ?? '',
  );
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = parseNumber(_text.text)?.round();
    if (_manual && (n == null || n < 800 || n > 6000)) {
      setState(() => _error = '800 dan 6000 gacha son kiriting');
      return;
    }
    setState(() => _busy = true);
    final ok = await runSafely(
      context,
      () => saveProfile(
        ref,
        _manual ? {'manualTarget': n!} : {'autoTarget': true},
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      Select<bool>(
        label: 'Hisoblash usuli',
        options: const {false: 'Avtomatik', true: "O'zim belgilayman"},
        value: _manual,
        onChanged: (v) => setState(() => _manual = v),
      ),
      if (_manual)
        NumberStepper(
          label: 'Kunlik norma',
          controller: _text,
          step: 50,
          min: 800,
          max: 6000,
          start: 2000,
          suffix: 'kcal',
          error: _error,
        )
      else
        Text(
          "Norma yosh, bo'y, vazn, faollik va maqsaddan hisoblanadi.",
          style: context.muted,
        ),
      PrimaryButton(label: 'Saqlash', busy: _busy, onPressed: _save),
    ],
  );
}
