
import 'package:flutter/material.dart';

class NavigationScreen extends StatefulWidget {
  final Widget homePage;
  final Widget libraryPage;
  final Widget favoritesPage;
  final Widget settingsPage;
  final Widget statisticsPage;


  const NavigationScreen({
    super.key,
    required this.homePage,
    required this.libraryPage,
    required this.favoritesPage,
    required this.settingsPage,
    required this.statisticsPage,
  });

  @override
  State<NavigationScreen> createState() =>
      _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  int selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      widget.homePage,
      widget.libraryPage,
      widget.favoritesPage,
      widget.settingsPage,
      widget.statisticsPage,
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF12111A),
      body: IndexedStack(
        index: selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        height: 72,
        backgroundColor: const Color(0xFF211D30),
        indicatorColor: const Color(0xFF39245B),
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        labelBehavior:
        NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(
              Icons.home,
              color: Color(0xFFB99AFF),
            ),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_esports_outlined),
            selectedIcon: Icon(
              Icons.sports_esports,
              color: Color(0xFFB99AFF),
            ),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            selectedIcon: Icon(
              Icons.favorite,
              color: Color(0xFFB99AFF),
            ),
            label: 'Favorites',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(
              Icons.settings,
              color: Color(0xFFB99AFF),
            ),
            label: 'Settings',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(
              Icons.bar_chart,
              color: Color(0xFFB99AFF),
            ),
            label: 'Statistics',
          ),
        ],
      ),
    );
  }
}
