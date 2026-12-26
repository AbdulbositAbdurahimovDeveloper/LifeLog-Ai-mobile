import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

const mealTypes = {
  'BREAKFAST': 'Nonushta',
  'LUNCH': 'Tushlik',
  'DINNER': 'Kechki ovqat',
  'SNACK': 'Gazak',
};

String mealTypeLabel(String? type) => mealTypes[type] ?? 'Ovqat';

class MealItem {
  MealItem.fromJson(Map<String, dynamic> j)
    : position = j['position'],
      name = j['name'],
      grams = j['grams'],
      kcal = j['kcal'];

  final int position;
  final String name;
  final num grams;
  final num kcal;
}

class Question {
  Question.fromJson(Map<String, dynamic> j)
    : key = j['key'],
      itemIndex = j['itemIndex'],
      type = j['type'],
      text = j['text'],
      options = [...((j['options'] as List?) ?? const []).cast<String>()],
      labels = [...((j['optionLabels'] as List?) ?? const []).cast<String>()];

  final int key;
  final int itemIndex;

  /// GRAMS, CHOICE yoki TEXT
  final String type;
  final String text;
  final List<String> options;
  final List<String> labels;

  String label(int i) => labels.length == options.length
      ? labels[i]
      : (type == 'GRAMS' ? '${options[i]} g' : options[i]);
}

class Meal {
  Meal.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      status = j['status'],
      type = j['mealType'],
      items = [for (final i in j['items']) MealItem.fromJson(i)],
      kcal = j['totals']['kcal'],
      protein = j['totals']['protein'],
      fat = j['totals']['fat'],
      carbs = j['totals']['carbs'],
      question = j['currentQuestion'] == null
          ? null
          : Question.fromJson(j['currentQuestion']);

  final int id;
  final String status;
  final String type;
  final List<MealItem> items;
  final num kcal, protein, fat, carbs;
  final Question? question;
}

final mealsApiProvider = Provider(
  (ref) => MealsApi(ref.watch(apiClientProvider)),
);

class MealsApi {
  MealsApi(this._api);

  final ApiClient _api;

  static List<Meal> _list(dynamic data) => [
    for (final m in data as List) Meal.fromJson(m),
  ];

  /// Server turini sarlavhadan tekshiradi. Fayl nomi aldashi mumkin
  /// (kichraytirilgan HEIC nomi o'zgarmaydi), shuning uchun baytiga qaraladi.
  static Future<MultipartFile> _photo(String path) async {
    final head = await File(path).openRead(0, 1).first;
    final type = head.first == 0x89 ? 'png' : 'jpeg';
    return MultipartFile.fromFile(
      path,
      filename: 'photo.$type',
      contentType: DioMediaType('image', type),
    );
  }

  Future<List<Meal>> fromText(String text) async =>
      _list(await _api.post('/meals', json: {'text': text}, slow: true));

  Future<List<Meal>> fromPhotos(List<String> paths, String caption) async =>
      _list(
        await _api.upload(
          '/meals',
          () async => FormData.fromMap({
            'photos': [for (final path in paths) await _photo(path)],
            if (caption.isNotEmpty) 'caption': caption,
          }),
        ),
      );

  Future<Meal> get(int id) async => Meal.fromJson(await _api.get('/meals/$id'));

  Future<Meal> answer(int id, int key, {int? option, String? text}) async =>
      Meal.fromJson(
        await _api.post(
          '/meals/$id/answers',
          json: {'questionKey': key, 'optionIndex': ?option, 'text': ?text},
          slow: true,
        ),
      );

  Future<Meal> skip(int id, int key) async => Meal.fromJson(
    await _api.post('/meals/$id/questions/$key/skip', slow: true),
  );

  Future<Meal> updateItem(
    int id,
    int position, {
    String? name,
    num? grams,
  }) async => Meal.fromJson(
    await _api.patch('/meals/$id/items/$position', {
      'name': ?name,
      'grams': ?grams,
    }),
  );

  Future<Meal> addItem(int id, String text) async => Meal.fromJson(
    await _api.post('/meals/$id/items', json: {'text': text}, slow: true),
  );

  Future<Meal> removeItem(int id, int position) async =>
      Meal.fromJson(await _api.delete('/meals/$id/items/$position'));

  Future<Meal> setType(int id, String type) async =>
      Meal.fromJson(await _api.patch('/meals/$id', {'mealType': type}));

  Future<void> confirm(int id) => _api.post('/meals/$id/confirm');

  Future<void> cancel(int id) => _api.post('/meals/$id/cancel');

  Future<List<String>> photos(int id) async => [
    for (final p in await _api.get('/meals/$id/photos') as List)
      p['url'] as String,
  ];
}
