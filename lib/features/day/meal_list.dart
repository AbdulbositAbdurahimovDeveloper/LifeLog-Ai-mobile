import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/ui.dart';
import '../meals/meal_detail_screen.dart';
import 'day.dart';

class MealList extends StatelessWidget {
  const MealList(this.meals, {super.key});

  final List<MealRow> meals;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      for (final meal in meals)
        RowTile(
          title: (meal.title ?? '').isEmpty ? meal.type : meal.title!,
          subtitle: (meal.title ?? '').isEmpty ? null : meal.type,
          value: '${formatKcal(meal.kcal)} kcal',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => MealDetailScreen(id: meal.id),
            ),
          ),
        ),
    ],
  );
}
