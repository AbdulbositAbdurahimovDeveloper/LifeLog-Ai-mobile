import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/data.dart';

const sexLabels = {'MALE': 'Erkak', 'FEMALE': 'Ayol'};
const goalLabels = {
  'LOSE': 'Vazn tashlash',
  'MAINTAIN': 'Saqlash',
  'GAIN': "Vazn yig'ish",
};
const activityLabels = {
  'SEDENTARY': 'Kam harakat',
  'LIGHT': 'Yengil',
  'MODERATE': "O'rtacha",
  'ACTIVE': 'Faol',
  'VERY_ACTIVE': 'Juda faol',
};
const activityHints = {
  'SEDENTARY': "O'tirib ishlayman, sport yo'q",
  'LIGHT': 'Haftada 1-3 marta yengil mashq',
  'MODERATE': 'Haftada 3-5 marta mashq',
  'ACTIVE': 'Haftada 6-7 marta mashq',
  'VERY_ACTIVE': 'Og\'ir jismoniy ish yoki kuniga 2 mashq',
};

class Profile {
  Profile.fromJson(Map<String, dynamic> j)
    : sex = j['sex'],
      age = j['age'],
      heightCm = j['heightCm'],
      weightKg = j['weightKg'],
      activity = j['activity'],
      goal = j['goal'],
      target = j['dailyTargetKcal'],
      targetManual = j['targetManual'] ?? false,
      belowFloor = j['belowFloor'] ?? false,
      onboarded = j['onboardingCompleted'] ?? false,
      reminderEnabled = j['reminderEnabled'] ?? false,
      reminderTime = j['reminderTime'];

  final String? sex;
  final int? age;
  final int? heightCm;
  final num? weightKg;
  final String? activity;
  final String? goal;
  final int? target;
  final bool targetManual;
  final bool belowFloor;
  final bool onboarded;
  final bool reminderEnabled;

  /// "20:30" yoki "20:30:00"
  final String? reminderTime;

  bool get complete =>
      sex != null &&
      age != null &&
      heightCm != null &&
      weightKg != null &&
      activity != null &&
      goal != null;
}

final profileProvider = FutureProvider.autoDispose<Profile>((ref) async {
  ref.watch(revisionProvider);
  return Profile.fromJson(
    await ref.watch(apiClientProvider).get('/me/profile'),
  );
});

typedef Limits = ({int daily, num used});

final limitsProvider = FutureProvider.autoDispose<Limits>((ref) async {
  ref.watch(revisionProvider);
  final data = await ref.watch(apiClientProvider).get('/me/limits');
  return (
    daily: data['dailyTokenLimit'] as int,
    used: data['usedToday'] as num,
  );
});
