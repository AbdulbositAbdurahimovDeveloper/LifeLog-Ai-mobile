import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';
import '../profile/profile.dart';
import 'admin_data.dart';

/// Bitta foydalanuvchi: ma'lumot, limit, rol, bloklash, o'chirish, tarix.
class UserScreen extends ConsumerStatefulWidget {
  const UserScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<UserScreen> createState() => _UserScreenState();
}

class _UserScreenState extends ConsumerState<UserScreen> {
  int _auditPage = 0;
  bool _deleted = false;

  @override
  Widget build(BuildContext context) {
    // O'chirilgandan keyin bu odamni qayta so'ramaymiz
    if (_deleted) return const AppBackground(child: SizedBox());
    final id = widget.id;
    final value = ref.watch(adminProvider('/users/$id'));
    final audit = ref.watch(
      adminProvider('/users/$id/audit?page=$_auditPage&size=10'),
    );
    final user = value.value as Json?;
    return AppPage(
      title: user == null ? 'Foydalanuvchi' : userName(user),
      subtitle: user == null ? null : roleLabels[user['role']],
      children: [
        Loaded<dynamic>(value: value, builder: (data) => _cards(data as Json)),
        const SizedBox(height: 12),
        if (audit.value != null)
          Section(
            title: "O'zgarishlar tarixi",
            children: [
              AuditList(
                data: audit.value,
                onPage: (p) => setState(() => _auditPage = p),
              ),
            ],
          ),
      ],
    );
  }

