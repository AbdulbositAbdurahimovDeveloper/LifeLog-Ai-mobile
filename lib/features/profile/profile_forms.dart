import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../core/api_client.dart';
import '../../core/data.dart';
import '../../core/pickers.dart';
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

/// Bitta sonni alohida sahifada surib tanlash.
Future<void> editNumber(
  BuildContext context, {
  required String field,
  required num? value,
  bool askWeightKind = false,
}) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (_) =>
        NumberScreen(field: field, value: value, askWeightKind: askWeightKind),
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

class NumberScreen extends ConsumerStatefulWidget {
  const NumberScreen({
    super.key,
    required this.field,
    required this.value,
    required this.askWeightKind,
  });

  final String field;
  final num? value;
  final bool askWeightKind;

  @override
  ConsumerState<NumberScreen> createState() => _NumberScreenState();
}

class _NumberScreenState extends ConsumerState<NumberScreen> {
  late final _spec = bodyNumbers[widget.field]!;
  late num _value = widget.value ?? _spec.start.round();

  /// Vazn o'zgarganda: yangi o'lchovmi yoki xatoni tuzatishmi.
  bool _newMeasure = true;
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await runSafely(
      context,
      () => saveProfile(ref, {
        widget.field: _value,
        if (widget.askWeightKind) 'weightIsNew': _newMeasure,
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: _spec.label,
    bottom: PrimaryButton(label: 'Saqlash', busy: _busy, onPressed: _save),
    children: [
      const SizedBox(height: 24),
      NumberPicker(
        spec: _spec,
        value: _value,
        onChanged: (v) => setState(() => _value = v),
      ),
      if (widget.askWeightKind) ...[
        const SizedBox(height: 40),
        Select<bool>(
          label: "Nega o'zgardi?",
          options: const {true: "Yangi o'lchov", false: 'Xato yozgan edim'},
          value: _newMeasure,
          onChanged: (v) => setState(() => _newMeasure = v),
        ),
      ],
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
  late num _target = (widget.profile.target ?? targetNumber.start.round())
      .clamp(targetNumber.min.round(), targetNumber.max.round());
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await runSafely(
      context,
      () => saveProfile(
        ref,
        _manual ? {'manualTarget': _target} : {'autoTarget': true},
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
        NumberPicker(
          spec: targetNumber,
          value: _target,
          onChanged: (v) => setState(() => _target = v),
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
