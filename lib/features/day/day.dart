import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

const _mealTypes = {
  'BREAKFAST': 'Nonushta',
  'LUNCH': 'Tushlik',
  'DINNER': 'Kechki ovqat',
  'SNACK': 'Gazak',
};

class MealRow {
  MealRow.fromJson(Map<String, dynamic> j)
    : id = j['mealId'],
      type = _mealTypes[j['type']] ?? 'Ovqat',
      kcal = j['kcal'],
      title = j['title'];

  final int id;
  final String type;
  final num kcal;
  final String? title;
}

/// Bir kunning xulosasi (faqat tasdiqlangan ovqatlar).
class DaySummary {
  DaySummary.fromJson(Map<String, dynamic> j)
    : date = DateTime.parse(j['date']),
      kcal = j['totals']['kcal'],
      protein = j['totals']['protein'],
      fat = j['totals']['fat'],
      carbs = j['totals']['carbs'],
      target = j['target'],
      meals = [for (final m in j['meals']) MealRow.fromJson(m)];

  final DateTime date;
  final num kcal, protein, fat, carbs;

  /// Kunlik norma. `null`: profil to'ldirilmagan
  final num? target;
  final List<MealRow> meals;
}

final todayProvider = FutureProvider.autoDispose<DaySummary>((ref) async {
  final data = await ref.watch(apiClientProvider).get('/days/today');
  return DaySummary.fromJson(data['summary']);
});
