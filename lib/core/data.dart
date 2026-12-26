import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ma'lumot o'zgarganini bildiradi: hamma o'qish so'rovlari buni kuzatadi va
/// o'zgarishdan (yoki ilovaga qaytilgandan) keyin qayta yuklanadi.
final revisionProvider = NotifierProvider<Revision, int>(Revision.new);

class Revision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}
