import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/charts.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../notifications/notification_bell.dart';

typedef WeightEntry = ({DateTime date, num kg});

/// Kuniga oxirgi yozuv, eskisidan yangisiga.
final weightProvider = FutureProvider.autoDispose<List<WeightEntry>>((
  ref,
) async {
  ref.watch(revisionProvider);
  final data = await ref.watch(apiClientProvider).get('/weight?days=90');
  final byDay = <String, WeightEntry>{
    for (final e in data as List)
      e['date'] as String: (date: DateTime.parse(e['date']), kg: e['kg']),
  };
  return byDay.values.toList()..sort((a, b) => a.date.compareTo(b.date));
});

class WeightScreen extends ConsumerStatefulWidget {
  const WeightScreen({super.key});

  @override
  ConsumerState<WeightScreen> createState() => _WeightScreenState();
}

class _WeightScreenState extends ConsumerState<WeightScreen> {
  final _kg = TextEditingController();
  String? _error;
  bool _filled = false;
  bool _busy = false;

  @override
  void dispose() {
    _kg.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final kg = parseNumber(_kg.text);
    if (kg == null || kg < 25 || kg > 300) {
      setState(() => _error = "Vazn 25 dan 300 kg gacha bo'lsin");
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    final api = ref.read(apiClientProvider);
    final revision = ref.read(revisionProvider.notifier);
    await runSafely(context, () async {
      final data = await api.post('/weight', json: {'kg': kg});
      revision.bump();
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      final target = data['newTarget'];
      context.toast(
        target == null
            ? 'Saqlandi'
            : 'Saqlandi. Yangi norma: ${formatKcal(target)} kcal',
      );
    });
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _reload() async {
    ref.read(revisionProvider.notifier).bump();
    try {
      await ref.read(weightProvider.future);
    } catch (_) {
      // Xato ekranda ko'rsatiladi
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(
    actions: const [NotificationBell()],
    title: 'Vazn',
    onRefresh: _reload,
    children: [
      Loaded<List<WeightEntry>>(
        value: ref.watch(weightProvider),
        builder: _content,
      ),
    ],
  );

  Widget _content(List<WeightEntry> entries) {
    final last = entries.lastOrNull;
    // Oxirgi vazn tayyor turadi: faqat − / + bilan to'g'rilanadi
    if (!_filled && last != null) {
      _filled = true;
      _kg.text = formatNumber(last.kg);
    }
    final change = last == null ? 0 : last.kg - entries.first.kg;
    final recent = entries.reversed.take(10).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              NumberStepper(
                label: 'Bugungi vazn (kg)',
                controller: _kg,
                step: .1,
                min: 25,
                max: 300,
                start: 70,
                suffix: 'kg',
                error: _error,
              ),
              PrimaryButton(label: 'Saqlash', busy: _busy, onPressed: _save),
            ],
          ),
        ),
        if (last == null)
          GlassCard(
            padding: const EdgeInsets.all(24),
            child: Text(
              "Vazningizni birinchi marta yozing. O'zgarish shu yerda ko'rinadi.",
              textAlign: TextAlign.center,
              style: context.muted,
            ),
          )
        else ...[
          GlassCard(
            child: Column(
              spacing: 10,
              children: [
                Text(formatKg(last.kg), style: context.text.displayLarge),
                if (entries.length > 1) ...[
                  Text(
                    '${formatDayMonth(entries.first.date)}dan beri ${formatSigned(change)} kg',
                    style: context.muted,
                  ),
                  LineChart(values: [for (final e in entries) e.kg]),
                ],
              ],
            ),
          ),
          Section(
            title: "Oxirgi yozuvlar",
            children: [
              for (var i = 0; i < recent.length; i++)
                Row(
                  children: [
                    Expanded(child: Text(formatDate(recent[i].date))),
                    if (entries.length > i + 1)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(
                          formatSigned(
                            recent[i].kg - entries[entries.length - 2 - i].kg,
                          ),
                          style: context.text.bodySmall!.copyWith(
                            color: context.colors.inkMuted,
                          ),
                        ),
                      ),
                    Text(
                      formatKg(recent[i].kg),
                      style: context.text.titleMedium,
                    ),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}
