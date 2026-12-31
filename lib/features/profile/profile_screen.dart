import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/platform.dart';
import '../../app/theme.dart';
import '../../app/theme_mode.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/glass.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../admin/admin_screen.dart';
import '../auth/auth_controller.dart';
import '../update/update.dart';
import '../update/update_page.dart';
import 'onboarding_screen.dart';
import 'profile.dart';
import 'profile_forms.dart';
import 'security_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final leave = await confirmDialog(
      context,
      title: 'Hisobdan chiqasizmi?',
      message: "Ma'lumotlaringiz saqlanib qoladi.",
      action: 'Chiqish',
      danger: true,
    );
    if (leave) await ref.read(authProvider.notifier).logout();
  }

  void _open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(authProvider).value;
    if (me == null) return const SizedBox.shrink();
    final name = (me.firstName ?? '').isEmpty ? 'Foydalanuvchi' : me.firstName!;
    final limits = ref.watch(limitsProvider).value;
    final update = ref.watch(updateProvider);

    return AppPage(
      title: 'Profil',
      onRefresh: () async {
        ref.read(revisionProvider.notifier).bump();
        try {
          await ref.read(profileProvider.future);
        } catch (_) {
          // Xato ekranda ko'rsatiladi
        }
      },
      children: [
        GlassCard(
          child: Row(
            spacing: 14,
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.onAccent,
                child: Text(
                  name.characters.first.toUpperCase(),
                  style: context.text.titleLarge!.copyWith(
                    color: AppColors.onAccent,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: context.text.titleMedium),
                    Text(
                      me.email ?? 'Telegram orqali kirgan',
                      style: context.muted,
                    ),
                  ],
                ),
              ),
              if (me.plan != null) Chip(label: Text(me.plan!)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (me.isAdmin) ...[
          RowTile(
            leading: Icon(AppIcons.adminPanelSettingsOutlined),
            title: 'Admin panel',
            subtitle: "Foydalanuvchilar, statistika, AI model, e'lon",
            onTap: () => _open(context, const AdminScreen()),
          ),
          const SizedBox(height: 12),
        ],
        Loaded<Profile>(
          value: ref.watch(profileProvider),
          builder: (p) => _Body(profile: p),
        ),
        const SizedBox(height: 12),
        if (limits != null) ...[
          Section(
            title: 'Bugungi AI limiti',
            children: [
              LinearProgressIndicator(
                value: limits.daily > 0
                    ? (limits.used / limits.daily).clamp(0.0, 1.0).toDouble()
                    : 1,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                color: limits.used >= limits.daily
                    ? context.colors.danger
                    : AppColors.accent,
                backgroundColor: context.colors.tile,
              ),
              Text(
                '${formatKcal(limits.used)} / ${formatKcal(limits.daily)} token',
                style: context.muted,
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Section(
          title: 'Mavzu',
          children: [
            Select<ThemeMode>(
              options: const {
                ThemeMode.system: 'Tizim',
                ThemeMode.light: "Yorug'",
                ThemeMode.dark: "Qorong'i",
              },
              value: ref.watch(themeModeProvider),
              onChanged: ref.read(themeModeProvider.notifier).set,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (update != null) ...[
          RowTile(
            leading: UpdateBadge(child: Icon(AppIcons.systemUpdate)),
            title: 'Ilovani yangilash',
            subtitle: update.available
                ? '${update.latest} versiyasi chiqdi'
                : "${update.installed}, eng yangisi",
            onTap: () => _open(context, const UpdatePage()),
          ),
          const SizedBox(height: 12),
        ],
        RowTile(
          leading: Icon(AppIcons.lockOutline),
          title: 'Xavfsizlik',
          subtitle: 'Email, parol, qurilmalar',
          onTap: () => _open(context, const SecurityScreen()),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: context.colors.danger),
          onPressed: () => _logout(context, ref),
          icon: Icon(AppIcons.logout),
          label: const Text('Chiqish'),
        ),
      ],
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.profile});

  final Profile profile;

  Future<void> _pickTime(BuildContext context, WidgetRef ref) async {
    final parts = (profile.reminderTime ?? '20:30').split(':');
    final initial = TimeOfDay(
      hour: int.parse(parts[0]),
      minute: int.parse(parts[1]),
    );
    final time = liquidGlass
        ? await showSheet<TimeOfDay>(
            context,
            title: 'Eslatma vaqti',
            child: _TimeForm(initial),
          )
        : await showTimePicker(
            context: context,
            initialTime: initial,
            helpText: 'Eslatma vaqti',
            cancelText: 'Bekor qilish',
            confirmText: 'Tanlash',
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(alwaysUse24HourFormat: true),
              child: child!,
            ),
          );
    if (time == null || !context.mounted) return;
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    await runSafely(
      context,
      () => saveProfile(ref, {'reminderTime': '$hh:$mm'}),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = profile;
    void number(
      String title,
      String field,
      num? value,
      double min,
      double max,
      double start,
      String unit, {
      double step = 1,
      bool whole = true,
      bool askWeightKind = false,
    }) => editNumber(
      context,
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
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Section(
          title: 'Kunlik norma',
          children: [
            Text(
              p.target == null
                  ? 'Hisoblanmagan'
                  : '${formatKcal(p.target!)} kcal',
              style: context.text.headlineLarge,
            ),
            Text(
              p.targetManual
                  ? "O'zingiz belgilagan"
                  : p.target == null
                  ? "Ko'rsatkichlarni to'ldiring"
                  : "Ko'rsatkichlaringizdan hisoblangan",
              style: context.muted,
            ),
            if (p.belowFloor)
              const ErrorText(
                "Norma sog'liq uchun tavsiya etilgan eng kam miqdordan past. Shifokor bilan maslahatlashing.",
              ),
            if (!p.complete)
              PrimaryButton(
                label: 'Normani hisoblash',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => OnboardingScreen(profile: p),
                  ),
                ),
              ),
            OutlinedButton(
              onPressed: () => showSheet<void>(
                context,
                title: 'Kunlik norma',
                child: TargetForm(profile: p),
              ),
              child: const Text("Normani o'zgartirish"),
            ),
          ],
        ),
        Section(
          title: "Ko'rsatkichlar",
          children: [
            RowTile(
              title: 'Maqsad',
              value: goalLabels[p.goal] ?? '—',
              onTap: () => editChoice(
                context,
                title: 'Maqsad',
                field: 'goal',
                options: goalLabels,
                value: p.goal,
              ),
            ),
            RowTile(
              title: 'Vazn',
              value: p.weightKg == null ? '—' : formatKg(p.weightKg!),
              onTap: () => number(
                'Vazn',
                'weightKg',
                p.weightKg,
                25,
                300,
                70,
                'kg',
                step: .1,
                whole: false,
                askWeightKind: p.complete,
              ),
            ),
            RowTile(
              title: "Bo'y",
              value: p.heightCm == null ? '—' : '${p.heightCm} sm',
              onTap: () =>
                  number("Bo'y", 'heightCm', p.heightCm, 100, 250, 170, 'sm'),
            ),
            RowTile(
              title: 'Yosh',
              value: p.age?.toString() ?? '—',
              onTap: () => number('Yosh', 'age', p.age, 5, 100, 25, 'yosh'),
            ),
            RowTile(
              title: 'Jins',
              value: sexLabels[p.sex] ?? '—',
              onTap: () => editChoice(
                context,
                title: 'Jins',
                field: 'sex',
                options: sexLabels,
                value: p.sex,
              ),
            ),
            RowTile(
              title: 'Faollik',
              value: activityLabels[p.activity] ?? '—',
              onTap: () => editChoice(
                context,
                title: 'Faollik',
                field: 'activity',
                options: activityLabels,
                value: p.activity,
                hints: activityHints,
              ),
            ),
          ],
        ),
        Section(
          title: 'Eslatma',
          children: [
            SwitchRow(
              title: 'Kunlik eslatma',
              subtitle: 'Telegram botda keladi',
              value: p.reminderEnabled,
              onChanged: (on) => runSafely(
                context,
                () => saveProfile(ref, {'reminderEnabled': on}),
              ),
            ),
            if (p.reminderEnabled)
              RowTile(
                title: 'Vaqti',
                value: (p.reminderTime ?? '20:30').substring(0, 5),
                onTap: () => _pickTime(context, ref),
              ),
          ],
        ),
      ],
    );
  }
}

class _TimeForm extends StatefulWidget {
  const _TimeForm(this.initial);

  final TimeOfDay initial;

  @override
  State<_TimeForm> createState() => _TimeFormState();
}

class _TimeFormState extends State<_TimeForm> {
  late TimeOfDay _time = widget.initial;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      GlassTimeWheel(initial: widget.initial, onChanged: (t) => _time = t),
      PrimaryButton(
        label: 'Tanlash',
        onPressed: () => Navigator.pop(context, _time),
      ),
    ],
  );
}
