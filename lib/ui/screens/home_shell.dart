import 'package:material_ui/material_ui.dart';

import '../../services/updater.dart';
import 'dashboard_screen.dart';
import 'groups_screen.dart';
import 'reports_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  static void goTo(BuildContext context, int index) =>
      context.findAncestorStateOfType<_HomeShellState>()?.go(index);
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;
  bool startVoice = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) Updater.autoCheck(context);
    });
  }

  void go(int i, {bool voice = false}) => setState(() {
        index = i;
        startVoice = voice;
      });

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(onSearch: (voice) => go(1, voice: voice), onTab: go),
      SearchScreen(key: ValueKey('search$startVoice'), startVoice: startVoice),
      const GroupsScreen(),
      const ReportsScreen(),
      const SettingsScreen(),
    ];
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (did, _) {
        if (!did) go(0);
      },
      child: Scaffold(
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: KeyedSubtree(key: ValueKey(index), child: pages[index]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => go(i),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard_rounded), label: 'الرئيسية'),
            NavigationDestination(
                icon: Icon(Icons.person_search_outlined), selectedIcon: Icon(Icons.person_search_rounded), label: 'بحث'),
            NavigationDestination(
                icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups_rounded), label: 'المجموعات'),
            NavigationDestination(
                icon: Icon(Icons.picture_as_pdf_outlined),
                selectedIcon: Icon(Icons.picture_as_pdf_rounded),
                label: 'التقارير'),
            NavigationDestination(
                icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings_rounded), label: 'الإعدادات'),
          ],
        ),
      ),
    );
  }
}
