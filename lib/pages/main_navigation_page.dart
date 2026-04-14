import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:habit_tracker/pages/tabs/feed_tab.dart';
import 'package:habit_tracker/pages/tabs/habits_tab.dart';
import 'package:habit_tracker/pages/tabs/notifications_tab.dart';
import 'package:habit_tracker/pages/tabs/profile_tab.dart';
import 'package:habit_tracker/services/app_notification_service.dart';
import 'package:habit_tracker/services/firestore_habit_service.dart';
import 'package:habit_tracker/services/local_guest_habit_service.dart';
import 'package:habit_tracker/services/social_service.dart';

class MainNavigationPage extends StatefulWidget {
  const MainNavigationPage({super.key});

  @override
  State<MainNavigationPage> createState() => _MainNavigationPageState();
}

class _MainNavigationPageState extends State<MainNavigationPage> {
  int _selectedIndex = 0;
  final FirestoreHabitService _habitService = FirestoreHabitService();
  final LocalGuestHabitService _localGuestHabitService =
      LocalGuestHabitService();
  final SocialService _socialService = SocialService();
  final GlobalKey<HabitsTabState> _habitsTabKey = GlobalKey<HabitsTabState>();

  // Assume current userId is available from auth/session.
  String? _currentUserId;

  final List<_TabConfig> _tabs = const [
    _TabConfig(title: 'Feed'),
    _TabConfig(title: 'My Habits'),
    _TabConfig(title: 'Notifications'),
    _TabConfig(title: 'Profile'),
  ];

  @override
  void initState() {
    super.initState();
    _currentUserId = FirebaseAuth.instance.currentUser?.uid;
    AppNotificationService.instance.bindToUser(_currentUserId);
  }

  Future<void> _handleAuthChanged(
    String? userId,
    bool migrateGuestHabits,
  ) async {
    setState(() => _currentUserId = userId);
    await AppNotificationService.instance.bindToUser(userId);
    if (userId != null && migrateGuestHabits) {
      await _habitsTabKey.currentState?.migrateGuestHabitsToCloud(userId);
    }
  }

  @override
  void dispose() {
    AppNotificationService.instance.dispose();
    super.dispose();
  }

  Future<void> _openAddHabitForm() async {
    await _habitsTabKey.currentState?.openAddHabitDialog();
  }

  @override
  Widget build(BuildContext context) {
    final currentTab = _tabs[_selectedIndex];

    return Scaffold(
      appBar: AppBar(title: Text(currentTab.title)),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            FeedTab(
              currentUserId: _currentUserId,
              socialService: _socialService,
            ),
            HabitsTab(
              key: _habitsTabKey,
              userId: _currentUserId,
              service: _habitService,
              socialService: _socialService,
              localGuestHabitService: _localGuestHabitService,
            ),
            NotificationsTab(
              currentUserId: _currentUserId,
              socialService: _socialService,
            ),
            ProfileTab(
              currentUserId: _currentUserId,
              onAuthChanged: _handleAuthChanged,
            ),
          ],
        ),
      ),
      floatingActionButton: _selectedIndex == 1
          ? FloatingActionButton.extended(
              onPressed: _openAddHabitForm,
              icon: const Icon(Icons.add),
              label: const Text('Add Habit'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dynamic_feed_outlined),
            selectedIcon: Icon(Icons.dynamic_feed),
            label: 'Feed',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_rtl_outlined),
            selectedIcon: Icon(Icons.checklist_rtl),
            label: 'Habits',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_none),
            selectedIcon: Icon(Icons.notifications),
            label: 'Notifications',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _TabConfig {
  final String title;

  const _TabConfig({required this.title});
}
