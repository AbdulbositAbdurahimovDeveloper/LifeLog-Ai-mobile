import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/platform.dart';
import '../../core/glass.dart';
import 'ai_tab.dart';
import 'announce_tab.dart';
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

  void _select(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (AppIcons.peopleOutline, 'Odamlar'),
      (AppIcons.barChart, 'Statistika'),
      (AppIcons.memory, 'AI model'),
      (AppIcons.campaign, "E'lon"),
      (AppIcons.history, 'Jurnal'),
    ];
    return Scaffold(
      extendBody: liquidGlass,
      body: switch (_tab) {
        0 => const UsersTab(),
        1 => const StatsTab(),
        2 => const AiTab(),
        3 => const AnnounceTab(),
        _ => const JournalTab(),
      },
      bottomNavigationBar: liquidGlass
          ? GlassTabs(
              selected: _tab,
              onSelect: _select,
              items: [
                for (final (icon, label) in tabs)
                  (icon: Icon(icon), activeIcon: Icon(icon), label: label),
              ],
            )
          : NavigationBar(
              backgroundColor: Theme.of(context)
                  .bottomSheetTheme
                  .backgroundColor,
              selectedIndex: _tab,
              onDestinationSelected: _select,
              destinations: [
                for (final (icon, label) in tabs)
                  NavigationDestination(icon: Icon(icon), label: label),
              ],
            ),
    );
  }
}
