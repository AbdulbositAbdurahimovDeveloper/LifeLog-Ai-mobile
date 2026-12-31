import 'dart:async';

import 'package:calorie/features/push/push.dart';

class FakePush implements Push {
  FakePush({
    this.works = true,
    this.allowed = true,
    this.stuck = false,
    this.initial,
  });

  final bool works;
  final bool allowed;

  /// Google xizmati javob bermaydi.
  final bool stuck;
  final String? initial;
  final opened = StreamController<String?>.broadcast();
  final received = StreamController<PushMessage>.broadcast();
  final refreshed = StreamController<String>.broadcast();
  int asked = 0;
  int deleted = 0;

  @override
  Future<bool> start() async => works;

  @override
  Future<bool> askPermission() async {
    asked++;
    return allowed;
  }

  @override
  Future<String?> token() async => 'fcm1';

  @override
  Stream<String> get tokenChanges => refreshed.stream;

  @override
  Future<void> deleteToken() {
    deleted++;
    return stuck ? Completer<void>().future : Future.value();
  }

  @override
  Future<String?> initialLink() async => initial;

  @override
  Stream<PushMessage> get messages => received.stream;

  @override
  Stream<String?> get openedLinks => opened.stream;
}
