import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/api_error.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';
import 'calorie_ring.dart';
import 'day.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key, required this.me});

  final Me me;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  // Ovqat bot yoki saytda ham qo'shiladi: ilovaga qaytilganda yangilanadi
  late final _lifecycle = AppLifecycleListener(
    onResume: () => ref.invalidate(todayProvider),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      ref.invalidate(todayProvider);
      await ref.read(todayProvider.future);
    } catch (_) {
      // Xato ekranda todayProvider holatidan ko'rsatiladi
    }
  }

  Future<void> _confirmLogout() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hisobdan chiqasizmi?'),
        content: const Text("Ma'lumotlaringiz saqlanib qoladi."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Bekor qilish'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: context.colors.danger),
            child: const Text('Chiqish'),
          ),
        ],
      ),
    );
    if (leave ?? false) await ref.read(authProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final day = today.value;
    final error = today.isLoading ? null : today.error;

    return AppBackground(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _reload,
          color: AppColors.onAccent,
          backgroundColor: AppColors.accent,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _header(context, day),
                  const SizedBox(height: 16),
                  if (error != null) ...[
                    _ErrorCard(message: errorMessage(error), onRetry: _reload),
                    const SizedBox(height: 12),
                  ],
                  if (day != null)
                    ..._content(context, day)
                  else if (error == null)
                    const _Skeleton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, DaySummary? day) {
    final muted = context.text.bodyMedium!.copyWith(
      color: context.colors.inkMuted,
    );
    final name = widget.me.firstName;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              if (name != null && name.isNotEmpty)
                Text(
                  'Salom, $name',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
              Semantics(
                header: true,
                child: Text('Bugun', style: context.text.headlineLarge),
              ),
              Text(day == null ? '' : formatDate(day.date), style: muted),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Chiqish',
          onPressed: _confirmLogout,
          icon: Icon(Icons.logout, color: context.colors.link),
        ),
      ],
    );
  }

  List<Widget> _content(BuildContext context, DaySummary day) => [
    GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: Column(
        children: [
          CalorieRing(kcal: day.kcal, target: day.target),
          if (day.target == null) ...[
            const SizedBox(height: 12),
            Text(
              "Kunlik norma hisoblanmagan. Saytda Profil bo'limini to'ldiring.",
              textAlign: TextAlign.center,
              style: context.text.bodySmall!.copyWith(
                color: context.colors.inkMuted,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            spacing: 6,
            children: [
              _Macro('Oqsil', day.protein),
              _Macro("Yog'", day.fat),
              _Macro('Uglevod', day.carbs),
            ],
          ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    if (day.meals.isEmpty)
      GlassCard(
        padding: const EdgeInsets.all(24),
        child: Text(
          "Bugun hali ovqat yo'q. Telegram bot yoki saytda qo'shsangiz, shu yerda ko'rinadi.",
          textAlign: TextAlign.center,
          style: context.text.bodyMedium!.copyWith(
            color: context.colors.inkMuted,
          ),
        ),
      ),
    for (final meal in day.meals)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _MealTile(meal),
      ),
  ];
}

class _Macro extends StatelessWidget {
  const _Macro(this.label, this.grams);

  final String label;
  final num grams;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: context.colors.tile,
        borderRadius: BorderRadius.circular(11),
      ),
      child: MergeSemantics(
        child: Column(
          children: [
            Text(
              formatGrams(grams),
              style: context.text.bodyMedium!.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              label,
              style: context.text.labelSmall!.copyWith(
                color: context.colors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MealTile extends StatelessWidget {
  const _MealTile(this.meal);

  final MealRow meal;

  @override
  Widget build(BuildContext context) {
    final title = meal.title;
    final named = title != null && title.isNotEmpty;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: MergeSemantics(
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  if (named)
                    Text(
                      meal.type,
                      style: context.text.bodyMedium!.copyWith(
                        color: context.colors.inkMuted,
                      ),
                    ),
                  Text(
                    named ? title : meal.type,
                    style: context.text.titleMedium,
                  ),
                ],
              ),
            ),
            Text(
              '${formatKcal(meal.kcal)} kcal',
              style: context.text.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => GlassCard(
    child: Column(
      spacing: 12,
      children: [
        ErrorText(message),
        OutlinedButton(onPressed: onRetry, child: const Text('Qayta urinish')),
      ],
    ),
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Yuklanmoqda',
    child: const Column(
      spacing: 12,
      children: [
        GlassCard(child: SizedBox(height: 270)),
        GlassCard(child: SizedBox(height: 40)),
      ],
    ),
  );
}
