import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/data.dart';
import '../push/push.dart';

class Notice {
  Notice.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      type = j['type'] ?? '',
      title = j['title'] ?? '',
      body = j['body'] ?? '',
      link = j['link'],
      read = j['read'] ?? false,
      createdAt = j['createdAt'];

  final int id;

  /// DAILY_REMINDER, ANNOUNCEMENT; keyin yangi turlar qo'shilishi mumkin.
  final String type;
  final String title;
  final String body;
  final String? link;
  final bool read;
  final String? createdAt;

  /// Bosilganda ochiladigan sahifa bor. Ro'yxatning o'ziga havola hisobga olinmaydi.
  bool get opens {
    final path = Uri.tryParse(link ?? '')?.path;
    return path != '/notifications' && appPages.containsKey(path);
  }
}

/// O'qilmagan xabarlar soni. Ilovaga qaytilganda ham yangilanadi.
final unreadProvider = FutureProvider.autoDispose<int>((ref) async {
  ref.watch(revisionProvider);
  final data = await ref
      .watch(apiClientProvider)
      .get('/me/notifications/unread-count');
  return data?['count'] ?? 0;
});

/// Ilova ichidan sahifa havolasini ochish: `HomeShell` tinglaydi.
final linksProvider = Provider((ref) {
  final links = StreamController<String?>.broadcast();
  ref.onDispose(links.close);
  return links;
});
