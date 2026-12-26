import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/ui.dart';
import '../auth/auth_controller.dart';
import '../day/day.dart';
import 'meal_flow_screen.dart';
import 'pick_photos.dart';

/// "+" tugmasi: kamera, galereya, matn yoki avval yegan ovqatini takrorlash.
Future<void> showAddMeal(BuildContext context, WidgetRef ref) async {
  // Backend FREE tarifda bitta rasm qabul qiladi
  final plan = ref.read(authProvider).value?.plan;
  final maxPhotos = plan == null || plan == 'FREE' ? 1 : 5;
  final choice = await showSheet<(ImageSource?, String)>(
    context,
    title: "Ovqat qo'shish",
    child: const _AddChoices(),
  );
  if (choice == null || !context.mounted) return;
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

class _AddChoices extends ConsumerWidget {
  const _AddChoices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Oxirgi 7 kundagi ovqat nomlari: takror yeyiladigani bir bosishda
    final week = ref.watch(weekProvider(null)).value ?? const [];
    final recent = <String>{
      for (final day in week.reversed)
        for (final meal in day.meals)
          if ((meal.title ?? '').isNotEmpty) meal.title!,
    }.take(6);
    void pick(ImageSource? source, [String text = '']) =>
        Navigator.pop(context, (source, text));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Row(
          spacing: 10,
          children: [
            _Way(
              icon: Icons.photo_camera_outlined,
              label: 'Kamera',
              primary: true,
              onTap: () => pick(ImageSource.camera),
            ),
            _Way(
              icon: Icons.photo_library_outlined,
              label: 'Galereya',
              onTap: () => pick(ImageSource.gallery),
            ),
            _Way(
              icon: Icons.edit_outlined,
              label: 'Yozish',
              onTap: () => pick(null),
            ),
          ],
        ),
        if (recent.isNotEmpty) ...[
          Text('Yana shuni yedingizmi?', style: context.muted),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final title in recent)
                ActionChip(
                  label: Text(title),
                  onPressed: () => pick(null, title),
                ),
            ],
          ),
        ],
      ],
    );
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
