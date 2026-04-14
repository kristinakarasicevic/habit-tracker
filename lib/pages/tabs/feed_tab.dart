import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:habit_tracker/pages/tabs/components/find_friends_page.dart';
import 'package:habit_tracker/pages/tabs/components/friend_profile_page.dart';
import 'package:habit_tracker/pages/tabs/components/habit_log_view.dart';
import 'package:habit_tracker/services/social_service.dart';

class FeedTab extends StatefulWidget {
  final String? currentUserId;
  final SocialService socialService;

  const FeedTab({
    super.key,
    required this.currentUserId,
    required this.socialService,
  });

  @override
  State<FeedTab> createState() => FeedTabState();
}

class FeedTabState extends State<FeedTab> {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        buildFindFriendsButton(context),
        const SizedBox(height: 12),
        buildFriendResultsSection(context),
      ],
    );
  }

  Widget buildFindFriendsButton(BuildContext context) {
    final currentUserId = widget.currentUserId;
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Find Friends',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              currentUserId == null
                  ? 'Log in to discover other users and manage friend requests.'
                  : 'Open the user list to send friend requests and answer incoming ones.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: currentUserId == null
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => FindFriendsPage(
                          currentUserId: currentUserId,
                          socialService: widget.socialService,
                        ),
                      ),
                    ),
              icon: const Icon(Icons.person_search),
              label: const Text('Find Friends'),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildFriendResultsSection(BuildContext context) {
    final currentUserId = widget.currentUserId;
    if (currentUserId == null) {
      return buildFriendsMessageCard(
        context,
        title: 'Friend Activity',
        message: 'Log in to see your friends and their latest habit results.',
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('Users')
          .doc(currentUserId)
          .snapshots(),
      builder: (context, currentUserSnapshot) {
        if (currentUserSnapshot.hasError) {
          return buildFriendsMessageCard(
            context,
            title: 'Friend Activity',
            message: 'Failed to load your friends.',
          );
        }

        if (!currentUserSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final currentUserData =
            currentUserSnapshot.data?.data() ?? <String, dynamic>{};
        final friendIds =
            (currentUserData['friends'] as List<dynamic>? ?? <dynamic>[])
                .map((friend) => friend.toString())
                .toSet();

        if (friendIds.isEmpty) {
          return buildFriendsMessageCard(
            context,
            title: 'Friend Activity',
            message: 'Add friends to see their daily and weekly habit results.',
          );
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('Users').snapshots(),
          builder: (context, usersSnapshot) {
            if (usersSnapshot.hasError) {
              return buildFriendsMessageCard(
                context,
                title: 'Friend Activity',
                message: 'Failed to load friend profiles.',
              );
            }

            if (!usersSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final friendDocs =
                usersSnapshot.data!.docs
                    .where((doc) => friendIds.contains(doc.id))
                    .toList()
                  ..sort((a, b) {
                    final aName = (a.data()['name'] as String? ?? '').trim();
                    final bName = (b.data()['name'] as String? ?? '').trim();
                    return aName.compareTo(bName);
                  });

            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('Habits')
                  .snapshots(),
              builder: (context, habitsSnapshot) {
                if (habitsSnapshot.hasError) {
                  return buildFriendsMessageCard(
                    context,
                    title: 'Friend Activity',
                    message: 'Failed to load friend habits.',
                  );
                }

                if (!habitsSnapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('HabitLogs')
                      .snapshots(),
                  builder: (context, logsSnapshot) {
                    if (logsSnapshot.hasError) {
                      return buildFriendsMessageCard(
                        context,
                        title: 'Friend Activity',
                        message: 'Failed to load friend activity.',
                      );
                    }

                    if (!logsSnapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final now = DateTime.now();
                    final today = DateTime(now.year, now.month, now.day);
                    final weekStart = today.subtract(const Duration(days: 6));
                    final totalHabitsByUser = <String, int>{};
                    final completedTodayByUser = <String, int>{};
                    final weeklyCompletionsByUser = <String, int>{};

                    for (final habitDoc in habitsSnapshot.data!.docs) {
                      final habitUserId = habitDoc.data()['userId'] as String?;
                      if (habitUserId != null &&
                          friendIds.contains(habitUserId)) {
                        totalHabitsByUser[habitUserId] =
                            (totalHabitsByUser[habitUserId] ?? 0) + 1;
                      }
                    }

                    for (final logDoc in logsSnapshot.data!.docs) {
                      final log = HabitLogView.fromMap(logDoc.data());
                      if (!friendIds.contains(log.userId) || !log.completed) {
                        continue;
                      }

                      final logDay = DateTime(
                        log.date.year,
                        log.date.month,
                        log.date.day,
                      );

                      if (logDay == today) {
                        completedTodayByUser[log.userId] =
                            (completedTodayByUser[log.userId] ?? 0) + 1;
                      }

                      if (!logDay.isBefore(weekStart) &&
                          !logDay.isAfter(today)) {
                        weeklyCompletionsByUser[log.userId] =
                            (weeklyCompletionsByUser[log.userId] ?? 0) + 1;
                      }
                    }

                    if (friendDocs.isEmpty) {
                      return buildFriendsMessageCard(
                        context,
                        title: 'Friend Activity',
                        message: 'Your friends could not be found.',
                      );
                    }

                    return Column(
                      children: friendDocs.map((friendDoc) {
                        final friendData = friendDoc.data();
                        final friendId = friendDoc.id;
                        final friendPhotoUrl =
                            friendData['profileImageUrl']
                                as String?; // link slike

                        final rawName = (friendData['name'] as String? ?? '')
                            .trim();
                        final friendName = rawName.isNotEmpty
                            ? rawName
                            : 'Unnamed user';
                        final totalHabits = totalHabitsByUser[friendId] ?? 0;
                        final completedToday =
                            completedTodayByUser[friendId] ?? 0;
                        final weeklyCompleted =
                            weeklyCompletionsByUser[friendId] ?? 0;
                        final progress = totalHabits == 0
                            ? 0.0
                            : (completedToday / totalHabits).clamp(0.0, 1.0);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => FriendProfilePage(
                                    currentUserId: currentUserId,
                                    friendUserId: friendId,
                                    socialService: widget.socialService,
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: Theme.of(
                                            context,
                                          ).colorScheme.primaryContainer,
                                          // ako postoji url, prikaze sliku
                                          backgroundImage:
                                              friendPhotoUrl != null &&
                                                  friendPhotoUrl.isNotEmpty
                                              ? NetworkImage(friendPhotoUrl)
                                              : null,
                                          // ako ne postoji url prikaze inicijale imena
                                          child:
                                              (friendPhotoUrl == null ||
                                                  friendPhotoUrl.isEmpty)
                                              ? Text(
                                                  (friendName.isNotEmpty
                                                          ? friendName
                                                          : 'U')
                                                      .substring(0, 1)
                                                      .toUpperCase(),
                                                  style: TextStyle(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onPrimaryContainer,
                                                  ),
                                                )
                                              : null,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            friendName,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        const Icon(Icons.chevron_right),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      totalHabits == 0
                                          ? 'No habits created yet.'
                                          : 'Completed $completedToday/$totalHabits habits today.',
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Completed habits in the last 7 days: $weeklyCompleted',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 10),
                                    LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 8,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget buildFriendsMessageCard(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(message),
          ],
        ),
      ),
    );
  }
}
