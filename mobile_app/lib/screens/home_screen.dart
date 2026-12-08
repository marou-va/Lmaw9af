import 'package:flutter/material.dart';
import 'client_explore_screen.dart';
import 'client_requests_screen.dart';
import 'artisan_workspace_screen.dart';
import '../i18n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../models/models.dart';
import 'account_screen.dart';
import 'provider_profile_screen.dart';
import '../services/api_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isProvider = ApiService.currentUser?.role == UserRole.provider;
    final providerProfile = ApiService.currentProviderProfile;
    if (isProvider && providerProfile != null && !providerProfile.profileCompleted) {
      return Directionality(
        textDirection: AppI18n.textDirection,
        child: ProviderProfileScreen(
          isInitialCompletion: true,
          onProfileCompleted: () {
            if (mounted) setState(() {});
          },
        ),
      );
    }
    final screens = isProvider
        ? const <Widget>[ArtisanWorkspaceScreen(), ProviderProfileScreen()]
        : const <Widget>[ClientExploreScreen(), ClientRequestsScreen(), AccountScreen()];
    final items = isProvider
        ? <BottomNavigationBarItem>[
            BottomNavigationBarItem(
              icon: const Icon(Icons.inbox_outlined),
              label: AppI18n.navArtisanRequests,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.account_circle_outlined),
              label: AppI18n.navArtisanProfile,
            ),
          ]
        : <BottomNavigationBarItem>[
            BottomNavigationBarItem(
              icon: const Icon(Icons.search_rounded),
              label: AppI18n.navExplore,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.assignment_outlined),
              label: AppI18n.navRequests,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.account_circle_outlined),
              label: AppI18n.navProfile,
            ),
          ];
    if (_currentIndex >= screens.length) _currentIndex = 0;
    return Directionality(
      textDirection: AppI18n.textDirection,
      child: Scaffold(
        body: screens[_currentIndex],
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
          items: items,
        ),
      ),
    );
  }
}
