import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/ui.dart';
import '../notifications/notification_bell.dart';
import 'admin_data.dart';
import 'user_screen.dart';

class JournalTab extends ConsumerStatefulWidget {
  const JournalTab({super.key});

  @override
  ConsumerState<JournalTab> createState() => _JournalTabState();
}

class _JournalTabState extends ConsumerState<JournalTab> {
  int _page = 0;

  @override
  Widget build(BuildContext context) => AppPage(
    actions: const [NotificationBell()],
    title: 'Jurnal',
    onRefresh: () async => ref.read(revisionProvider.notifier).bump(),
    children: [
      Loaded<dynamic>(
        value: ref.watch(adminProvider('/audit?page=$_page&size=20')),
        builder: (data) => AuditList(
          data: data as Json,
          showTarget: true,
          onPage: (p) => setState(() => _page = p),
          onTarget: (id) => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => UserScreen(id: id)),
          ),
        ),
      ),
    ],
  );
}
