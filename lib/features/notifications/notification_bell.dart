import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import 'notifications.dart';
import 'notifications_screen.dart';

/// Sahifa tepasidagi 🔔 va o'qilmaganlar soni.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final count = ref.watch(unreadProvider).value ?? 0;
    return Badge(
      isLabelVisible: count > 0,
      backgroundColor: c.danger,
      textColor: Colors.white,
      offset: const Offset(-2, 0),
      // Soni tugmaning o'zida o'qiladi
      label: ExcludeSemantics(child: Text(count > 99 ? '99+' : '$count')),
      child: IconButton(
        tooltip: count > 0
            ? 'Bildirishnomalar, $count ta yangi'
            : 'Bildirishnomalar',
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
        ),
        style: IconButton.styleFrom(
          backgroundColor: c.card,
          foregroundColor: c.ink,
          fixedSize: const Size.square(44),
          side: BorderSide(color: c.border),
        ),
        icon: Icon(AppIcons.notifications, size: 22),
      ),
    );
  }
}
