import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../core/api_error.dart';
import '../../core/data.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import 'meal.dart';
import 'meal_editor.dart';

/// Saqlangan ovqat: rasmlar, taomlar, tahrirlash va bekor qilish.
class MealDetailScreen extends ConsumerStatefulWidget {
  const MealDetailScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<MealDetailScreen> createState() => _MealDetailScreenState();
}

class _MealDetailScreenState extends ConsumerState<MealDetailScreen> {
  Meal? _meal;
  List<String> _photos = const [];
  String? _error;
  bool _busy = false;

  MealsApi get _api => ref.read(mealsApiProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final meal = await _api.get(widget.id);
      if (!mounted) return;
      setState(() => _meal = meal);
      // Rasm bo'lmasa ham ovqat ko'rinaveradi
      final photos = await _api.photos(widget.id).catchError((_) => <String>[]);
      if (mounted) setState(() => _photos = photos);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    }
  }

  Future<bool> _run(Future<Meal> Function(MealsApi) action) async {
    if (_busy) return false;
    final revision = ref.read(revisionProvider.notifier);
    setState(() => _busy = true);
    final ok = await runSafely(context, () async {
      final meal = await action(_api);
      revision.bump();
      if (mounted) setState(() => _meal = meal);
    });
    if (mounted) setState(() => _busy = false);
    return ok;
  }

  Future<void> _cancel() async {
    final sure = await confirmDialog(
      context,
      title: 'Ovqat bekor qilinsinmi?',
      message: "Bu kunning hisobidan o'chiriladi.",
      action: 'Ha, bekor qilinsin',
      danger: true,
    );
    if (!sure || !mounted) return;
    final revision = ref.read(revisionProvider.notifier);
    final ok = await runSafely(context, () => _api.cancel(widget.id));
    if (!ok || !mounted) return;
    revision.bump();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final meal = _meal;
    return AppPage(
      title: meal == null ? 'Ovqat' : mealTypeLabel(meal.type),
      children: [
        if (_error != null)
          GlassCard(
            child: Column(
              spacing: 12,
              children: [
                ErrorText(_error!),
                OutlinedButton(
                  onPressed: _load,
                  child: const Text('Qayta urinish'),
                ),
              ],
            ),
          )
        else if (meal == null)
          const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator.adaptive()),
          )
        else ...[
          if (_photos.isNotEmpty) ...[
            SizedBox(
              height: 220,
              child: PageView(
                children: [
                  for (final url in _photos)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.network(
                          url,
                          fit: BoxFit.cover,
                          semanticLabel: 'Ovqat rasmi',
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: context.colors.tile,
                            child: Icon(AppIcons.brokenImageOutlined),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (meal.status == 'SAVED') ...[
            MealEditor(meal: meal, busy: _busy, run: _run),
            const SizedBox(height: 10),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: context.colors.danger,
              ),
              onPressed: _busy ? null : _cancel,
              child: const Text('Ovqatni bekor qilish'),
            ),
          ] else
            for (final item in meal.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RowTile(title: item.name),
              ),
        ],
      ],
    );
  }
}
