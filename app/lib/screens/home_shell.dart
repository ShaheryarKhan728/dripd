import 'package:material_ui/material_ui.dart';

import 'calendar_screen.dart';
import 'closet_screen.dart';
import 'outfits_screen.dart';
import 'today_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _tab, children: const [
          TodayScreen(),
          ClosetScreen(),
          OutfitsScreen(),
          CalendarScreen(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.wb_sunny_outlined), label: 'Today'),
            NavigationDestination(icon: Icon(Icons.checkroom_outlined), label: 'Closet'),
            NavigationDestination(icon: Icon(Icons.style_outlined), label: 'Outfits'),
            NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Calendar'),
          ],
        ),
      );
}
