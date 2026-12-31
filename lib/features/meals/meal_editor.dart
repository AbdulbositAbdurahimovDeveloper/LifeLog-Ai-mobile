import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../day/macro_row.dart';
import 'meal.dart';

/// Ovqat ustida bitta amal: server yangilangan ovqatni qaytaradi.
/// Ekran uni bajaradi (kutish, xato, ro'yxatlarni yangilash o'sha yerda).
typedef MealAction = Future<bool> Function(Future<Meal> Function(MealsApi api));

/// Ovqat turi, taomlar va jami. Qoralama ham, saqlangan ovqat ham shuni ishlatadi.
class MealEditor extends ConsumerWidget {
  const MealEditor({
    super.key,
    required this.meal,
    required this.busy,
    required this.run,
  });

  final Meal meal;
  final bool busy;
  final MealAction run;

  Future<void> _edit(BuildContext context, MealItem item) => showSheet<void>(
    context,
    title: 'Taomni tahrirlash',
    child: _ItemForm(
      item: item,
      canRemove: meal.items.length > 1,
      run: run,
      mealId: meal.id,
    ),
  );

  Future<void> _add(BuildContext context) => showSheet<void>(
    context,
    title: "Taom qo'shish",
    child: _AddForm(mealId: meal.id, run: run),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Select<String>(
        label: 'Ovqat turi',
        options: mealTypes,
        value: meal.type,
        onChanged: busy
            ? null
            : (type) {
                if (type != meal.type) run((api) => api.setType(meal.id, type));
              },
      ),
      GlassCard(
        child: Column(
          spacing: 12,
          children: [
            Text(
              '${formatKcal(meal.kcal)} kcal',
              style: context.text.displayLarge,
            ),
            MacroRow(protein: meal.protein, fat: meal.fat, carbs: meal.carbs),
          ],
        ),
      ),
      for (final item in meal.items)
        RowTile(
          title: item.name,
          subtitle: '${formatGrams(item.grams)} · tahrirlash uchun bosing',
          value: '${formatKcal(item.kcal)} kcal',
          onTap: busy ? null : () => _edit(context, item),
          chevron: true,
        ),
      OutlinedButton.icon(
        onPressed: busy ? null : () => _add(context),
        icon: Icon(AppIcons.add),
        label: const Text("Taom qo'shish"),
      ),
      if (busy)
        LinearProgressIndicator(
          color: AppColors.accent,
          backgroundColor: context.colors.tile,
          semanticsLabel: 'Saqlanmoqda',
        ),
    ],
  );
}

class _ItemForm extends StatefulWidget {
  const _ItemForm({
    required this.item,
    required this.canRemove,
    required this.run,
    required this.mealId,
  });

  final MealItem item;
  final bool canRemove;
  final MealAction run;
  final int mealId;

  @override
  State<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<_ItemForm> {
  late final _name = TextEditingController(text: widget.item.name);
  late final _grams = TextEditingController(
    text: formatNumber(widget.item.grams).replaceAll('\u00A0', ''),
  );
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _grams.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final grams = parseNumber(_grams.text);
    if (grams == null || grams < 1 || grams > 5000) {
      setState(() => _error = "Gramm 1 dan 5000 gacha bo'lsin");
      return;
    }
    final newName = name.isEmpty || name == widget.item.name ? null : name;
    final newGrams = grams == widget.item.grams ? null : grams;
    Navigator.pop(context);
    final id = widget.mealId;
    final position = widget.item.position;
    if (newName != null) {
      // Avval nom (server gramm va kaloriyani qayta hisoblashi mumkin)
      final ok = await widget.run(
        (api) => api.updateItem(id, position, name: newName),
      );
      if (!ok) return;
    }
    if (newGrams != null) {
      await widget.run((api) => api.updateItem(id, position, grams: newGrams));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      TextField(
        key: const ValueKey('Taom nomi'),
        controller: _name,
        maxLength: 100,
        decoration: const InputDecoration(
          labelText: 'Taom nomi',
          counterText: '',
        ),
      ),
      NumberStepper(
        label: 'Gramm',
        controller: _grams,
        step: 10,
        min: 1,
        max: 5000,
        start: 100,
        suffix: 'g',
        error: _error,
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final g in const [50, 100, 150, 200, 300])
            ActionChip(
              label: Text('$g g'),
              onPressed: () => _grams.text = '$g',
            ),
        ],
      ),
      PrimaryButton(label: 'Saqlash', onPressed: _save),
      if (widget.canRemove)
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: context.colors.danger),
          onPressed: () {
            Navigator.pop(context);
            widget.run(
              (api) => api.removeItem(widget.mealId, widget.item.position),
            );
          },
          icon: Icon(AppIcons.deleteOutline),
          label: const Text("Taomni o'chirish"),
        ),
    ],
  );
}

class _AddForm extends StatefulWidget {
  const _AddForm({required this.mealId, required this.run});

  final int mealId;
  final MealAction run;

  @override
  State<_AddForm> createState() => _AddFormState();
}

class _AddFormState extends State<_AddForm> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    Navigator.pop(context);
    widget.run((api) => api.addItem(widget.mealId, text));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      TextField(
        key: const ValueKey('Yana nima yedingiz?'),
        controller: _text,
        autofocus: true,
        maxLength: 500,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _send(),
        decoration: const InputDecoration(
          labelText: 'Yana nima yedingiz?',
          hintText: 'yana bir banan',
          counterText: '',
        ),
      ),
      PrimaryButton(label: "Qo'shish", onPressed: _send),
    ],
  );
}
