import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/platform.dart';
import '../../app/theme.dart';
import '../../core/data.dart';
import '../../core/glass.dart';
import '../admin/admin_screen.dart';
import '../auth/auth_controller.dart';
import '../day/history_screen.dart';
import '../day/today_screen.dart';
import '../meals/add_meal.dart';
import '../notifications/notifications.dart';
import '../notifications/notifications_screen.dart';
import '../profile/onboarding_screen.dart';
import '../profile/profile.dart';
import '../profile/profile_screen.dart';
import '../profile/security_screen.dart';
import '../push/push.dart';
import '../update/update_page.dart';
import '../weight/weight_screen.dart';

/// Asosiy qobiq: to'rt bo'lim va o'rtada bosh barmoq yetadigan "+" tugmasi.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 0;

  DateTime? _profileTappedAt;

  /// Bo'lim birinchi ochilganda quriladi, keyin holati saqlanadi.
  final _visited = <int>{0};

  late final StreamSubscription<String?> _inside;
  StreamSubscription<String?>? _links;
  StreamSubscription<PushMessage>? _messages;
  StreamSubscription<String>? _tokens;

  /// Xabardan ochilganda oshadi: "Bugun" o'tgan kunda qolib ketmasin.
  int _todayOpened = 0;

  // Ovqat bot yoki saytda ham qo'shiladi: ilovaga qaytilganda yangilanadi
  late final _lifecycle = AppLifecycleListener(
    onResume: () => ref.read(revisionProvider.notifier).bump(),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _inside = ref.read(linksProvider).stream.listen(_openLink);
    _offerOnboarding();
    _startPush();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _inside.cancel();
    _links?.cancel();
    _messages?.cancel();
    _tokens?.cancel();
    super.dispose();
  }

  /// Profil to'ldirilmagan bo'lsa so'rovnoma bir marta o'zi ochiladi.
  Future<void> _offerOnboarding() async {
    final Profile profile;
    final sub = ref.listenManual(profileProvider, (_, _) {});
    try {
      profile = await ref.read(profileProvider.future);
    } catch (_) {
      return;
    } finally {
      sub.close();
    }
    if (!mounted || profile.complete) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => OnboardingScreen(profile: profile),
      ),
    );
  }

  /// Push ishlamasa ham ilova odatdagidek davom etadi.
  Future<void> _startPush() async {
    final push = ref.read(pushProvider);
    if (push == null || !await push.start() || !mounted) return;
    _links = push.openedLinks.listen(_openLink);
    _messages = push.messages.listen(_showMessage);
    try {
      _openLink(await push.initialLink());
      if (!await push.askPermission() || !mounted) return;
      final tokens = ref.read(pushTokensProvider);
      _tokens = push.tokenChanges.listen(tokens.save);
      // Server tokenni bilsa, qayta yuborilmaydi: almashsa yuqorida ushlanadi
      if (!(ref.read(authProvider).value?.pushTokenRequired ?? false)) return;
      final token = await push.token();
      // Token olinguncha odam hisobdan chiqqan bo'lishi mumkin
      if (token != null && mounted) await tokens.save(token);
    } catch (e) {
      debugPrint('Push: $e');
    }
  }

  /// Ilova ochiq turganda kelgan xabar pastda qisqa ko'rinadi, 🔔 soni oshadi.
  void _showMessage(PushMessage message) {
    if (!mounted) return;
    ref.invalidate(unreadProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          persist: false,
          content: Text(
            [message.title, message.body].where((s) => s.isNotEmpty).join('\n'),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
          ),
          action: SnackBarAction(
            label: 'Ochish',
            onPressed: () => _openLink(message.link ?? '/notifications'),
          ),
        ),
      );
  }

  /// Bosilgan xabarning sahifasi. Notanish havolada ilova shunchaki ochiladi.
  void _openLink(String? link) {
    final (tab, page) = switch (Uri.tryParse(link ?? '')?.path) {
      '/' || '/today' => (0, null),
      '/history' => (1, null),
      '/weight' => (2, null),
      '/profile' => (3, null),
      '/profile/security' => (3, const SecurityScreen()),
      '/android' => (3, const UpdatePage()),
      '/notifications' => (_tab, const NotificationsScreen()),
      _ => (null, null),
    };
    if (!mounted || tab == null) return;
    Navigator.popUntil(context, (route) => route.isFirst);
    setState(() {
      _tab = tab;
      _visited.add(tab);
      if (tab == 0) _todayOpened++;
    });
    if (page != null) {
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
    }
  }

  /// Admin "Profil" ni ikki marta bossa, panel ochiladi. `onDoubleTap`
  /// ishlatilmaydi: u har bir oddiy bosishni ham kechiktiradi.
  void _select(int tab) {
    final now = clock.now();
    final last = _profileTappedAt;
    final twice =
        tab == 3 &&
        last != null &&
        now.difference(last) < const Duration(milliseconds: 400);
    _profileTappedAt = tab == 3 && !twice ? now : null;
    _go(tab);
    if (twice && (ref.read(authProvider).value?.isAdmin ?? false)) {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const AdminScreen()),
      );
    }
  }

  void _go(int tab) {
    HapticFeedback.selectionClick();
    setState(() {
      _tab = tab;
      _visited.add(tab);
    });
  }

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      TodayScreen(key: ValueKey(_todayOpened), onSetTarget: () => _go(3)),
      const HistoryScreen(),
      const WeightScreen(),
      const ProfileScreen(),
    ];
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(0);
      },
      child: Scaffold(
        // Kontent suzuvchi shisha panel ostidan o'tadi
        extendBody: liquidGlass,
        body: IndexedStack(
          index: _tab,
          children: [
            for (var i = 0; i < screens.length; i++)
              _visited.contains(i) ? screens[i] : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: _BottomBar(
          selected: _tab,
          onSelect: _select,
          onAdd: () => showAddMeal(context, ref),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.selected,
    required this.onSelect,
    required this.onAdd,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    if (liquidGlass) {
      return GlassTabs(
        selected: selected,
        onSelect: onSelect,
        items: [
          (
            icon: Icon(AppIcons.todayOutlined),
            activeIcon: Icon(AppIcons.today),
            label: 'Bugun',
          ),
          (
            icon: Icon(AppIcons.barChartOutlined),
            activeIcon: Icon(AppIcons.barChart),
            label: 'Tarix',
          ),
          (
            icon: Icon(AppIcons.monitorWeightOutlined),
            activeIcon: Icon(AppIcons.monitorWeight),
            label: 'Vazn',
          ),
          (
            icon: UpdateBadge(child: Icon(AppIcons.personOutline)),
            activeIcon: UpdateBadge(child: Icon(AppIcons.person)),
            label: 'Profil',
          ),
        ],
        action: const AddMealButton(),
      );
    }
    final c = context.colors;
    Widget item(int index, IconData icon, IconData active, String label) {
      final on = index == selected;
      final color = on ? c.link : c.inkMuted;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            onTap: () => onSelect(index),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  if (index == 3)
                    UpdateBadge(child: Icon(on ? active : icon, color: color))
                  else
                    Icon(on ? active : icon, color: color),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelSmall!.copyWith(
                      color: color,
                      fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: Theme.of(context).bottomSheetTheme.backgroundColor,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              item(0, AppIcons.todayOutlined, AppIcons.today, 'Bugun'),
              item(1, AppIcons.barChartOutlined, AppIcons.barChart, 'Tarix'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: IconButton.filled(
                  tooltip: "Ovqat qo'shish",
                  onPressed: onAdd,
                  iconSize: 32,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.onAccent,
                    fixedSize: const Size.square(56),
                  ),
                  icon: Icon(AppIcons.add),
                ),
              ),
              item(
                2,
                AppIcons.monitorWeightOutlined,
                AppIcons.monitorWeight,
                'Vazn',
              ),
              item(3, AppIcons.personOutline, AppIcons.person, 'Profil'),
            ],
          ),
        ),
      ),
    );
  }
}
