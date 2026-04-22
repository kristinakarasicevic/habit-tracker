import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:habit_tracker/services/social_service.dart';
import 'package:habit_tracker/utils/admin_config.dart';

class FindFriendsPage extends StatefulWidget {
  final String currentUserId;
  final SocialService socialService;

  const FindFriendsPage({
    super.key,
    required this.currentUserId,
    required this.socialService,
  });

  @override
  State<FindFriendsPage> createState() => FindFriendsPageState();
}

class FindFriendsPageState extends State<FindFriendsPage> {
  final Set<String> _pendingRequestUserIds = <String>{};
  final Set<String> _pendingResponseRequestIds = <String>{};

  Future<void> sendFriendRequest(String friendUserId) async {
    setState(() => _pendingRequestUserIds.add(friendUserId));
    try {
      final senderName =
          (FirebaseAuth.instance.currentUser?.displayName ?? '')
              .trim()
              .isNotEmpty
          ? FirebaseAuth.instance.currentUser!.displayName!.trim()
          : 'Someone';
      await widget.socialService.sendFriendRequest(
        senderId: widget.currentUserId,
        receiverId: friendUserId,
        senderName: senderName,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Friend request sent.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send friend request: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _pendingRequestUserIds.remove(friendUserId));
      }
    }
  }

  Future<void> respondToFriendRequest({
    required String requestId,
    required bool accept,
  }) async {
    setState(() => _pendingResponseRequestIds.add(requestId));
    try {
      final receiverName =
          (FirebaseAuth.instance.currentUser?.displayName ?? '')
              .trim()
              .isNotEmpty
          ? FirebaseAuth.instance.currentUser!.displayName!.trim()
          : 'A user';
      await widget.socialService.respondToFriendRequest(
        requestId: requestId,
        receiverId: widget.currentUserId,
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
        setState(() => _pendingResponseRequestIds.remove(requestId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Find Friends')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('Users')
            .doc(widget.currentUserId)
            .snapshots(),
        builder: (context, currentUserSnapshot) {
          if (currentUserSnapshot.hasError) {
            return buildCenteredMessage('Failed to load your friend list.');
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

          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('Users').snapshots(),
            builder: (context, usersSnapshot) {
              if (usersSnapshot.hasError) {
                return buildCenteredMessage('Failed to load users.');
              }
              if (!usersSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final users =
                  usersSnapshot.data!.docs
                      .where(
                        (doc) =>
                            doc.id != widget.currentUserId &&
                            !isAdminUserData(doc.data()),
                      )
                      .toList()
                    ..sort((a, b) {
                      final aName = (a.data()['name'] as String? ?? '').trim();
                      final bName = (b.data()['name'] as String? ?? '').trim();
                      return aName.compareTo(bName);
                    });

              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('FriendRequests')
                    .snapshots(),
                builder: (context, requestsSnapshot) {
                  if (requestsSnapshot.hasError) {
                    return buildCenteredMessage(
                      'Failed to load friend requests.',
                    );
                  }
                  if (!requestsSnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final outgoingRequests = <String>{};
                  final incomingRequestsBySender = <String, String>{};

                  for (final requestDoc in requestsSnapshot.data!.docs) {
                    final request = requestDoc.data();
                    if ((request['status'] as String? ?? '') != 'pending') {
                      continue;
                    }
                    final senderId = request['senderId'] as String? ?? '';
                    final receiverId = request['receiverId'] as String? ?? '';
                    if (senderId == widget.currentUserId) {
                      outgoingRequests.add(receiverId);
                    } else if (receiverId == widget.currentUserId) {
                      incomingRequestsBySender[senderId] = requestDoc.id;
                    }
                  }

                  if (users.isEmpty) {
                    return buildCenteredMessage(
                      'There are no other users yet.',
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: users.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final userDoc = users[index];
                      final data = userDoc.data();
                      final userId = userDoc.id;
                      final displayName = (data['name'] as String? ?? '')
                          .trim();
                      final userPhotoUrl =
                          data['profileImageUrl'] as String?; // link slike
                      final isFriend = friendIds.contains(userId);
                      final outgoingRequest = outgoingRequests.contains(userId);
                      final incomingRequestId =
                          incomingRequestsBySender[userId];
                      final isSending = _pendingRequestUserIds.contains(userId);
                      final isResponding =
                          incomingRequestId != null &&
                          _pendingResponseRequestIds.contains(
                            incomingRequestId,
                          );

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primaryContainer,
                                // ako postoji url, prikaze sliku
                                backgroundImage:
                                    userPhotoUrl != null &&
                                        userPhotoUrl.isNotEmpty
                                    ? NetworkImage(userPhotoUrl)
                                    : null,
                                // ako ne postoji url prikaze inicijale imena
                                child:
                                    (userPhotoUrl == null ||
                                        userPhotoUrl.isEmpty)
                                    ? Text(
                                        (displayName.isNotEmpty
                                                ? displayName
                                                : 'U')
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
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  displayName.isNotEmpty
                                      ? displayName
                                      : 'Unnamed user',
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                              if (isFriend)
                                const Chip(label: Text('Friends'))
                              else if (incomingRequestId != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    FilledButton(
                                      onPressed: isResponding
                                          ? null
                                          : () => respondToFriendRequest(
                                              requestId: incomingRequestId,
                                              accept: true,
                                            ),
                                      child: Text(
                                        isResponding ? 'Working...' : 'Accept',
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton(
                                      onPressed: isResponding
                                          ? null
                                          : () => respondToFriendRequest(
                                              requestId: incomingRequestId,
                                              accept: false,
                                            ),
                                      child: const Text('Decline'),
                                    ),
                                  ],
                                )
                              else if (outgoingRequest)
                                const Chip(label: Text('Requested'))
                              else
                                FilledButton(
                                  onPressed: isSending
                                      ? null
                                      : () => sendFriendRequest(userId),
                                  child: Text(isSending ? 'Sending...' : 'Add'),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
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
