import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/format.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import 'notifications.dart';

/// Xabarlar yangisidan boshlab. Ochilganda hammasi o'qilgan bo'ladi, lekin
/// hozirgina o'qilganlari shu ochilishda ajralib turaveradi.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _scroll = ScrollController();

  /// Id bo'yicha: yangi xabar kelib sahifalar surilsa, bittasi ikki marta kelishi mumkin.
  final _items = <int, Notice>{};
  int _page = 0;
  bool _more = false;
  bool _loading = false;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      // Xatodan keyin o'zi qayta-qayta so'ramaydi
      if (_scroll.position.extentAfter < 300 &&
          _more &&
          !_loading &&
          _error == null) {
        _load();
      }
    });
    _load(reset: true);
  }

  @override
  void dispose() {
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
    try {
      final data = await ref
          .read(apiClientProvider)
          .get('/me/notifications?page=$page&size=20');
      if (!mounted || request != _request) return;
      setState(() {
        if (reset) _items.clear();
        for (final j in data['content'] as List) {
          final notice = Notice.fromJson(j);
          _items[notice.id] = notice;
        }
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
      return;
    }
    if (reset) await _markRead();
  }

  /// Ro'yxat olingandan keyin: aks holda yangilari belgisiz kelardi.
  Future<void> _markRead() async {
    if (ref.read(unreadProvider).value == 0) return;
    try {
      await ref.read(apiClientProvider).post('/me/notifications/read');
      if (mounted) ref.invalidate(unreadProvider);
    } catch (_) {
      // Belgi turaveradi, keyingi ochilishda yana uriniladi
    }
  }

  @override
  Widget build(BuildContext context) {
    // Sahifa ochiq turganda yangi xabar keldi
    ref.listen(unreadProvider, (previous, next) {
      final before = previous?.value;
      if (next.isLoading || before == null) return;
      if ((next.value ?? 0) > before) _load(reset: true);
    });
    return AppPage(
      title: 'Xabarlar',
      controller: _scroll,
      onRefresh: () => _load(reset: true),
      children: [
        for (final notice in _items.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _NoticeTile(
              notice,
              onTap: notice.opens
                  ? () => ref.read(linksProvider).add(notice.link)
                  : null,
            ),
          ),
        if (_items.isEmpty && !_loading && _error == null) const _Empty(),
        if (_error != null) ...[
          ErrorText(_error!),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _load(reset: _items.isEmpty),
            child: const Text('Qayta urinish'),
          ),
        ],
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}

class _NoticeTile extends StatelessWidget {
  const _NoticeTile(this.notice, {required this.onTap});

  final Notice notice;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final unread = !notice.read;
    return Material(
      color: c.tile,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: unread ? AppColors.accent : c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: MergeSemantics(
            child: Row(
              spacing: 12,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: unread ? AppColors.accent : c.tile,
                  foregroundColor: unread ? AppColors.onAccent : c.link,
                  child: Icon(switch (notice.type) {
                    'DAILY_REMINDER' => AppIcons.alarm,
                    'ANNOUNCEMENT' => AppIcons.campaign,
                    _ => AppIcons.notifications,
                  }, size: 20),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: notice.title,
                          children: [
                            if (unread)
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Semantics(
                                  label: 'yangi',
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    margin: const EdgeInsets.only(left: 8),
                                    decoration: const BoxDecoration(
                                      color: AppColors.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        style: context.text.titleMedium,
                      ),
                      Text(notice.body, style: context.text.bodyMedium),
                      Text(
                        formatDateTime(notice.createdAt),
                        style: context.text.bodySmall!.copyWith(
                          color: c.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  Icon(AppIcons.chevronRight, size: 18, color: c.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 48),
    child: Column(
      spacing: 8,
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: context.colors.tile,
          foregroundColor: context.colors.link,
          child: Icon(AppIcons.notifications, size: 32),
        ),
        const SizedBox(height: 4),
        Text("Hozircha xabar yo'q", style: context.text.titleMedium),
        Text(
          'Kunlik eslatma va yangiliklar shu yerda sizni kutib turadi.',
          textAlign: TextAlign.center,
          style: context.muted,
        ),
      ],
    ),
  );
}
