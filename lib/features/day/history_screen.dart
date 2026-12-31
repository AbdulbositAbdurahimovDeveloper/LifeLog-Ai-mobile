import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../core/charts.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../notifications/notification_bell.dart';
import 'day.dart';
import 'macro_row.dart';
import 'meal_list.dart';

/// Hafta grafigi va tanlangan kunning ovqatlari bitta ekranda.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// Ko'rsatilayotgan haftaning oxirgi kuni. `null`: bugun.
  String? _end;
  int? _selected;

  void _show(DateTime? end) => setState(() {
    _end = end == null ? null : isoDate(end);
    _selected = null;
  });

  Future<void> _reload() async {
    ref.read(revisionProvider.notifier).bump();
    try {
      await ref.read(weekProvider(_end).future);
    } catch (_) {
      // Xato ekranda ko'rsatiladi
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(
    actions: const [NotificationBell()],
    title: 'Tarix',
    onRefresh: _reload,
    children: [
      Loaded<List<DaySummary>>(
        value: ref.watch(weekProvider(_end)),
        skeleton: 260,
        builder: _week,
      ),
    ],
  );

  Widget _week(List<DaySummary> days) {
    if (days.isEmpty) return const SizedBox.shrink();
    final selected = (_selected ?? days.length - 1).clamp(0, days.length - 1);
    final day = days[selected];
    final first = days.first.date, last = days.last.date;
    final eaten = days.where((d) => d.kcal > 0).toList();
    final average = eaten.isEmpty
        ? 0
        : eaten.fold<num>(0, (sum, d) => sum + d.kcal) / eaten.length;
    final today = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        GlassCard(
          child: Column(
            spacing: 8,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Oldingi hafta',
                    onPressed: () =>
                        _show(DateTime(first.year, first.month, first.day - 1)),
                    icon: Icon(AppIcons.chevronLeft),
                  ),
                  Expanded(
                    child: Text(
                      '${formatDayMonth(first)} – ${formatDayMonth(last)}',
                      textAlign: TextAlign.center,
                      style: context.text.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Keyingi hafta',
                    onPressed: _end == null
                        ? null
                        : () {
                            final next = DateTime(
                              last.year,
                              last.month,
                              last.day + 7,
                            );
                            _show(next.isBefore(today) ? next : null);
                          },
                    icon: Icon(AppIcons.chevronRight),
                  ),
                ],
              ),
              BarChart(
                values: [for (final d in days) d.kcal],
                labels: [for (final d in days) weekdayShort(d.date)],
                semantics: [
                  for (final d in days)
                    '${formatDate(d.date)}, ${formatKcal(d.kcal)} kcal',
                ],
                selected: selected,
                line: days.last.target,
                onSelect: (i) => setState(() => _selected = i),
              ),
              Text(
                eaten.isEmpty
                    ? "Bu haftada ovqat yozilmagan."
                    : "Kunlik o'rtacha ${formatKcal(average)} kcal",
                style: context.muted,
              ),
            ],
          ),
        ),
        Section(
          title: formatDate(day.date),
          action: Text(
            '${formatKcal(day.kcal)} kcal',
            style: context.text.titleMedium,
          ),
          children: [
            MacroRow(protein: day.protein, fat: day.fat, carbs: day.carbs),
            if (day.meals.isEmpty)
              Text(
                "Bu kunda ovqat yozilmagan.",
                textAlign: TextAlign.center,
                style: context.muted,
              )
            else
              MealList(day.meals),
          ],
        ),
      ],
    );
  }
}
