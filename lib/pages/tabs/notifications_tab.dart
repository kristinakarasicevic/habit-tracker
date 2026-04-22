import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:habit_tracker/pages/tabs/components/login_link_text.dart';
import 'package:habit_tracker/services/challenge_service.dart';
import 'package:habit_tracker/services/social_service.dart';

class NotificationsTab extends StatefulWidget {
  final String? currentUserId;
  final SocialService socialService;
  final ChallengeService challengeService;
  final VoidCallback? onLoginRequested;

  const NotificationsTab({
    super.key,
    required this.currentUserId,
    required this.socialService,
    required this.challengeService,
    this.onLoginRequested,
  });

  @override
  State<NotificationsTab> createState() => NotificationsTabState();
}

class NotificationsTabState extends State<NotificationsTab> {
  final Set<String> _pendingRequestActions = <String>{};
  final Set<String> _pendingChallengeInviteActions = <String>{};

  Future<void> handleFriendRequest(
    Map<String, dynamic> notificationData,
    bool accept,
  ) async {
    final currentUserId = widget.currentUserId;
    if (currentUserId == null) return;

    final requestId = notificationData['friendRequestId'] as String? ?? '';
    if (requestId.isEmpty) return;

    setState(() => _pendingRequestActions.add(requestId));
    try {
      final receiverName =
          (FirebaseAuth.instance.currentUser?.displayName ?? '')
              .trim()
              .isNotEmpty
          ? FirebaseAuth.instance.currentUser!.displayName!.trim()
          : 'A user';
      await widget.socialService.respondToFriendRequest(
        requestId: requestId,
        receiverId: currentUserId,
        receiverName: receiverName,
        accept: accept,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept ? 'Friend request accepted.' : 'Friend request declined.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to handle friend request: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _pendingRequestActions.remove(requestId));
      }
    }
  }

  Future<void> handleChallengeInvite(
    Map<String, dynamic> notificationData,
    bool accept,
  ) async {
    final currentUserId = widget.currentUserId;
    if (currentUserId == null) return;

    final inviteId = notificationData['challengeInviteId'] as String? ?? '';
    if (inviteId.isEmpty) return;

    setState(() => _pendingChallengeInviteActions.add(inviteId));
    try {
      await widget.challengeService.respondToChallengeInvite(
        inviteId: inviteId,
        userId: currentUserId,
        accept: accept,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept ? 'Challenge invite accepted.' : 'Challenge invite declined.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to handle challenge invite: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _pendingChallengeInviteActions.remove(inviteId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = widget.currentUserId;
    if (currentUserId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onLoginRequested != null)
                LoginLinkText(
                  prefix: '',
                  suffix:
                      ' to receive notifications and manage friend requests.',
                  onTap: widget.onLoginRequested!,
                )
              else
                const Text(
                  'Log in to receive notifications and manage friend requests.',
                  textAlign: TextAlign.center,
                ),
            ],
          ),
        ),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('Notifications')
          .where('targetUserId', isEqualTo: currentUserId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load notifications.\n${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final notifications = [...?snapshot.data?.docs]
          ..removeWhere(
            (doc) => (doc.data()['type'] as String? ?? '').trim() == 'habit_completed',
          )
          ..sort((a, b) {
            final aCreatedAt = a.data()['createdAt'];
            final bCreatedAt = b.data()['createdAt'];
            final aDate = aCreatedAt is Timestamp
                ? aCreatedAt.toDate()
                : DateTime.fromMillisecondsSinceEpoch(0);
            final bDate = bCreatedAt is Timestamp
                ? bCreatedAt.toDate()
                : DateTime.fromMillisecondsSinceEpoch(0);
            return bDate.compareTo(aDate);
          });

        if (notifications.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No notifications yet.\nFriend requests and friend activity will appear here.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('FriendRequests')
              .snapshots(),
          builder: (context, requestsSnapshot) {
            if (requestsSnapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load friend request state.\n${requestsSnapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (requestsSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final requestStatusById = <String, String>{};
            for (final requestDoc in requestsSnapshot.data?.docs ?? const []) {
              final data = requestDoc.data();
              requestStatusById[requestDoc.id] =
                  (data['status'] as String? ?? '').trim();
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              itemCount: notifications.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final notificationDoc = notifications[index];
                final data = notificationDoc.data();
                final type = (data['type'] as String? ?? '').trim();
                final title = (data['title'] as String? ?? '').trim();
                final body = (data['body'] as String? ?? '').trim();
                final read = data['read'] as bool? ?? false;
                final createdAt = data['createdAt'];
                final requestId = data['friendRequestId'] as String? ?? '';
                final challengeInviteId =
                    data['challengeInviteId'] as String? ?? '';
                final isPendingAction = _pendingRequestActions.contains(
                  requestId,
                );
                final isPendingChallengeAction =
                    _pendingChallengeInviteActions.contains(challengeInviteId);
                final liveRequestStatus = requestStatusById[requestId] ?? '';
                final canRespond =
                    type == 'friend_request' && liveRequestStatus == 'pending';
                final inviteStatus = (data['inviteStatus'] as String? ?? '').trim();
                final canRespondToChallenge =
                    type == 'challenge_invite' && inviteStatus == 'pending';

                return Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: read
                        ? null
                        : () => widget.socialService.markNotificationAsRead(
                            notificationDoc.id,
                          ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _notificationIcon(type),
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  title.isNotEmpty ? title : 'Notification',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                              if (!read)
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            body.isNotEmpty
                                ? body
                                : 'You have a new notification.',
                          ),
                          if (createdAt is Timestamp) ...[
                            const SizedBox(height: 8),
                            Text(
                              _formatNotificationDate(createdAt.toDate()),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                          if (canRespond) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                FilledButton(
                                  onPressed: isPendingAction
                                      ? null
                                      : () => handleFriendRequest(data, true),
                                  child: Text(
                                    isPendingAction ? 'Working...' : 'Accept',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: isPendingAction
                                      ? null
                                      : () => handleFriendRequest(data, false),
                                  child: const Text('Decline'),
                                ),
                              ],
                            ),
                          ],
                          if (canRespondToChallenge) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                FilledButton(
                                  onPressed: isPendingChallengeAction
                                      ? null
                                      : () => handleChallengeInvite(data, true),
                                  child: Text(
                                    isPendingChallengeAction
                                        ? 'Working...'
                                        : 'Accept',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: isPendingChallengeAction
                                      ? null
                                      : () => handleChallengeInvite(data, false),
                                  child: const Text('Decline'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  IconData _notificationIcon(String type) {
    switch (type) {
      case 'friend_request':
        return Icons.person_add_alt_1;
      case 'friend_added':
        return Icons.people_alt_outlined;
      case 'habit_completed':
        return Icons.task_alt;
      case 'challenge_invite':
        return Icons.emoji_events_outlined;
      case 'challenge_started':
        return Icons.flag_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  String _formatNotificationDate(DateTime date) {
    final local = date.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final dd = local.day.toString().padLeft(2, '0');
    final mo = local.month.toString().padLeft(2, '0');
    return '$dd.$mo.${local.year}. $hh:$mm';
  }
}