  Widget _cards(Json u) {
    final id = widget.id;
    final isSelf = ref.watch(authProvider).value?.id == id;
    final blocked = u['blocked'] == true;
    final usage = u['usage'] as Json?;
    final profile = u['profile'] as Json?;
    final counts = u['counts'] as Json?;
    final linked = u['linked'] as Json?;
    String mark(bool? on) => on == true ? 'Ulangan' : '—';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (blocked)
          GlassCard(
            child: ErrorText(
              'Bloklangan ${formatDateTime(u['blockedAt'])}'
              '${u['blockedReason'] == null ? '' : '. Sabab: ${u['blockedReason']}'}',
            ),
          ),
        Section(
          title: "Asosiy ma'lumot",
          action: TextButton(
            onPressed: () => showSheet<void>(
              context,
              title: "Asosiy ma'lumot",
              child: _BasicForm(user: u),
            ),
            child: const Text("O'zgartirish"),
          ),
          children: [
            _kv('Ism', u['firstName']),
            _kv('Familiya', u['lastName']),
            _kv('Username', u['username'] == null ? null : '@${u['username']}'),
            _kv('Email', u['email']),
            _kv('Tarif', u['plan']),
            _kv("Ro'yxatdan o'tgan", formatDateTime(u['createdAt'])),
            _kv('Oxirgi faolligi', formatDateTime(u['lastSeenAt'])),
          ],
        ),
        if (profile != null)
          Section(
            title: 'Profil',
            action: TextButton(
              onPressed: () => showSheet<void>(
                context,
                title: 'Profil',
                child: _BodyForm(id: id, profile: Profile.fromJson(profile)),
              ),
              child: const Text("O'zgartirish"),
            ),
            children: [
              _kv('Jins', sexLabels[profile['sex']]),
              _kv('Yosh', profile['age']),
              _kv("Bo'y", profile['heightCm']),
              _kv('Vazn', profile['weightKg']),
              _kv('Faollik', activityLabels[profile['activity']]),
              _kv('Maqsad', goalLabels[profile['goal']]),
              _kv(
                'Kunlik norma',
                profile['dailyTargetKcal'] == null
                    ? null
                    : '${formatKcal(profile['dailyTargetKcal'])} kcal'
                          "${profile['targetManual'] == true ? " (qo'lda)" : ''}",
              ),
              _kv('Vaqt zonasi', profile['timezone']),
              _kv(
                'Eslatma',
                profile['reminderEnabled'] == true
                    ? 'soat ${'${profile['reminderTime']}'.substring(0, 5)}'
                    : "o'chiq",
              ),
            ],
          ),
        if (usage != null)
          Section(
            title: 'AI sarfi',
            children: [
              _kv(
                'Bugun',
                '${formatKcal(usage['usedToday'])} / ${formatKcal(usage['effectiveDailyLimit'])} token',
              ),
              _kv('Shu oy', '${formatKcal(usage['monthTokens'])} token'),
              _kv("So'rovlar (jami)", usage['totalRequests']),
              _kv('Sarf (jami)', formatUsd(usage['totalCostUsd'])),
              _kv("Oxirgi so'rov", formatDateTime(usage['lastRequestAt'])),
              _kv('Ovqat yozuvlari', counts?['meals']),
              _kv('Vazn yozuvlari', counts?['weightEntries']),
            ],
          ),
        if (linked != null)
          Section(
            title: 'Kirish usullari',
            children: [
              _kv('Parol', mark(linked['hasPassword'])),
              _kv('Google', mark(linked['google'])),
              _kv(
                'Telegram',
                linked['telegram'] == true
                    ? 'Ulangan ${linked['telegramId'] ?? ''}'
                    : '—',
              ),
            ],
          ),
        Section(
          title: 'Boshqaruv',
          children: [
            if (isSelf || blocked)
              Text(
                isSelf
                    ? "O'zingizning rolingizni o'zgartira olmaysiz."
                    : 'Rolni o\'zgartirish uchun avval blokdan chiqaring.',
                style: context.muted,
              )
            else
              Choices<String>(
                label: 'Rol',
                options: const {'USER': 'Foydalanuvchi', 'ADMIN': 'Admin'},
                value: u['role'],
                onChanged: (role) async {
                  if (role == u['role']) return;
                  final sure = await confirmDialog(
                    context,
                    title: "Rol o'zgartirilsinmi?",
                    message: '${userName(u)}: ${roleLabels[role]}',
                    action: "O'zgartirish",
                  );
                  if (!sure || !mounted) return;
                  await adminAction(
                    context,
                    ref,
                    (api) => api.patch('/admin/users/$id/role', {'role': role}),
                  );
                },
              ),
            _kv(
              'Kunlik AI limiti',
              u['dailyAiLimit'] == null
                  ? 'Tarifdagi'
                  : '${formatKcal(u['dailyAiLimit'])} token',
            ),
            OutlinedButton(
              onPressed: () => showSheet<void>(
                context,
                title: 'Kunlik AI limiti',
                child: _LimitForm(id: id, limit: u['dailyAiLimit']),
              ),
              child: const Text("Limitni o'zgartirish"),
            ),
          ],
        ),
        if (!isSelf)
          Section(
            title: 'Kirish nazorati',
            children: [
              OutlinedButton(
                onPressed: () => blocked
                    ? adminAction(
                        context,
                        ref,
                        (api) => api.put('/admin/users/$id/block', {
                          'blocked': false,
                        }),
                        done: 'Blokdan chiqarildi',
                      )
                    : showSheet<void>(
                        context,
                        title: 'Bloklash',
                        child: _BlockForm(id: id),
                      ),
                child: Text(blocked ? 'Blokdan chiqarish' : 'Bloklash'),
              ),
              OutlinedButton(
                onPressed: () async {
                  final sure = await confirmDialog(
                    context,
                    title: 'Hamma qurilmadan chiqarilsinmi?',
                    message: 'Joriy kirish tokeni 15 daqiqagacha ishlashi mumkin. Darrov kesish uchun bloklang.',
                    action: 'Chiqarish',
                  );
                  if (!sure || !mounted) return;
                  await adminAction(
                    context,
                    ref,
                    (api) => api.post('/admin/users/$id/revoke-sessions'),
                    done: 'Seanslar bekor qilindi',
                  );
                },
                child: const Text('Hamma qurilmadan chiqarish'),
              ),
              if (u['role'] == 'ADMIN')
                Text(
                  "Adminni o'chirib bo'lmaydi. Avval oddiy foydalanuvchiga tushiring.",
                  style: context.muted,
                )
              else
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.colors.danger,
                  ),
                  onPressed: () => showSheet<void>(
                    context,
                    title: "O'chirishni tasdiqlang",
                    child: _DeleteForm(user: u, onDelete: _delete),
                  ),
                  child: const Text("Foydalanuvchini o'chirish"),
                ),
            ],
          ),
      ],
    );
  }

  Future<void> _delete() async {
    final id = widget.id;
    final api = ref.read(apiClientProvider);
    final revision = ref.read(revisionProvider.notifier);
    final navigator = Navigator.of(context);
    final ok = await runSafely(
      context,
      () => api.delete('/admin/users/$id?confirm=$id'),
    );
    if (!ok || !mounted) return;
    setState(() => _deleted = true);
    navigator.pop();
    revision.bump();
  }

  Widget _kv(String label, Object? value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Text(label, style: context.muted),
      Expanded(
        child: Text(
          '${value ?? '—'}',
          textAlign: TextAlign.end,
          style: context.text.bodyMedium,
        ),
      ),
    ],
  );
}

