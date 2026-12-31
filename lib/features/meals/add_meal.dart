import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/platform.dart';
import '../../app/theme.dart';
import '../../core/glass.dart';
import '../../core/ui.dart';
import '../auth/auth_controller.dart';
import '../day/day.dart';
import 'meal_flow_screen.dart';
import 'pick_photos.dart';

/// Tanlangan yo'l (`null`: rasmsiz) va tayyor matn.
typedef _Choice = (ImageSource?, String);

/// "+" tugmasi: kamera, galereya, matn yoki avval yegan ovqatini takrorlash.
Future<void> showAddMeal(BuildContext context, WidgetRef ref) async {
  final choice = await showSheet<_Choice>(
    context,
    title: "Ovqat qo'shish",
    child: const _AddChoices(),
  );
  if (choice == null || !context.mounted) return;
  await _addMeal(context, ref, choice);
}

Future<void> _addMeal(
  BuildContext context,
  WidgetRef ref,
  _Choice choice,
) async {
  // Backend FREE tarifda bitta rasm qabul qiladi
  final plan = ref.read(authProvider).value?.plan;
  final maxPhotos = plan == null || plan == 'FREE' ? 1 : 5;
  final (source, text) = choice;
  var photos = <XFile>[];
  if (source != null) {
    photos = await pickPhotos(context, source, maxPhotos);
    if (photos.isEmpty || !context.mounted) return;
  }
  await Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          MealFlowScreen(photos: photos, text: text, maxPhotos: maxPhotos),
    ),
  );
}

/// Shisha "+": yo'llar varaqda emas, tugmaning o'zidan aylanib chiqadi.
class AddMealButton extends ConsumerWidget {
  const AddMealButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void add(ImageSource? source, [String text = '']) =>
        _addMeal(context, ref, (source, text));
    return GlassFanButton(
      icon: AppIcons.add,
      label: "Ovqat qo'shish",
      items: [
        (
          icon: AppIcons.photoLibraryOutlined,
          label: 'Galereya',
          onPressed: () => add(ImageSource.gallery),
        ),
        (
          icon: AppIcons.photoCameraOutlined,
          label: 'Kamera',
          onPressed: () => add(ImageSource.camera),
        ),
        (
          icon: AppIcons.editOutlined,
          label: 'Yozish',
          onPressed: () => add(null),
        ),
      ],
      above: (context, close) => SingleChildScrollView(
        reverse: true,
        child: _Recent(
          onPick: (title) {
            close();
            add(null, title);
          },
        ),
      ),
    );
  }
}

class _AddChoices extends StatelessWidget {
  const _AddChoices();

  @override
  Widget build(BuildContext context) {
    void pick(ImageSource? source, [String text = '']) =>
        Navigator.pop(context, (source, text));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 10,
          children: [
            _Way(
              icon: AppIcons.photoCameraOutlined,
              label: 'Kamera',
              primary: true,
              onTap: () => pick(ImageSource.camera),
            ),
            _Way(
              icon: AppIcons.photoLibraryOutlined,
              label: 'Galereya',
              onTap: () => pick(ImageSource.gallery),
            ),
            _Way(
              icon: AppIcons.editOutlined,
              label: 'Yozish',
              onTap: () => pick(null),
            ),
          ],
        ),
        _Recent(onPick: (title) => pick(null, title)),
      ],
    );
  }
}

/// Oxirgi 7 kundagi ovqat nomlari: takror yeyiladigani bir bosishda.
class _Recent extends ConsumerWidget {
  const _Recent({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(weekProvider(null)).value ?? const [];
    final recent = <String>{
      for (final day in week.reversed)
        for (final meal in day.meals)
          if ((meal.title ?? '').isNotEmpty) meal.title!,
    }.take(6);
    if (recent.isEmpty) return const SizedBox.shrink();
    // Shisha ko'rinishda varaqda emas, xira fon ustida turadi
    final column = Column(
      crossAxisAlignment: liquidGlass
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text(
          'Yana shuni yedingizmi?',
          style: liquidGlass
              ? context.text.bodyMedium!.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                )
              : context.muted,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: liquidGlass ? WrapAlignment.end : WrapAlignment.start,
          children: [
            for (final title in recent)
              ActionChip(
                label: Text(title),
                backgroundColor: liquidGlass
                    ? Theme.of(context).scaffoldBackgroundColor
                    : null,
                onPressed: () => onPick(title),
              ),
          ],
        ),
      ],
    );
    return Padding(padding: const EdgeInsets.only(top: 14), child: column);
  }
}

class _Way extends StatelessWidget {
  const _Way({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final color = primary ? AppColors.onAccent : context.colors.ink;
    return Expanded(
      child: Material(
        color: primary ? AppColors.accent : context.colors.tile,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Column(
              spacing: 8,
              children: [
                Icon(icon, size: 30, color: color),
                Text(
                  label,
                  style: context.text.bodyMedium!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
