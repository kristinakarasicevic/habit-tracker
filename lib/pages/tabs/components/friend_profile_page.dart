import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:habit_tracker/pages/tabs/components/habit_log_view.dart';
import 'package:habit_tracker/services/social_service.dart';

class FriendProfilePage extends StatefulWidget {
  final String currentUserId;
  final String friendUserId;
  final SocialService socialService;

  const FriendProfilePage({
    super.key,
    required this.currentUserId,
    required this.friendUserId,
    required this.socialService,
  });

  @override
  State<FriendProfilePage> createState() => FriendProfilePageState();
}

class FriendProfilePageState extends State<FriendProfilePage> {
  bool _isRemovingFriend = false;

  Future<void> removeFriend() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove friend'),
        content: const Text('Do you want to remove this friend?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isRemovingFriend = true);
    try {
      await widget.socialService.removeFriend(
        currentUserId: widget.currentUserId,
        friendUserId: widget.friendUserId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Friend removed.')));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to remove friend: $e')));
    } finally {
      if (mounted) {
        setState(() => _isRemovingFriend = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Friend Profile')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('Users')
            .doc(widget.friendUserId)
            .snapshots(),
        builder: (context, friendSnapshot) {
          if (friendSnapshot.hasError) {
            return buildCenteredMessage('Failed to load friend profile.');
          }
          if (!friendSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final friendData = friendSnapshot.data?.data();
          if (friendData == null) {
            return buildCenteredMessage('Friend profile could not be found.');
          }

          final friendName =
              (friendData['name'] as String? ?? '').trim().isNotEmpty
              ? (friendData['name'] as String).trim()
              : 'Unnamed user';
          final friendEmail = (friendData['email'] as String? ?? '').trim();
          final friendPhotoUrl =
              friendData['profileImageUrl'] as String?; // link slike

          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('Habits').snapshots(),
            builder: (context, habitsSnapshot) {
              if (habitsSnapshot.hasError) {
                return buildCenteredMessage('Failed to load friend habits.');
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
                    return buildCenteredMessage(
                      'Failed to load friend activity.',
                    );
                  }
                  if (!logsSnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final totalHabits = habitsSnapshot.data!.docs
                      .where(
                        (doc) => doc.data()['userId'] == widget.friendUserId,
                      )
                      .length;
                  final now = DateTime.now();
                  final today = DateTime(now.year, now.month, now.day);
                  final weekStart = today.subtract(const Duration(days: 6));
                  var completedToday = 0;
                  var weeklyCompleted = 0;

                  for (final logDoc in logsSnapshot.data!.docs) {
                    final log = HabitLogView.fromMap(logDoc.data());
                    if (log.userId != widget.friendUserId || !log.completed) {
                      continue;
                    }

                    final logDay = DateTime(
                      log.date.year,
                      log.date.month,
                      log.date.day,
                    );
                    if (logDay == today) {
                      completedToday++;
                    }
                    if (!logDay.isBefore(weekStart) && !logDay.isAfter(today)) {
                      weeklyCompleted++;
                    }
                  }

                  final progress = totalHabits == 0
                      ? 0.0
                      : (completedToday / totalHabits).clamp(0.0, 1.0);

                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: ListTile(
                          leading: CircleAvatar(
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
                                    (friendName.isNotEmpty ? friendName : 'U')
                                        .substring(0, 1)
                                        .toUpperCase(),
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onPrimaryContainer,
                                    ),
                                  )
                                : null,
                          ),
                          title: Text(friendName),
                          subtitle: Text(
                            friendEmail.isNotEmpty ? friendEmail : 'No email',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Progress',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 12),
                              Text('Total habits: $totalHabits'),
                              const SizedBox(height: 6),
                              Text('Completed today: $completedToday'),
                              const SizedBox(height: 6),
                              Text(
                                'Completed in the last 7 days: $weeklyCompleted',
                              ),
                              const SizedBox(height: 12),
                              LinearProgressIndicator(
                                value: progress,
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _isRemovingFriend ? null : removeFriend,
                        icon: const Icon(Icons.person_remove_outlined),
                        label: Text(
                          _isRemovingFriend ? 'Removing...' : 'Remove Friend',
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget buildCenteredMessage(String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}