class _BasicForm extends ConsumerStatefulWidget {
  const _BasicForm({required this.user});

  final Json user;

  @override
  ConsumerState<_BasicForm> createState() => _BasicFormState();
}

class _BasicFormState extends ConsumerState<_BasicForm> {
  static const _labels = {
    'firstName': 'Ism',
    'lastName': 'Familiya',
    'username': 'Username',
    'email': 'Email',
  };

  late final _fields = {
    for (final key in _labels.keys)
      key: TextEditingController(text: widget.user[key] as String? ?? ''),
  };
  Map<String, String> _errors = const {};
  String? _error;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final patch = <String, String>{};
    for (final e in _fields.entries) {
      final was = widget.user[e.key] as String? ?? '';
      final now = e.value.text.trim();
      if (now == was) continue;
      // Ism va email bo'shatib yuborilmaydi
      if (now.isEmpty && (e.key == 'firstName' || e.key == 'email')) {
        setState(() => _errors = {e.key: "Bo'sh bo'lmasin"});
        return;
      }
      patch[e.key] = now;
    }
    if (patch.isEmpty) return Navigator.pop(context);
    final api = ref.read(apiClientProvider);
    final revision = ref.read(revisionProvider.notifier);
    try {
      await api.patch('/admin/users/${widget.user['id']}', patch);
      revision.bump();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errors = e is ApiError ? e.fieldErrors : const {};
        _error = _errors.isEmpty ? errorMessage(e) : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Telegram foydalanuvchisining username'i Telegram'dan olinadi
    final fromTelegram = widget.user['telegramId'] != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final e in _labels.entries)
          TextField(
            key: ValueKey(e.value),
            controller: _fields[e.key],
            enabled: !(fromTelegram && e.key == 'username'),
            keyboardType: e.key == 'email'
                ? TextInputType.emailAddress
                : TextInputType.text,
            decoration: InputDecoration(
              labelText: e.value,
              errorText: _errors[e.key],
            ),
          ),
        if (_error != null) ErrorText(_error!),
        ActionButton(label: 'Saqlash', action: _save),
      ],
    );
  }
}

class _BodyForm extends ConsumerStatefulWidget {
  const _BodyForm({required this.id, required this.profile});

  final int id;
  final Profile profile;

  @override
  ConsumerState<_BodyForm> createState() => _BodyFormState();
}

class _BodyFormState extends ConsumerState<_BodyForm> {
  late final p = widget.profile;
  late String? _sex = p.sex, _activity = p.activity, _goal = p.goal;
  late final _age = TextEditingController(text: p.age?.toString() ?? '');
  late final _height = TextEditingController(
    text: p.heightCm?.toString() ?? '',
  );
  late final _weight = TextEditingController(
    text: p.weightKg?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final age = parseNumber(_age.text)?.round();
    final height = parseNumber(_height.text)?.round();
    final weight = parseNumber(_weight.text);
    if ((age != null && (age < 5 || age > 100)) ||
        (height != null && (height < 100 || height > 250)) ||
        (weight != null && (weight < 25 || weight > 300))) {
      setState(() => _error = "Yosh 5–100, bo'y 100–250, vazn 25–300");
      return;
    }
    final ok = await adminAction(
      context,
      ref,
      (api) => api.patch('/admin/users/${widget.id}/profile', {
        if (_sex != p.sex) 'sex': ?_sex,
        if (_activity != p.activity) 'activity': ?_activity,
        if (_goal != p.goal) 'goal': ?_goal,
        if (age != p.age) 'age': ?age,
        if (height != p.heightCm) 'heightCm': ?height,
        if (weight != null && weight != p.weightKg) 'weightKg': weight,
      }),
    );
    if (ok && mounted) Navigator.pop(context);
  }

