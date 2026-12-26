import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import 'profile.dart';

typedef _Number = ({
  String field,
  String title,
  String unit,
  double min,
  double max,
  double start,
  double step,
  bool whole,
});

const _numbers = <int, _Number>{
  1: (
    field: 'age',
    title: 'Yoshingiz nechada?',
    unit: 'yosh',
    min: 5,
    max: 100,
    start: 25,
    step: 1,
    whole: true,
  ),
  2: (
    field: 'heightCm',
    title: "Bo'yingiz qancha?",
    unit: 'sm',
    min: 100,
    max: 250,
    start: 170,
    step: 1,
    whole: true,
  ),
  3: (
    field: 'weightKg',
    title: 'Hozirgi vazningiz?',
    unit: 'kg',
    min: 25,
    max: 300,
    start: 70,
    step: .5,
    whole: false,
  ),
};

/// Birinchi kirish: bir ekranda bitta savol, oxirida kunlik norma.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, required this.profile});

  final Profile profile;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _count = 6;

  int _step = 0;
  bool _busy = false;
  String? _error;
  late final Map<String, Object?> _answers = {
    'sex': widget.profile.sex,
    'age': widget.profile.age,
    'heightCm': widget.profile.heightCm,
    'weightKg': widget.profile.weightKg,
    'activity': widget.profile.activity,
    'goal': widget.profile.goal,
  };
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _open(int step) {
    final number = _numbers[step];
    if (number != null) {
      final value = _answers[number.field] as num?;
      _text.text = value == null ? '' : formatNumber(value);
    }
    setState(() {
      _step = step;
      _error = null;
    });
  }

  void _nextNumber(_Number q) {
    final n = parseNumber(_text.text);
    if (n == null ||
        n < q.min ||
        n > q.max ||
        (q.whole && n != n.roundToDouble())) {
      setState(
        () => _error =
            '${formatNumber(q.min)} dan ${formatNumber(q.max)} gacha son kiriting',
      );
      return;
    }
    _answers[q.field] = q.whole ? n.round() : n;
    FocusScope.of(context).unfocus();
    _open(_step + 1);
  }

  Future<void> _choose(String field, String value) async {
    setState(() => _answers[field] = value);
    if (_step < _count - 1) return _open(_step + 1);
    await _finish();
  }

  Future<void> _finish() async {
    setState(() => _busy = true);
    final api = ref.read(apiClientProvider);
    final revision = ref.read(revisionProvider.notifier);
    await runSafely(context, () async {
      String? zone;
      try {
        zone = (await FlutterTimezone.getLocalTimezone()).identifier;
      } catch (_) {
        // Vaqt mintaqasi aniqlanmasa server standartini ishlatadi
      }
      final data = await api.patch('/me/profile', {
        for (final e in _answers.entries) e.key: ?e.value,
        if (!widget.profile.onboarded) 'timezone': ?zone,
      });
      revision.bump();
      if (!mounted) return;
      final target = Profile.fromJson(data).target;
      context.toast(
        target == null
            ? 'Saqlandi'
            : 'Kunlik normangiz: ${formatKcal(target)} kcal',
      );
      Navigator.pop(context);
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final number = _numbers[_step];
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _open(_step - 1);
      },
      child: AppPage(
        title: "O'zingiz haqingizda",
        subtitle: '${_step + 1}-savol, jami $_count ta',
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            if (number != null)
              PrimaryButton(
                label: 'Davom etish',
                onPressed: () => _nextNumber(number),
              ),
            if (_step == 0)
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Keyinroq'),
              ),
          ],
        ),
        children: [
          LinearProgressIndicator(
            value: (_step + 1) / _count,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            color: AppColors.accent,
            backgroundColor: context.colors.tile,
          ),
          const SizedBox(height: 32),
          if (number != null) ...[
            Text(number.title, style: context.text.titleLarge),
            const SizedBox(height: 20),
            NumberStepper(
              label: number.unit,
              controller: _text,
              step: number.step,
              min: number.min,
              max: number.max,
              start: number.start,
              error: _error,
            ),
          ] else if (_step == 0)
            ..._choices('Jinsingiz?', 'sex', sexLabels)
          else if (_step == 4)
            ..._choices(
              'Qanchalik harakat qilasiz?',
              'activity',
              activityLabels,
              activityHints,
            )
          else
            ..._choices('Maqsadingiz?', 'goal', goalLabels),
          if (_busy) ...[
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }

  List<Widget> _choices(
    String title,
    String field,
    Map<String, String> options, [
    Map<String, String> hints = const {},
  ]) => [
    Text(title, style: context.text.titleLarge),
    const SizedBox(height: 16),
    for (final entry in options.entries)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: RowTile(
          title: entry.value,
          subtitle: hints[entry.key],
          chevron: true,
          onTap: _busy ? null : () => _choose(field, entry.key),
        ),
      ),
  ];
}
