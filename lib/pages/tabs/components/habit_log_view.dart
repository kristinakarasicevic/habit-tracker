import 'package:cloud_firestore/cloud_firestore.dart';

class HabitLogView {
  final String userId;
  final DateTime date;
  final bool completed;

  const HabitLogView({
    required this.userId,
    required this.date,
    required this.completed,
  });

  factory HabitLogView.fromMap(Map<String, dynamic> map) {
    final rawDate = map['date'];
    return HabitLogView(
      userId: map['userId'] as String? ?? '',
      date: rawDate is Timestamp
          ? rawDate.toDate()
          : rawDate is DateTime
          ? rawDate
          : DateTime.fromMillisecondsSinceEpoch(0),
      completed: map['completed'] as bool? ?? false,
    );
  }
}
