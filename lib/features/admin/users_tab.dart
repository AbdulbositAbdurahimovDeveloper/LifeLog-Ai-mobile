import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/data.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../notifications/notification_bell.dart';
import 'admin_data.dart';
import 'user_screen.dart';

class UsersTab extends ConsumerStatefulWidget {
  const UsersTab({super.key});

  @override
  ConsumerState<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends ConsumerState<UsersTab> {
  static const _size = 20;

  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  String _role = '';
  String _sort = 'createdAt,desc';

  final _users = <Json>[];
  int _total = 0;
  int _page = 0;
  bool _more = false;
  bool _loading = false;
  String? _error;

  /// Filtr o'zgargach eski so'rov javobi tashlanadi.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 300 && _more && !_loading) _load();
    });
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    final request = ++_request;
    final page = reset ? 0 : _page + 1;
    setState(() {
      _loading = true;
      _error = null;
    });
    final query = Uri(
      queryParameters: {
        'page': '$page',
        'size': '$_size',
        'sort': _sort,
        if (_search.text.trim().isNotEmpty) 'query': _search.text.trim(),
        if (_role.isNotEmpty) 'role': _role,
      },
    ).query;
    try {
      final data = await ref.read(apiClientProvider).get('/admin/users?$query');
      if (!mounted || request != _request) return;
      setState(() {
        if (reset) _users.clear();
        _users.addAll((data['content'] as List).cast<Json>());
        _total = data['totalElements'];
        _page = page;
        _more = page + 1 < (data['totalPages'] as int);
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = errorMessage(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(revisionProvider, (_, _) => _load(reset: true));
    return AppPage(
      actions: const [NotificationBell()],
      title: 'Foydalanuvchilar',
      subtitle: _total == 0 ? null : 'Jami: $_total ta',
      controller: _scroll,
      onRefresh: () => _load(reset: true),
      children: [
        TextField(
          key: const ValueKey('Qidirish'),
          controller: _search,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Ism, email, username, Telegram id',
            prefixIcon: Icon(AppIcons.search),
          ),
          onChanged: (_) {
            _debounce?.cancel();
            _debounce = Timer(
              const Duration(milliseconds: 300),
              () => _load(reset: true),
            );
          },
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Expanded(
              child: Select<String>(
                label: 'Rol',
                options: const {
                  '': 'Hammasi',
                  'USER': 'Foydalanuvchi',
                  'ADMIN': 'Admin',
                  'BLOCKED': 'Bloklangan',
                },
                value: _role,
                onChanged: (v) {
                  _role = v;
                  _load(reset: true);
                },
              ),
            ),
            Expanded(
              child: Select<String>(
                label: 'Saralash',
                options: const {
                  'createdAt,desc': 'Yangilar',
                  'lastSeenAt,desc': 'Faollar',
                  'name,asc': 'Ism',
                },
                value: _sort,
                onChanged: (v) {
                  _sort = v;
                  _load(reset: true);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_error != null) ...[
          ErrorText(_error!),
          OutlinedButton(
            onPressed: () => _load(reset: true),
            child: const Text('Qayta urinish'),
          ),
        ],
        if (_users.isEmpty && !_loading && _error == null)
          Text(
            'Hech kim topilmadi.',
            textAlign: TextAlign.center,
            style: context.muted,
          ),
        for (final u in _users)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RowTile(
              title: userName(u),
              subtitle: userContact(u),
              value: u['role'] == 'USER' ? null : roleLabels[u['role']],
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => UserScreen(id: u['id']),
                ),
              ),
            ),
          ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}
