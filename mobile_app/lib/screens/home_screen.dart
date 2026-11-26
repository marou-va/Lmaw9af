import 'package:flutter/material.dart';
import 'client_explore_screen.dart';
import 'client_requests_screen.dart';
import 'artisan_workspace_screen.dart';
import 'sedona_analytics_screen.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    ClientExploreScreen(),
    ClientRequestsScreen(),
    ArtisanWorkspaceScreen(),
    SedonaAnalyticsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: AppI18n.textDirection,
      child: Scaffold(
        body: _screens[_currentIndex],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          selectedItemColor: AppColors.emerald,
          unselectedItemColor: AppColors.slate400,
          backgroundColor: Colors.white,
          type: BottomNavigationBarType.fixed,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
          unselectedLabelStyle: const TextStyle(fontSize: 11),
          onTap: (idx) {
            setState(() => _currentIndex = idx);
          },
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.search_rounded),
              label: AppI18n.navExplore,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.assignment_outlined),
              label: AppI18n.navRequests,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.handyman_outlined),
              label: AppI18n.navArtisan,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.hub_outlined),
              label: AppI18n.navSedona,
            ),
          ],
        ),
      ),
    );
  }
}
