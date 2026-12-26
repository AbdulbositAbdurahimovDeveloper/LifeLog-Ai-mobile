import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/data.dart';
import '../meals/meal.dart';

class MealRow {
  MealRow.fromJson(Map<String, dynamic> j)
    : id = j['mealId'],
      type = mealTypeLabel(j['type']),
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
  ref.watch(revisionProvider);
  final data = await ref.watch(apiClientProvider).get('/days/today');
  return DaySummary.fromJson(data['summary']);
});

final dayProvider = FutureProvider.autoDispose.family<DaySummary, String>((
  ref,
  date,
) async {
  ref.watch(revisionProvider);
  final data = await ref.watch(apiClientProvider).get('/days/$date');
  return DaySummary.fromJson(data['summary']);
});

/// Yetti kun, [end] bilan tugaydi (`null`: bugun bilan).
final weekProvider = FutureProvider.autoDispose
    .family<List<DaySummary>, String?>((ref, end) async {
      ref.watch(revisionProvider);
      final path = end == null ? '/days/week' : '/days/week?end=$end';
      final data = await ref.watch(apiClientProvider).get(path);
      return [for (final d in data as List) DaySummary.fromJson(d)]
        ..sort((a, b) => a.date.compareTo(b.date));
    });
