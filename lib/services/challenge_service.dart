import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:habit_tracker/models/challenge_model.dart';

class ChallengeService {
  ChallengeService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _challengesRef =>
      _firestore.collection('Challenges');
  CollectionReference<Map<String, dynamic>> get _challengeInvitesRef =>
      _firestore.collection('ChallengeInvites');
  CollectionReference<Map<String, dynamic>> get _challengeCompletionsRef =>
      _firestore.collection('ChallengeCompletions');
  CollectionReference<Map<String, dynamic>> get _notificationsRef =>
      _firestore.collection('Notifications');

  Stream<List<ChallengeModel>> getJoinedChallenges({required String userId}) {
    return _challengesRef
        .where('participantIds', arrayContains: userId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => ChallengeModel.fromMap(doc.data()))
              .toList()
            ..sort((a, b) => b.startDate.compareTo(a.startDate)),
        );
  }

  Stream<List<ChallengeCompletionModel>> getChallengeCompletions({
    required String challengeId,
  }) {
    return _challengeCompletionsRef
        .where('challengeId', isEqualTo: challengeId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => ChallengeCompletionModel.fromMap(doc.data()))
              .toList(),
        );
  }

  Stream<List<ChallengeCompletionModel>> getChallengeCompletionsForUserChallenges({
    required String userId,
  }) {
    return _challengeCompletionsRef
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => ChallengeCompletionModel.fromMap(doc.data()))
              .toList(),
        );
  }

  Future<String> createChallenge({
    required String authorId,
    required String authorName,
    required String title,
    required String description,
    required DateTime startDate,
    required DateTime endDate,
    required List<ChallengeHabitModel> habits,
    required List<String> invitedUserIds,
  }) async {
    final normalizedStartDate = _normalizeDay(startDate);
    final normalizedToday = _normalizeDay(DateTime.now());
    if (normalizedStartDate.isBefore(normalizedToday)) {
      throw Exception('Start date cannot be before today.');
    }

    final challengeRef = _challengesRef.doc();
    final challengeId = challengeRef.id;
    final normalizedInvitedUserIds = invitedUserIds.toSet().toList()..sort();

    await challengeRef.set({
      'challengeId': challengeId,
      'title': title.trim(),
      'description': description.trim(),
      'authorId': authorId,
      'authorName': authorName.trim(),
      'habits': habits.map((habit) => habit.toMap()).toList(),
      'participantIds': <String>[authorId],
      'pendingInviteUserIds': normalizedInvitedUserIds,
      'startDate': Timestamp.fromDate(normalizedStartDate),
      'endDate': Timestamp.fromDate(_normalizeDay(endDate)),
      'status': _deriveStatus(
        normalizedStartDate,
        _normalizeDay(endDate),
        DateTime.now(),
      ),
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    for (final invitedUserId in normalizedInvitedUserIds) {
      await _createChallengeInvite(
        challengeId: challengeId,
        challengeTitle: title.trim(),
        senderId: authorId,
        senderName: authorName.trim(),
        receiverId: invitedUserId,
      );
    }

    return challengeId;
  }

  Future<void> updateChallenge({
    required ChallengeModel challenge,
    required String title,
    required String description,
    required DateTime startDate,
    required DateTime endDate,
    required List<ChallengeHabitModel> habits,
    required List<String> invitedUserIds,
  }) async {
    final normalizedStart = _normalizeDay(startDate);
    final normalizedEnd = _normalizeDay(endDate);
    final normalizedToday = _normalizeDay(DateTime.now());
    final existingStart = _normalizeDay(challenge.startDate);
    if (normalizedStart.isBefore(normalizedToday) &&
        normalizedStart != existingStart) {
      throw Exception('Start date cannot be before today.');
    }
    final existingInviteIds = challenge.pendingInviteUserIds.toSet();
    final participantIds = challenge.participantIds.toSet();
    final normalizedInvitedUserIds = invitedUserIds
        .where((userId) => !participantIds.contains(userId))
        .toSet()
        .toList()
      ..sort();

    await _challengesRef.doc(challenge.challengeId).update({
      'title': title.trim(),
      'description': description.trim(),
      'habits': habits.map((habit) => habit.toMap()).toList(),
      'startDate': Timestamp.fromDate(normalizedStart),
      'endDate': Timestamp.fromDate(normalizedEnd),
      'pendingInviteUserIds': normalizedInvitedUserIds,
      'status': _deriveStatus(normalizedStart, normalizedEnd, DateTime.now()),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final removedInviteUserIds = existingInviteIds.difference(
      normalizedInvitedUserIds.toSet(),
    );
    for (final removedUserId in removedInviteUserIds) {
      final inviteId = '${challenge.challengeId}_$removedUserId';
      await _challengeInvitesRef.doc(inviteId).delete();
      await _notificationsRef.doc('challenge_invite_$inviteId').delete();
    }

    for (final invitedUserId in normalizedInvitedUserIds) {
      if (existingInviteIds.contains(invitedUserId)) continue;
      await _createChallengeInvite(
        challengeId: challenge.challengeId,
        challengeTitle: title.trim(),
        senderId: challenge.authorId,
        senderName: challenge.authorName,
        receiverId: invitedUserId,
      );
    }
  }

  Future<void> deleteChallenge({
    required ChallengeModel challenge,
    required String currentUserId,
  }) async {
    if (challenge.authorId != currentUserId) {
      throw Exception('Only the challenge creator can delete this challenge.');
    }

    final challengeId = challenge.challengeId;

    await _challengesRef.doc(challengeId).delete();

    for (final pendingUserId in challenge.pendingInviteUserIds) {
      final inviteId = '${challengeId}_$pendingUserId';
      await _challengeInvitesRef.doc(inviteId).delete();
      await _notificationsRef.doc('challenge_invite_$inviteId').delete();
    }

    final challengeCompletions = await _challengeCompletionsRef
        .where('challengeId', isEqualTo: challengeId)
        .get();
    for (final completionDoc in challengeCompletions.docs) {
      await completionDoc.reference.delete();
    }

    final challengeNotifications = await _notificationsRef
        .where('challengeId', isEqualTo: challengeId)
        .get();
    for (final notificationDoc in challengeNotifications.docs) {
      await notificationDoc.reference.delete();
    }
  }

  Future<void> respondToChallengeInvite({
    required String inviteId,
    required String userId,
    required bool accept,
  }) async {
    final inviteRef = _challengeInvitesRef.doc(inviteId);
    final inviteSnapshot = await inviteRef.get();
    if (!inviteSnapshot.exists) {
      throw Exception('Challenge invite does not exist.');
    }

    final invite = ChallengeInviteModel.fromMap(
      inviteSnapshot.data() ?? <String, dynamic>{},
    );
    if (invite.receiverId != userId) {
      throw Exception('You cannot manage this challenge invite.');
    }
    if (invite.status != 'pending') {
      throw Exception('This challenge invite has already been handled.');
    }

    final challengeRef = _challengesRef.doc(invite.challengeId);

    await _firestore.runTransaction((transaction) async {
      final challengeSnapshot = await transaction.get(challengeRef);
      if (!challengeSnapshot.exists) {
        throw Exception('Challenge does not exist.');
      }

      transaction.update(inviteRef, {
        'status': accept ? 'accepted' : 'declined',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      transaction.update(challengeRef, {
        'pendingInviteUserIds': FieldValue.arrayRemove([userId]),
        if (accept) 'participantIds': FieldValue.arrayUnion([userId]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    await _notificationsRef.doc('challenge_invite_$inviteId').set({
      'read': true,
      'readAt': FieldValue.serverTimestamp(),
      'inviteStatus': accept ? 'accepted' : 'declined',
    }, SetOptions(merge: true));
  }

  Future<void> setChallengeHabitCompletionForDate({
    required String challengeId,
    required String userId,
    required String habitId,
    required DateTime date,
    required bool completed,
  }) async {
    final normalizedDate = _normalizeDay(date);
    final dateKey =
        '${normalizedDate.year.toString().padLeft(4, '0')}${normalizedDate.month.toString().padLeft(2, '0')}${normalizedDate.day.toString().padLeft(2, '0')}';
    final completionId = '${challengeId}_${userId}_${habitId}_$dateKey';

    await _challengeCompletionsRef.doc(completionId).set({
      'completionId': completionId,
      'challengeId': challengeId,
      'userId': userId,
      'habitId': habitId,
      'date': Timestamp.fromDate(normalizedDate),
      'completed': completed,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _createChallengeInvite({
    required String challengeId,
    required String challengeTitle,
    required String senderId,
    required String senderName,
    required String receiverId,
  }) async {
    final inviteId = '${challengeId}_$receiverId';
    await _challengeInvitesRef.doc(inviteId).set({
      'inviteId': inviteId,
      'challengeId': challengeId,
      'challengeTitle': challengeTitle,
      'senderId': senderId,
      'senderName': senderName,
      'receiverId': receiverId,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await _notificationsRef.doc('challenge_invite_$inviteId').set({
      'notificationId': 'challenge_invite_$inviteId',
      'targetUserId': receiverId,
      'type': 'challenge_invite',
      'title': 'Challenge invitation',
      'body': '$senderName invited you to "$challengeTitle".',
      'actorUserId': senderId,
      'actorName': senderName,
      'challengeId': challengeId,
      'challengeInviteId': inviteId,
      'challengeTitle': challengeTitle,
      'read': false,
      'readAt': null,
      'createdAt': FieldValue.serverTimestamp(),
      'inviteStatus': 'pending',
    }, SetOptions(merge: true));
  }

  DateTime _normalizeDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  String _deriveStatus(DateTime startDate, DateTime endDate, DateTime now) {
    final today = _normalizeDay(now);
    if (today.isBefore(startDate)) return 'upcoming';
    if (today.isAfter(endDate)) return 'completed';
    return 'active';
  }
}
