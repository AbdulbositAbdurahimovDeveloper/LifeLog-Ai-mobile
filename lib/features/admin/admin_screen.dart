import 'package:material_ui/material_ui.dart';

import 'ai_tab.dart';
import 'journal_tab.dart';
import 'stats_tab.dart';
import 'users_tab.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: switch (_tab) {
      0 => const UsersTab(),
      1 => const StatsTab(),
      2 => const AiTab(),
      _ => const JournalTab(),
    },
    bottomNavigationBar: NavigationBar(
      backgroundColor: Theme.of(context).bottomSheetTheme.backgroundColor,
      selectedIndex: _tab,
      onDestinationSelected: (i) => setState(() => _tab = i),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.people_outline),
          label: 'Odamlar',
        ),
        NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Statistika'),
        NavigationDestination(icon: Icon(Icons.memory), label: 'AI model'),
        NavigationDestination(icon: Icon(Icons.history), label: 'Jurnal'),
      ],
    ),
  );
}