  Widget _number(String label, TextEditingController controller) => Expanded(
    child: TextField(
      key: ValueKey(label),
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      Choices<String>(
        label: 'Jins',
        options: sexLabels,
        value: _sex,
        onChanged: (v) => setState(() => _sex = v),
      ),
      Row(
        spacing: 8,
        children: [
          _number('Yosh', _age),
          _number("Bo'y", _height),
          _number('Vazn', _weight),
        ],
      ),
      Choices<String>(
        label: 'Faollik',
        options: activityLabels,
        value: _activity,
        onChanged: (v) => setState(() => _activity = v),
      ),
      Choices<String>(
        label: 'Maqsad',
        options: goalLabels,
        value: _goal,
        onChanged: (v) => setState(() => _goal = v),
      ),
      if (_error != null) ErrorText(_error!),
      ActionButton(label: 'Saqlash', action: _save),
    ],
  );
}

class _LimitForm extends ConsumerStatefulWidget {
  const _LimitForm({required this.id, required this.limit});

  final int id;
  final int? limit;

  @override
  ConsumerState<_LimitForm> createState() => _LimitFormState();
}

class _LimitFormState extends ConsumerState<_LimitForm> {
  late final _text = TextEditingController(
    text: widget.limit?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _text.text.trim();
    final limit = text.isEmpty ? null : int.tryParse(text);
    if (text.isNotEmpty && (limit == null || limit > 10000000)) {
      setState(() => _error = '0 dan 10 000 000 gacha butun son');
      return;
    }
    final ok = await adminAction(
      context,
      ref,
      (api) => api.put('/admin/users/${widget.id}/limit', {'limit': limit}),
      done: 'Limit saqlandi',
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
        decoration: InputDecoration(
          labelText: 'Token',
          helperText: "Bo'sh qoldirilsa tarifdagi limit",
          errorText: _error,
        ),
      ),
      ActionButton(label: 'Saqlash', action: _save),
    ],
  );
}

class _BlockForm extends ConsumerStatefulWidget {
  const _BlockForm({required this.id});

  final int id;

  @override
  ConsumerState<_BlockForm> createState() => _BlockFormState();
}

class _BlockFormState extends ConsumerState<_BlockForm> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _block() async {
    final reason = _reason.text.trim();
    final ok = await adminAction(
      context,
      ref,
      (api) => api.put('/admin/users/${widget.id}/block', {
        'blocked': true,
        if (reason.isNotEmpty) 'reason': reason,
      }),
      done: 'Bloklandi',
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      Text(
        'Bloklangan odam darrov tizimdan chiqadi va qayta kira olmaydi. Keyin blokdan chiqarish mumkin.',
        style: context.muted,
      ),
      TextField(
        key: const ValueKey('Sababi'),
        controller: _reason,
        maxLength: 500,
        decoration: const InputDecoration(labelText: 'Sababi (ixtiyoriy)'),
      ),
      ActionButton(label: 'Bloklash', action: _block, danger: true),
    ],
  );
}

class _DeleteForm extends StatefulWidget {
  const _DeleteForm({required this.user, required this.onDelete});

  final Json user;
  final Future<void> Function() onDelete;

  @override
  State<_DeleteForm> createState() => _DeleteFormState();
}

class _DeleteFormState extends State<_DeleteForm> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = '${widget.user['id']}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text(
          "${userName(widget.user)}: ovqatlar, rasmlar, vazn, profil va seanslar butunlay o'chadi. Qaytarib bo'lmaydi.",
        ),
        Text('Tasdiqlash uchun id raqamini yozing: $id', style: context.muted),
        TextField(
          key: const ValueKey('Id'),
          controller: _typed,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Id'),
        ),
        ListenableBuilder(
          listenable: _typed,
          builder: (context, _) => OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: context.colors.danger,
            ),
            onPressed: _typed.text.trim() == id
                ? () {
                    Navigator.pop(context);
                    widget.onDelete();
                  }
                : null,
            child: const Text("Butunlay o'chirish"),
          ),
        ),
      ],
    );
  }
}
