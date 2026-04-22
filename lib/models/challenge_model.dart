import 'package:cloud_firestore/cloud_firestore.dart';

class ChallengeModel {
  final String challengeId;
  final String title;
  final String description;
  final String authorId;
  final String authorName;
  final List<ChallengeHabitModel> habits;
  final List<String> participantIds;
  final List<String> pendingInviteUserIds;
  final DateTime startDate;
  final DateTime endDate;
  final String status;

  const ChallengeModel({
    required this.challengeId,
    required this.title,
    required this.description,
    required this.authorId,
    required this.authorName,
    required this.habits,
    required this.participantIds,
    required this.pendingInviteUserIds,
    required this.startDate,
    required this.endDate,
    required this.status,
  });

  factory ChallengeModel.fromMap(Map<String, dynamic> map) {
    return ChallengeModel(
      challengeId: map['challengeId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      authorId: map['authorId'] as String? ?? '',
      authorName: map['authorName'] as String? ?? '',
      habits: (map['habits'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((item) => ChallengeHabitModel.fromMap(Map<String, dynamic>.from(item)))
          .toList(),
      participantIds: (map['participantIds'] as List<dynamic>? ?? <dynamic>[])
          .map((value) => value.toString())
          .toList(),
      pendingInviteUserIds:
          (map['pendingInviteUserIds'] as List<dynamic>? ?? <dynamic>[])
              .map((value) => value.toString())
              .toList(),
      startDate: _parseDate(map['startDate']),
      endDate: _parseDate(map['endDate']),
      status: map['status'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'challengeId': challengeId,
      'title': title,
      'description': description,
      'authorId': authorId,
      'authorName': authorName,
      'habits': habits.map((habit) => habit.toMap()).toList(),
      'participantIds': participantIds,
      'pendingInviteUserIds': pendingInviteUserIds,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'status': status,
    };
  }

  ChallengeModel copyWith({
    String? challengeId,
    String? title,
    String? description,
    String? authorId,
    String? authorName,
    List<ChallengeHabitModel>? habits,
    List<String>? participantIds,
    List<String>? pendingInviteUserIds,
    DateTime? startDate,
    DateTime? endDate,
    String? status,
  }) {
    return ChallengeModel(
      challengeId: challengeId ?? this.challengeId,
      title: title ?? this.title,
      description: description ?? this.description,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      habits: habits ?? this.habits,
      participantIds: participantIds ?? this.participantIds,
      pendingInviteUserIds: pendingInviteUserIds ?? this.pendingInviteUserIds,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
    );
  }

  static DateTime _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.parse(value);
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}

class ChallengeHabitModel {
  final String habitId;
  final String title;
  final int colorValue;
  final String emoji;

  const ChallengeHabitModel({
    required this.habitId,
    required this.title,
    required this.colorValue,
    required this.emoji,
  });

  factory ChallengeHabitModel.fromMap(Map<String, dynamic> map) {
    final rawColorValue = map['colorValue'];

    return ChallengeHabitModel(
      habitId: map['habitId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      colorValue: switch (rawColorValue) {
        int value => value,
        num value => value.toInt(),
        String value => int.tryParse(value) ?? 0xFFFFD9E8,
        _ => 0xFFFFD9E8,
      },
      emoji: map['emoji'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'habitId': habitId,
      'title': title,
      'colorValue': colorValue,
      'emoji': emoji,
    };
  }
}

class ChallengeInviteModel {
  final String inviteId;
  final String challengeId;
  final String challengeTitle;
  final String senderId;
  final String senderName;
  final String receiverId;
  final String status;

  const ChallengeInviteModel({
    required this.inviteId,
    required this.challengeId,
    required this.challengeTitle,
    required this.senderId,
    required this.senderName,
    required this.receiverId,
    required this.status,
  });

  factory ChallengeInviteModel.fromMap(Map<String, dynamic> map) {
    return ChallengeInviteModel(
      inviteId: map['inviteId'] as String? ?? '',
      challengeId: map['challengeId'] as String? ?? '',
      challengeTitle: map['challengeTitle'] as String? ?? '',
      senderId: map['senderId'] as String? ?? '',
      senderName: map['senderName'] as String? ?? '',
      receiverId: map['receiverId'] as String? ?? '',
      status: map['status'] as String? ?? '',
    );
  }
}

class ChallengeCompletionModel {
  final String completionId;
  final String challengeId;
  final String userId;
  final String habitId;
  final DateTime date;
  final DateTime completionMoment;
  final bool completed;

  const ChallengeCompletionModel({
    required this.completionId,
    required this.challengeId,
    required this.userId,
    required this.habitId,
    required this.date,
    required this.completionMoment,
    required this.completed,
  });

  factory ChallengeCompletionModel.fromMap(Map<String, dynamic> map) {
    final completionDate = ChallengeModel._parseDate(map['date']);
    final updatedAt = map['updatedAt'];
    return ChallengeCompletionModel(
      completionId: map['completionId'] as String? ?? '',
      challengeId: map['challengeId'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      habitId: map['habitId'] as String? ?? '',
      date: completionDate,
      completionMoment: updatedAt is Timestamp
          ? updatedAt.toDate()
          : updatedAt is DateTime
          ? updatedAt
          : completionDate,
      completed: map['completed'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'completionId': completionId,
      'challengeId': challengeId,
      'userId': userId,
      'habitId': habitId,
      'date': Timestamp.fromDate(date),
      'updatedAt': Timestamp.fromDate(completionMoment),
      'completed': completed,
    };
  }
}
