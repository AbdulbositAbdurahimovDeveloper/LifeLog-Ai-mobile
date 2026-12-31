import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/charts.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/ui.dart';
import '../notifications/notification_bell.dart';
import 'admin_data.dart';

const _metrics = {
  'requests': "So'rovlar",
  'costUsd': 'Xarajat',
  'activeUsers': 'Faol odamlar',
  'newUsers': 'Yangi odamlar',
};

/// "2026-12-25" -> "25.12"
String _shortDate(String iso) => '${iso.substring(8)}.${iso.substring(5, 7)}';

class StatsTab extends ConsumerStatefulWidget {
  const StatsTab({super.key});

  @override
  ConsumerState<StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends ConsumerState<StatsTab> {
  int _days = 30;
  String _metric = 'requests';
  int? _picked;

  String _format(num v) => _metric == 'costUsd' ? formatUsd(v) : formatKcal(v);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day - (_days - 1));
    final daily = ref.watch(
      adminProvider('/stats/daily?from=${isoDate(from)}&to=${isoDate(now)}'),
    );
    final counts = ref.watch(adminProvider('/people-counts')).value as Json?;
    final pool = ref.watch(adminProvider('/settings/free-pool')).value as Json?;

    return AppPage(
      actions: const [NotificationBell()],
      title: 'Statistika',
      onRefresh: () async => ref.read(revisionProvider.notifier).bump(),
      children: [
        if (counts != null) ...[_people(counts), const SizedBox(height: 12)],
        Loaded<dynamic>(
          value: ref.watch(adminProvider('/stats')),
          builder: (data) => _usage(data as Json),
        ),
        const SizedBox(height: 12),
        Loaded<dynamic>(
          value: daily,
          builder: (data) => _chart((data as List).cast<Json>()),
        ),
        if (pool != null) ...[const SizedBox(height: 12), _pool(pool)],
      ],
    );
  }

  Widget _people(Json c) => Section(
    title: 'Odamlar: ${formatKcal(c['total'])}',
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          Chip(label: Text('Bugun faol: ${c['activeToday']}')),
          Chip(label: Text('Shu hafta yangi: ${c['newThisWeek']}')),
          Chip(label: Text('Bloklangan: ${c['blocked']}')),
          Chip(label: Text('Admin: ${c['admins']}')),
        ],
      ),
    ],
  );

  Widget _usage(Json s) {
    String line(Json u) =>
        "${formatKcal(u['requests'])} so'rov, ${formatUsd(u['costUsd'])}";
    String compare(Json now, Json? before, String label) {
      if (before == null) return line(now);
      return '${line(now)}\n$label: ${line(before)}';
    }

    final top = (s['topUsers'] as List).cast<Json>();
    final models = (s['perModel'] as Map).cast<String, dynamic>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Section(
          title: 'Sarf',
          children: [
            RowTile(
              title: 'Bugun',
              subtitle: compare(s['today'], s['yesterday'], 'Kecha'),
            ),
            RowTile(
              title: 'Shu oy',
              subtitle: compare(
                s['month'],
                s['lastMonthToDate'],
                "O'tgan oy shu kungacha",
              ),
            ),
            if (s['lastMonth'] != null)
              RowTile(title: "O'tgan oy", subtitle: line(s['lastMonth'])),
            RowTile(title: 'Jami', subtitle: line(s['total'])),
          ],
        ),
        if (top.isNotEmpty)
          Section(
            title: "Eng ko'p ishlatganlar",
            children: [
              for (final t in top)
                RowTile(
                  title: t['firstName'] ?? t['username'] ?? '#${t['userId']}',
                  subtitle: line(t['usage']),
                ),
            ],
          ),
        if (models.isNotEmpty)
          Section(
            title: 'Modellar',
            children: [
              for (final m in models.entries)
                RowTile(title: m.key, subtitle: line(m.value)),
            ],
          ),
      ],
    );
  }

  Widget _chart(List<Json> points) {
    final values = [for (final p in points) (p[_metric] ?? 0) as num];
    final picked = _picked != null && _picked! < points.length
        ? _picked!
        : points.length - 1;
    final total = values.fold<num>(0, (a, b) => a + b);
    return Section(
      title: 'Kunma-kun',
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Expanded(
              child: Select<int>(
                label: 'Davr',
                options: const {7: '7 kun', 30: '30 kun', 90: '90 kun'},
                value: _days,
                onChanged: (v) => setState(() {
                  _days = v;
                  _picked = null;
                }),
              ),
            ),
            Expanded(
              child: Select<String>(
                label: "Ko'rsatkich",
                options: _metrics,
                value: _metric,
                onChanged: (v) => setState(() => _metric = v),
              ),
            ),
          ],
        ),
        if (points.isNotEmpty) ...[
          Text(
            '${formatDayMonth(DateTime.parse(points[picked]['date']))}: ${_format(values[picked])}',
            style: context.text.titleMedium,
          ),
          BarChart(
            values: values,
            labels: [
              for (var i = 0; i < points.length; i++)
                i == 0 || i == points.length - 1
                    ? _shortDate(points[i]['date'])
                    : '',
            ],
            semantics: [
              for (var i = 0; i < points.length; i++)
                '${points[i]['date']}: ${_format(values[i])}',
            ],
            selected: picked,
            onSelect: (i) => setState(() => _picked = i),
          ),
          // Odamlar sonini kunma-kun qo'shib bo'lmaydi
          if (_metric != 'activeUsers')
            Text('Jami: ${_format(total)}', style: context.muted),
        ],
      ],
    );
  }

  Widget _pool(Json pool) => Section(
    title: 'Bepul umumiy chegara',
    children: [
      Text(
        '${formatKcal(pool['tokens'])} token',
        style: context.text.titleLarge,
      ),
      Text(
        'Bugun ishlatildi: ${formatKcal(pool['usedToday'])} token',
        style: context.muted,
      ),
      OutlinedButton(
        onPressed: () => showSheet<void>(
          context,
          title: 'Kunlik token chegarasi',
          child: _PoolForm(tokens: pool['tokens']),
        ),
        child: const Text("O'zgartirish"),
      ),
    ],
  );
}

class _PoolForm extends ConsumerStatefulWidget {
  const _PoolForm({required this.tokens});

  final int tokens;

  @override
  ConsumerState<_PoolForm> createState() => _PoolFormState();
}

class _PoolFormState extends ConsumerState<_PoolForm> {
  late final _text = TextEditingController(text: '${widget.tokens}');
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final tokens = int.tryParse(_text.text);
    if (tokens == null || tokens > 9999999999) {
      setState(() => _error = '0 dan 9 999 999 999 gacha butun son');
      return;
    }
    final ok = await adminAction(
      context,
      ref,
      (api) => api.put('/admin/settings/free-pool', {'tokens': tokens}),
      done: 'Saqlandi',
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      TextField(
        key: const ValueKey('Token'),
        controller: _text,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: 'Token', errorText: _error),
      ),
      ActionButton(label: 'Saqlash', action: _save),
    ],
  );
}
