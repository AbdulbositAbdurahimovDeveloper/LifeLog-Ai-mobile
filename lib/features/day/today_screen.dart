import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../notifications/notification_bell.dart';
import '../auth/auth_controller.dart';
import 'calorie_ring.dart';
import 'day.dart';
import 'macro_row.dart';
import 'meal_list.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key, this.onSetTarget});

  /// Norma hisoblanmagan bo'lsa profilni to'ldirishga olib boradi.
  final VoidCallback? onSetTarget;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  /// Lentadan tanlangan o'tgan kun. `null`: bugun.
  String? _selected;

  Future<void> _reload() async {
    ref.read(revisionProvider.notifier).bump();
    try {
      await ref.read(todayProvider.future);
    } catch (_) {
      // Xato ekranda provider holatidan ko'rsatiladi
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final value = selected == null
        ? ref.watch(todayProvider)
        : ref.watch(dayProvider(selected));
    final week = ref.watch(weekProvider(null)).value ?? const <DaySummary>[];
    final name = ref.watch(authProvider).value?.firstName;
    final date = value.value?.date;

    return AppPage(
      actions: const [NotificationBell()],
      eyebrow: name == null || name.isEmpty ? null : 'Salom, $name',
      title: selected == null
          ? 'Bugun'
          : formatDayMonth(DateTime.parse(selected)),
      subtitle: date == null ? '' : formatDate(date),
      onRefresh: _reload,
      children: [
        if (week.length > 1) ...[
          _WeekStrip(
            days: week,
            selected: selected ?? isoDate(week.last.date),
            onSelect: (day) => setState(
              () => _selected = day == isoDate(week.last.date) ? null : day,
            ),
          ),
          const SizedBox(height: 12),
        ],
        Loaded<DaySummary>(
          value: value,
          skeleton: 270,
          builder: (day) => _Day(
            day: day,
            isToday: selected == null,
            onSetTarget: widget.onSetTarget,
          ),
        ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.isToday, this.onSetTarget});

  final DaySummary day;
  final bool isToday;
  final VoidCallback? onSetTarget;

  @override
  Widget build(BuildContext context) {
    final target = day.target;
    final left = target == null ? 0 : target - day.kcal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        GlassCard(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          child: Column(
            spacing: 16,
            children: [
              CalorieRing(kcal: day.kcal, target: target),
              if (target != null)
                Text(
                  left >= 0
                      ? 'Yana ${formatKcal(left)} kcal mumkin'
                      : 'Normadan ${formatKcal(-left)} kcal oshdi',
                  textAlign: TextAlign.center,
                  style: context.text.titleMedium!.copyWith(
                    color: left >= 0 ? null : context.colors.danger,
                  ),
                )
              else ...[
                Text(
                  'Kunlik norma hali hisoblanmagan.',
                  textAlign: TextAlign.center,
                  style: context.muted,
                ),
                if (onSetTarget != null)
                  OutlinedButton(
                    onPressed: onSetTarget,
                    child: const Text('Normani hisoblash'),
                  ),
              ],
              MacroRow(protein: day.protein, fat: day.fat, carbs: day.carbs),
            ],
          ),
        ),
        if (day.meals.isEmpty)
          GlassCard(
            padding: const EdgeInsets.all(24),
            child: Text(
              isToday
                  ? "Bugun hali ovqat yo'q. Pastdagi + tugmasi bilan qo'shing."
                  : "Bu kunda ovqat yozilmagan.",
              textAlign: TextAlign.center,
              style: context.muted,
            ),
          )
        else
          MealList(day.meals),
      ],
    );
  }
}

/// Oxirgi 7 kun: har birida normaga nisbatan to'lganlik. Bosib kun tanlanadi.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.days,
    required this.selected,
    required this.onSelect,
  });

  final List<DaySummary> days;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      for (final day in days)
        Expanded(child: _cell(context, day, isoDate(day.date) == selected)),
    ],
  );

  Widget _cell(BuildContext context, DaySummary day, bool on) {
    final target = day.target ?? 0;
    final ratio = target > 0 ? (day.kcal / target).clamp(0.0, 1.0) : 0.0;
    final over = target > 0 && day.kcal > target;
    final color = on ? AppColors.onAccent : context.colors.ink;
    return Semantics(
      button: true,
      selected: on,
      label: '${formatDate(day.date)}, ${formatKcal(day.kcal)} kcal',
      excludeSemantics: true,
      child: Material(
        color: on ? AppColors.accent : context.colors.tile,
        shape: tileShape,
        child: InkWell(
          customBorder: tileShape,
          onTap: () {
            HapticFeedback.selectionClick();
            onSelect(isoDate(day.date));
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Column(
              spacing: 4,
              children: [
                FittedBox(
                  child: Text(
                    weekdayShort(day.date),
                    style: context.text.labelSmall!.copyWith(color: color),
                  ),
                ),
                FittedBox(
                  child: Text(
                    '${day.date.day}',
                    style: context.text.titleMedium!.copyWith(color: color),
                  ),
                ),
                LinearProgressIndicator(
                  value: ratio.toDouble(),
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                  color: over
                      ? context.colors.danger
                      : on
                      ? AppColors.onAccent
                      : AppColors.accent,
                  backgroundColor: color.withValues(alpha: .15),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
