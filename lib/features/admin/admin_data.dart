import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/ui.dart';

typedef Json = Map<String, dynamic>;

const roleLabels = {
  'USER': 'Foydalanuvchi',
  'ADMIN': 'Admin',
  'BLOCKED': 'Bloklangan',
};

String userName(Json u) {
  for (final key in ['firstName', 'username', 'email']) {
    final value = u[key] as String?;
    if (value != null && value.isNotEmpty) return value;
  }
  return '#${u['id']}';
}

String userContact(Json u) {
  final email = u['email'] as String?;
  final parts = [
    if (email != null && email != userName(u)) email,
    if (u['linked']?['telegram'] ?? u['telegramId'] != null) 'Telegram',
    if (u['linked']?['google'] ?? false) 'Google',
  ];
  if (parts.isNotEmpty) return parts.join(', ');
  return email == null ? '—' : 'Email orqali';
}

/// Admin so'rovlari: yo'l bo'yicha bitta o'qish.
final adminProvider = FutureProvider.autoDispose.family<dynamic, String>((
  ref,
  path,
) {
  ref.watch(revisionProvider);
  return ref.watch(apiClientProvider).get('/admin$path');
});

/// O'zgartiruvchi amal: bajariladi, ro'yxatlar yangilanadi, xato pastda chiqadi.
Future<bool> adminAction(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function(ApiClient api) action, {
  String? done,
}) async {
  final api = ref.read(apiClientProvider);
  final revision = ref.read(revisionProvider.notifier);
  final ok = await runSafely(context, () => action(api));
  if (ok) {
    revision.bump();
    if (done != null && context.mounted) context.toast(done);
  }
  return ok;
}

const _actionLabels = {
  'USER_UPDATED': "Ma'lumot o'zgardi",
  'PROFILE_UPDATED': "Profil o'zgardi",
  'ROLE_CHANGED': "Rol o'zgardi",
  'LIMIT_CHANGED': "Limit o'zgardi",
  'PLAN_CHANGED': "Tarif o'zgardi",
  'USER_BLOCKED': 'Bloklandi',
  'USER_UNBLOCKED': 'Blokdan chiqarildi',
  'SESSIONS_REVOKED': 'Seanslar bekor qilindi',
  'USER_DELETED': "Foydalanuvchi o'chirildi",
  'AI_CANDIDATE_SET': 'Sinov uchun model tanlandi',
  'AI_CANDIDATE_CANCELLED': 'Model tanlovi bekor qilindi',
  'AI_MODEL_ACTIVATED': 'AI model yoqildi',
  'AI_PRICE_CHANGED': "AI narxi o'zgardi",
  'FREE_POOL_CHANGED': "Umumiy bepul limit o'zgardi",
};

String _show(Object? v) {
  if (v == null || v == '') return '—';
  if (v is! Map) return '$v';
  return 'kirish \$${_show(v['input'])}, chiqish \$${_show(v['output'])}';
}

String _details(Map<String, dynamic>? d) {
  if (d == null) return '';
  final changes = d['changes'];
  if (changes is Map) {
    return [
      for (final e in changes.entries)
        '${e.key}: ${_show(e.value['from'])} → ${_show(e.value['to'])}',
    ].join('; ');
  }
  if (d.containsKey('from') || d.containsKey('to')) {
    final model = d['model'] == null
        ? ''
        : '${_show(d['provider'])}/${_show(d['model'])}: ';
    final until = d['expiresAt'] == null
        ? ''
        : ' (${_show(d['expiresAt'])} gacha)';
    return '$model${_show(d['from'])} → ${_show(d['to'])}$until';
  }
  return [
    if (d['userId'] != null) 'id: ${d['userId']}',
    if (d['previousRole'] != null) 'oldingi rol: ${d['previousRole']}',
    if (d['restoredRole'] != null) 'tiklangan rol: ${d['restoredRole']}',
    if (d['reason'] != null) 'sabab: ${d['reason']}',
  ].join('; ');
}

/// Jurnal yozuvlari va sahifalash.
class AuditList extends StatelessWidget {
  const AuditList({
    super.key,
    required this.data,
    required this.onPage,
    this.showTarget = false,
    this.onTarget,
  });

  final Json data;
  final ValueChanged<int> onPage;
  final bool showTarget;
  final ValueChanged<int>? onTarget;

  @override
  Widget build(BuildContext context) {
    final entries = data['content'] as List;
    final page = data['page'] as int;
    final pages = data['totalPages'] as int;
    if (entries.isEmpty) {
      return Text("Hozircha yozuv yo'q.", style: context.muted);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final e in entries)
          RowTile(
            title: _actionLabels[e['action']] ?? e['action'],
            subtitle: [
              formatDateTime(e['createdAt']),
              "Admin: ${e['adminName'] ?? (e['adminId'] == null ? "o'chirilgan" : '#${e['adminId']}')}",
              if (showTarget && e['targetUserId'] != null)
                'Kimga: ${e['targetName'] ?? '#${e['targetUserId']}'}',
              if (_details(e['details']).isNotEmpty) _details(e['details']),
            ].join('\n'),
            onTap: onTarget == null || e['targetUserId'] == null
                ? null
                : () => onTarget!(e['targetUserId']),
          ),
        if (pages > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: page == 0 ? null : () => onPage(page - 1),
                child: const Text('Yangiroq'),
              ),
              Text('${page + 1} / $pages', style: context.muted),
              TextButton(
                onPressed: page + 1 >= pages ? null : () => onPage(page + 1),
                child: const Text('Eskiroq'),
              ),
            ],
          ),
      ],
    );
  }
}
