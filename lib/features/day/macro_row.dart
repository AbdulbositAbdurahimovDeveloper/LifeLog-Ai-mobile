import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/ui.dart';

class MacroRow extends StatelessWidget {
  const MacroRow({
    super.key,
    required this.protein,
    required this.fat,
    required this.carbs,
  });

  final num protein, fat, carbs;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      for (final (label, grams) in [
        ('Oqsil', protein),
        ("Yog'", fat),
        ('Uglevod', carbs),
      ])
        Expanded(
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
                      color: context.muted.color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
