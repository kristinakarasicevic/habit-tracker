import 'package:cloud_firestore/cloud_firestore.dart';

//zabelezena navika = da li je korisnik odredjenog dana zabelezio odredjenu naviku kao uradjenu ili ne
class HabitLogModel {
  final String logId;
  final String habitId;
  final String userId;
  final DateTime date;
  final bool completed;

  const HabitLogModel({
    required this.logId,
    required this.habitId,
    required this.userId,
    required this.date,
    required this.completed,
  });

  factory HabitLogModel.fromMap(Map<String, dynamic> map) {
    return HabitLogModel(
      logId: map['logId'] as String? ?? '',
      habitId: map['habitId'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      date: _parseDate(map['date']),
      completed: map['completed'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'logId': logId,
      'habitId': habitId,
      'userId': userId,
      'date': Timestamp.fromDate(date),
      'completed': completed,
    };
  }

  static DateTime _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.parse(value);
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}
