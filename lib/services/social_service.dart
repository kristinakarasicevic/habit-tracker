import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:habit_tracker/utils/admin_config.dart';

class SocialService {
  SocialService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _usersRef =>
      _firestore.collection('Users');
  CollectionReference<Map<String, dynamic>> get _notificationsRef =>
      _firestore.collection('Notifications');
  CollectionReference<Map<String, dynamic>> get _friendRequestsRef =>
      _firestore.collection('FriendRequests');

  String buildFriendRequestId(String senderId, String receiverId) {
    final pair = <String>[senderId, receiverId]..sort();
    return '${pair.first}_${pair.last}';
  }

  Future<void> sendFriendRequest({
    required String senderId,
    required String receiverId,
    required String senderName,
  }) async {
    if (senderId == receiverId) {
      //?? da li je ovo uopste postrebno posto do toga ne bi trebalo nikako da dodje, korisnik nema op-ju da posalje sebi request
      throw Exception('You cannot send a friend request to yourself.');
    }

    final requestId = buildFriendRequestId(senderId, receiverId);
    final requestRef = _friendRequestsRef.doc(requestId);
    final senderRef = _usersRef.doc(senderId);
    final receiverRef = _usersRef.doc(receiverId);

    await _firestore.runTransaction((transaction) async {
      final senderSnapshot = await transaction.get(senderRef);
      final receiverSnapshot = await transaction.get(receiverRef);
      final requestSnapshot = await transaction.get(requestRef);

      if (!senderSnapshot.exists || !receiverSnapshot.exists) {
        throw Exception('User profile is missing.');
      }

      if (isAdminUserData(senderSnapshot.data()) ||
          isAdminUserData(receiverSnapshot.data())) {
        throw Exception('Admin cannot participate in friendships.');
      }

      final senderFriends =
          (senderSnapshot.data()?['friends'] as List<dynamic>? ?? <dynamic>[])
              .map((value) => value.toString())
              .toSet();

      if (senderFriends.contains(receiverId)) {
        throw Exception('This user is already your friend.');
      }

      if (requestSnapshot.exists) {
        final existing = requestSnapshot.data() ?? <String, dynamic>{};
        final status = (existing['status'] as String? ?? '').trim();
        final existingSenderId = existing['senderId'] as String? ?? '';
        final existingReceiverId = existing['receiverId'] as String? ?? '';

        if (status == 'pending') {
          if (existingSenderId == senderId &&
              existingReceiverId == receiverId) {
            throw Exception('Friend request already sent.');
          }
          throw Exception('This user has already sent you a friend request.');
        }
      }

      transaction.set(requestRef, {
        'requestId': requestId,
        'senderId': senderId,
        'senderName': senderName,
        'receiverId': receiverId,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    await _createNotification(
      notificationId: 'friend_request_${requestId}_$receiverId',
      targetUserId: receiverId,
      type: 'friend_request',
      title: 'New friend request',
      body: '$senderName sent you a friend request.',
      actorUserId: senderId,
      actorName: senderName,
      friendRequestId: requestId,
    );
  }

  Future<void> respondToFriendRequest({
    required String requestId,
    required String receiverId,
    required String receiverName,
    required bool accept,
  }) async {
    final requestRef = _friendRequestsRef.doc(requestId);
    final requestSnapshot = await requestRef.get();

    if (!requestSnapshot.exists) {
      throw Exception('Friend request does not exist.');
    }

    final requestData = requestSnapshot.data() ?? <String, dynamic>{};
    final senderId = requestData['senderId'] as String? ?? '';
    final currentReceiverId = requestData['receiverId'] as String? ?? '';
    final status = requestData['status'] as String? ?? '';

    if (currentReceiverId != receiverId) {
      throw Exception('You cannot manage this friend request.');
    }
    if (status != 'pending') {
      throw Exception('This friend request has already been handled.');
    }

    await _firestore.runTransaction((transaction) async {
      transaction.update(requestRef, {
        'status': accept ? 'accepted' : 'rejected',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (accept) {
        transaction.update(_usersRef.doc(senderId), {
          'friends': FieldValue.arrayUnion([receiverId]),
        });
        transaction.update(_usersRef.doc(receiverId), {
          'friends': FieldValue.arrayUnion([senderId]),
        });
      }
    });

    await _deleteFriendRequestNotifications(
      requestId: requestId,
      targetUserId: receiverId,
    );

    if (accept) {
      await _createNotification(
        notificationId: 'friend_added_${requestId}_$senderId',
        targetUserId: senderId,
        type: 'friend_added',
        title: 'New friend added',
        body: '$receiverName accepted your friend request.',
        actorUserId: receiverId,
        actorName: receiverName,
        friendRequestId: requestId,
      );
      await _createNotification(
        notificationId: 'friend_added_${requestId}_$receiverId',
        targetUserId: receiverId,
        type: 'friend_added',
        title: 'New friend added',
        body:
            'You are now friends with ${requestData['senderName'] ?? 'this user'}.',
        actorUserId: senderId,
        actorName: requestData['senderName'] as String? ?? 'Friend',
        friendRequestId: requestId,
      );
    } else {
      await _createNotification(
        notificationId: 'friend_request_declined_${requestId}_$senderId',
        targetUserId: senderId,
        type: 'friend_request_declined',
        title: 'Friend request declined',
        body: '$receiverName declined your friend request.',
        actorUserId: receiverId,
        actorName: receiverName,
        friendRequestId: requestId,
      );
    }
  }

  Future<void> notifyFriendsAboutHabitCompletion({
    required String userId,
    required String userName,
    required String habitId,
    required String habitTitle,
  }) async {
    final userSnapshot = await _usersRef.doc(userId).get();
    final userData = userSnapshot.data() ?? <String, dynamic>{};
    if (isAdminUserData(userData)) return;
    final friendIds = (userData['friends'] as List<dynamic>? ?? <dynamic>[])
        .map((value) => value.toString())
        .where((value) => value.isNotEmpty)
        .toList();

    final now = DateTime.now();
    final dateKey =
        '${now.year.toString().padLeft(4, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

    for (final friendId in friendIds) {
      final friendSnapshot = await _usersRef.doc(friendId).get();
      if (isAdminUserData(friendSnapshot.data())) continue;
      await _createNotification(
        notificationId:
            'habit_completed_${friendId}_${userId}_${habitId}_$dateKey',
        targetUserId: friendId,
        type: 'habit_completed',
        title: 'Friend completed a habit',
        body: '$userName completed "$habitTitle".',
        actorUserId: userId,
        actorName: userName,
        relatedHabitId: habitId,
      );
    }
  }

  Future<void> removeFriend({
    required String currentUserId,
    required String friendUserId,
  }) async {
    await _firestore.runTransaction((transaction) async {
      transaction.update(_usersRef.doc(currentUserId), {
        'friends': FieldValue.arrayRemove([friendUserId]),
      });
      transaction.update(_usersRef.doc(friendUserId), {
        'friends': FieldValue.arrayRemove([currentUserId]),
      });
    });
  }

  Future<void> markNotificationAsRead(String notificationId) async {
    await _notificationsRef.doc(notificationId).set({
      'read': true,
      'readAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _createNotification({
    required String notificationId,
    required String targetUserId,
    required String type,
    required String title,
    required String body,
    String? actorUserId,
    String? actorName,
    String? friendRequestId,
    String? relatedHabitId,
  }) async {
    final payload = <String, dynamic>{
      'notificationId': notificationId,
      'targetUserId': targetUserId,
      'type': type,
      'title': title,
      'body': body,
      'actorUserId': actorUserId,
      'actorName': actorName,
      'friendRequestId': friendRequestId,
      'relatedHabitId': relatedHabitId,
      'read': false,
      'readAt': null,
      'createdAt': FieldValue.serverTimestamp(),
    };

    if (type == 'friend_request') {
      payload['requestStatus'] = null;
    }

    await _notificationsRef
        .doc(notificationId)
        .set(payload, SetOptions(merge: true));
  }

  Future<void> _deleteFriendRequestNotifications({
    required String requestId,
    required String targetUserId,
  }) async {
    final query = await _notificationsRef
        .where('targetUserId', isEqualTo: targetUserId)
        .where('friendRequestId', isEqualTo: requestId)
        .get();

    for (final doc in query.docs) {
      await doc.reference.delete();
    }
  }
}
