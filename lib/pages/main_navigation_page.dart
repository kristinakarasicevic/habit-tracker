import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:habit_tracker/models/habit_model.dart';
import 'package:habit_tracker/pages/admin_panel_page.dart';
import 'package:habit_tracker/pages/tabs/calendar_tab.dart';
import 'package:habit_tracker/pages/tabs/challenges_tab.dart';
import 'package:habit_tracker/pages/tabs/feed_tab.dart';
import 'package:habit_tracker/pages/tabs/habits_tab.dart';
import 'package:habit_tracker/pages/tabs/notifications_tab.dart';
import 'package:habit_tracker/pages/tabs/profile_tab.dart';
import 'package:habit_tracker/services/app_notification_service.dart';
import 'package:habit_tracker/services/challenge_service.dart';
import 'package:habit_tracker/services/firestore_habit_service.dart';
import 'package:habit_tracker/services/local_guest_habit_service.dart';
import 'package:habit_tracker/services/social_service.dart';
import 'package:habit_tracker/utils/admin_config.dart';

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
  final ChallengeService _challengeService = ChallengeService();
  final GlobalKey<HabitsTabState> _habitsTabKey = GlobalKey<HabitsTabState>();
  final GlobalKey<ChallengesTabState> _challengesTabKey =
      GlobalKey<ChallengesTabState>();

  // Assume current userId is available from auth/session.
  String? _currentUserId;

  final List<_TabConfig> _tabs = const [
    _TabConfig(title: 'Feed'),
    _TabConfig(title: 'Habits'),
    _TabConfig(title: 'Calendar'),
    _TabConfig(title: 'Challenges'),
  ];

  @override
  void initState() {
    super.initState();
    _currentUserId = FirebaseAuth.instance.currentUser?.uid;
    AppNotificationService.instance.bindToUser(_currentUserId);
    _redirectToAdminIfNeeded();
  }

  Future<void> _handleAuthChanged(
    String? userId,
    bool migrateGuestHabits,
  ) async {
    setState(() {
      _currentUserId = userId;
      if (userId != null) {
        _selectedIndex = 1;
      }
    });
    await AppNotificationService.instance.bindToUser(userId);
    if (await _redirectToAdminIfNeeded()) {
      return;
    }
    if (userId != null && migrateGuestHabits) {
      await _migrateGuestHabitsToCloud(userId);
    }
  }

  Future<bool> _redirectToAdminIfNeeded() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    final userId = currentUser?.uid;
    if (userId == null) return false;

    final userDoc = await FirebaseFirestore.instance
        .collection('Users')
        .doc(userId)
        .get();
    final userData = userDoc.data() ?? <String, dynamic>{};
    final isAdmin = isAdminEmail(currentUser?.email) || isAdminUserData(userData);

    if (!isAdmin || !mounted) return false;

    await FirebaseFirestore.instance.collection('Users').doc(userId).set({
      'uid': userId,
      if ((currentUser?.email ?? '').trim().isNotEmpty)
        'email': currentUser!.email!.trim().toLowerCase(),
      'role': kAdminRole,
      'friends': <String>[],
    }, SetOptions(merge: true));

    if (!mounted) return false;
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AdminPanelPage()),
      (route) => false,
    );
    return true;
  }

  @override
  void dispose() {
    AppNotificationService.instance.dispose();
    super.dispose();
  }

  Future<void> _migrateGuestHabitsToCloud(String userId) async {
    final guestHabits = await _localGuestHabitService.getHabits();
    for (final habit in guestHabits) {
      await _habitService.addHabit(
        userId: userId,
        habit: HabitModel(
          habitId: habit.habitId,
          title: habit.title,
          description: habit.description,
          colorValue: habit.colorValue,
          emoji: habit.emoji,
        ),
      );
    }

    final guestLogs = await _localGuestHabitService.getHabitLogs();
    for (final log in guestLogs) {
      await _habitService.setHabitCompletionForDate(
        userId: userId,
        habitId: log.habitId,
        date: log.date,
        completed: log.completed,
      );
    }

    await _localGuestHabitService.clearHabits();
  }

  Future<void> _openNotificationsPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _TopLevelPage(
          title: 'Notifications',
          child: NotificationsTab(
            currentUserId: _currentUserId,
            socialService: _socialService,
            challengeService: _challengeService,
            onLoginRequested: _openLoginPage,
          ),
        ),
      ),
    );
  }

  Future<void> _openProfilePage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _TopLevelPage(
          title: 'Profile',
          child: ProfileTab(
            currentUserId: _currentUserId,
            onAuthChanged: _handleAuthChanged,
          ),
        ),
      ),
    );
  }

  Future<void> _openLoginPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _TopLevelPage(
          title: 'Login',
          child: ProfileTab(
            currentUserId: _currentUserId,
            onAuthChanged: _handleAuthChanged,
          ),
        ),
      ),
    );
  }

  Future<void> _openAddHabitForm() async {
    await _habitsTabKey.currentState?.openAddHabitDialog();
  }

  Future<void> _openCreateChallengeForm() async {
    await _challengesTabKey.currentState?.openCreateChallengeDialog();
  }

  @override
  Widget build(BuildContext context) {
    final currentTab = _tabs[_selectedIndex];

    return Scaffold(
      appBar: AppBar(
        title: Text(currentTab.title),
        actions: [
          _NotificationsActionButton(
            currentUserId: _currentUserId,
            onPressed: _openNotificationsPage,
          ),
          IconButton(
            tooltip: _currentUserId == null ? 'Login' : 'Profile',
            onPressed: _currentUserId == null ? _openLoginPage : _openProfilePage,
            icon: const Icon(Icons.person_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            FeedTab(
              currentUserId: _currentUserId,
              socialService: _socialService,
              onLoginRequested: _openLoginPage,
            ),
            HabitsTab(
              key: _habitsTabKey,
              userId: _currentUserId,
              service: _habitService,
              socialService: _socialService,
              localGuestHabitService: _localGuestHabitService,
            ),
            CalendarTab(
              userId: _currentUserId,
              service: _habitService,
              localGuestHabitService: _localGuestHabitService,
              onLoginRequested: _openLoginPage,
            ),
            ChallengesTab(
              key: _challengesTabKey,
              currentUserId: _currentUserId,
              challengeService: _challengeService,
              onLoginRequested: _openLoginPage,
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
          : _selectedIndex == 3 && _currentUserId != null
          ? FloatingActionButton.extended(
              onPressed: _openCreateChallengeForm,
              icon: const Icon(Icons.add),
              label: const Text('Create Challenge'),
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
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events),
            label: 'Challenges',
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

class _TopLevelPage extends StatelessWidget {
  final String title;
  final Widget child;

  const _TopLevelPage({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(child: child),
    );
  }
}

class _NotificationsActionButton extends StatelessWidget {
  final String? currentUserId;
  final VoidCallback onPressed;

  const _NotificationsActionButton({
    required this.currentUserId,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final userId = currentUserId;
    if (userId == null) {
      return IconButton(
        tooltip: 'Notifications',
        onPressed: onPressed,
        icon: const Icon(Icons.notifications_none),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('Notifications')
          .where('targetUserId', isEqualTo: userId)
          .where('read', isEqualTo: false)
          .snapshots(),
      builder: (context, snapshot) {
        final unreadCount = (snapshot.data?.docs ?? const [])
            .where(
              (doc) => (doc.data()['type'] as String? ?? '').trim() != 'habit_completed',
            )
            .length;

        return IconButton(
          tooltip: 'Notifications',
          onPressed: onPressed,
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_none),
              if (unreadCount > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.error,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onError,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
