import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:habit_tracker/models/challenge_model.dart';
import 'package:habit_tracker/pages/tabs/components/find_friends_page.dart';
import 'package:habit_tracker/pages/tabs/components/friend_profile_page.dart';
import 'package:habit_tracker/pages/tabs/components/habit_log_view.dart';
import 'package:habit_tracker/pages/tabs/components/login_link_text.dart';
import 'package:habit_tracker/services/social_service.dart';
import 'package:habit_tracker/utils/admin_config.dart';

class FeedTab extends StatefulWidget {
  final String? currentUserId;
  final SocialService socialService;
  final VoidCallback onLoginRequested;

  const FeedTab({
    super.key,
    required this.currentUserId,
    required this.socialService,
    required this.onLoginRequested,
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
        buildChallengeActivitySection(context),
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
                  ? 'Discover other users and manage friend requests.'
                  : 'Open the user list to send friend requests and answer incoming ones.',
            ),
            const SizedBox(height: 16),
            if (currentUserId == null)
              LoginLinkText(
                prefix: '',
                suffix:
                    ' to discover other users and manage friend requests.',
                onTap: widget.onLoginRequested,
                textAlign: TextAlign.left,
              )
            else
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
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
        message: LoginLinkText(
          prefix: '',
          suffix: ' to see your friends and their latest habit results.',
          onTap: widget.onLoginRequested,
          textAlign: TextAlign.left,
        ),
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
              message: const Text('Failed to load your friends.'),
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
            message: const Text(
              'Add friends to see their daily and weekly habit results.',
            ),
          );
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('Users').snapshots(),
          builder: (context, usersSnapshot) {
            if (usersSnapshot.hasError) {
              return buildFriendsMessageCard(
                context,
                title: 'Friend Activity',
                message: const Text('Failed to load friend profiles.'),
              );
            }

            if (!usersSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final friendDocs =
                usersSnapshot.data!.docs
                    .where(
                      (doc) =>
                          friendIds.contains(doc.id) && !isAdminUserData(doc.data()),
                    )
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
                    message: const Text('Failed to load friend habits.'),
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
                        message: const Text('Failed to load friend activity.'),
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
                        message: const Text('Your friends could not be found.'),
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

  Widget buildChallengeActivitySection(BuildContext context) {
    final currentUserId = widget.currentUserId;
    if (currentUserId == null) {
      return buildFriendsMessageCard(
        context,
        title: 'Challenge Activity',
        message: LoginLinkText(
          prefix: '',
          suffix: ' to see when your friends start new challenges.',
          onTap: widget.onLoginRequested,
          textAlign: TextAlign.left,
        ),
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('Users')
          .doc(currentUserId)
          .snapshots(),
      builder: (context, currentUserSnapshot) {
        if (!currentUserSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final currentUserData =
            currentUserSnapshot.data?.data() ?? <String, dynamic>{};
        final friendIds =
            (currentUserData['friends'] as List<dynamic>? ?? <dynamic>[])
                .map((value) => value.toString())
                .toSet();

        if (friendIds.isEmpty) {
          return buildFriendsMessageCard(
            context,
            title: 'Challenge Activity',
            message: const Text(
              'Add friends to see when they start new challenges.',
            ),
          );
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('Challenges').snapshots(),
          builder: (context, challengesSnapshot) {
            if (challengesSnapshot.hasError) {
              return buildFriendsMessageCard(
                context,
                title: 'Challenge Activity',
                message: const Text('Failed to load challenge activity.'),
              );
            }
            if (!challengesSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final friendChallenges = challengesSnapshot.data!.docs
                .map((doc) => ChallengeModel.fromMap(doc.data()))
                .where((challenge) => friendIds.contains(challenge.authorId))
                .toList()
              ..sort((a, b) => b.startDate.compareTo(a.startDate));

            if (friendChallenges.isEmpty) {
              return buildFriendsMessageCard(
                context,
                title: 'Challenge Activity',
                message: const Text('No challenge activity from your friends yet.'),
              );
            }

            return Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Challenge Activity',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...friendChallenges.take(5).map(
                      (challenge) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest
                                .withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.flag_outlined),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${challenge.authorName} started ${challenge.title}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_formatShortDate(challenge.startDate)} - ${_formatShortDate(challenge.endDate)}',
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget buildFriendsMessageCard(
    BuildContext context, {
    required String title,
    required Widget message,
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
            message,
          ],
        ),
      ),
    );
  }
}

String _formatShortDate(DateTime date) {
  final dd = date.day.toString().padLeft(2, '0');
  final mm = date.month.toString().padLeft(2, '0');
  return '$dd.$mm.${date.year}';
}
