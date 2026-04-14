import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:habit_tracker/models/habit_log_model.dart';
import 'package:habit_tracker/models/habit_model.dart';

class FirestoreHabitService {
  FirestoreHabitService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _habitsRef =>
      _firestore.collection('Habits');

  CollectionReference<Map<String, dynamic>> get _habitLogsRef =>
      _firestore.collection('HabitLogs');

  Future<String> addHabit({
    required String userId,
    required HabitModel habit,
  }) async {
    try {
      final doc = _habitsRef.doc(habit.habitId.isNotEmpty ? habit.habitId : null);
      final habitId = doc.id;

      await doc.set({
        ...habit.toMap(),
        'habitId': habitId,
        'userId': userId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return habitId;
    } on FirebaseException catch (e) {
      throw Exception('Failed to add habit: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to add habit: $e');
    }
  }

  Stream<List<HabitModel>> getUserHabits({required String userId}) {
    try {
      return _habitsRef
          .where('userId', isEqualTo: userId)
          .orderBy('updatedAt', descending: true)
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.docs.map((doc) => HabitModel.fromMap(doc.data())).toList(),
          );
    } on FirebaseException catch (e) {
      throw Exception('Failed to read habits stream: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to read habits stream: $e');
    }
  }

  Future<void> updateHabit({
    required String habitId,
    required String userId,
    required HabitModel habit,
  }) async {
    try {
      await _habitsRef.doc(habitId).update({
        ...habit.toMap(),
        'habitId': habitId,
        'userId': userId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw Exception('Failed to update habit: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to update habit: $e');
    }
  }

  Future<void> deleteHabit({required String habitId}) async {
    try {
      await _habitsRef.doc(habitId).delete();
    } on FirebaseException catch (e) {
      throw Exception('Failed to delete habit: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to delete habit: $e');
    }
  }

  Future<String> logHabitCompletion({required HabitLogModel habitLog}) async {
    try {
      final doc = _habitLogsRef
          .doc(habitLog.logId.isNotEmpty ? habitLog.logId : null);
      final logId = doc.id;

      await doc.set({
        ...habitLog.toMap(),
        'logId': logId,
      });

      return logId;
    } on FirebaseException catch (e) {
      throw Exception('Failed to log habit completion: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to log habit completion: $e');
    }
  }

  Stream<List<HabitLogModel>> getUserHabitLogs({required String userId}) {
    try {
      return _habitLogsRef
          .where('userId', isEqualTo: userId)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => HabitLogModel.fromMap(doc.data()))
                .toList(),
          );
    } on FirebaseException catch (e) {
      throw Exception('Failed to read user habit logs stream: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to read user habit logs stream: $e');
    }
  }

  Future<void> setHabitCompletionForDate({
    required String userId,
    required String habitId,
    required DateTime date,
    required bool completed,
  }) async {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final logId =
        '${userId}_${habitId}_${normalizedDate.year.toString().padLeft(4, '0')}${normalizedDate.month.toString().padLeft(2, '0')}${normalizedDate.day.toString().padLeft(2, '0')}';

    try {
      await _habitLogsRef.doc(logId).set({
        'logId': logId,
        'habitId': habitId,
        'userId': userId,
        'date': Timestamp.fromDate(normalizedDate),
        'completed': completed,
      });
    } on FirebaseException catch (e) {
      throw Exception('Failed to update habit completion: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to update habit completion: $e');
    }
  }

  Stream<List<HabitLogModel>> getHabitLogs({
    required String habitId,
    required String userId,
  }) {
    try {
      return _habitLogsRef
          .where('habitId', isEqualTo: habitId)
          .where('userId', isEqualTo: userId)
          .orderBy('date', descending: true)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => HabitLogModel.fromMap(doc.data()))
                .toList(),
          );
    } on FirebaseException catch (e) {
      throw Exception('Failed to read habit logs stream: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to read habit logs stream: $e');
    }
  }

  Future<void> updateHabitLog({
    required String logId,
    required HabitLogModel habitLog,
  }) async {
    try {
      await _habitLogsRef.doc(logId).update({
        ...habitLog.toMap(),
        'logId': logId,
      });
    } on FirebaseException catch (e) {
      throw Exception('Failed to update habit log: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to update habit log: $e');
    }
  }

  Future<void> deleteHabitLog({required String logId}) async {
    try {
      await _habitLogsRef.doc(logId).delete();
    } on FirebaseException catch (e) {
      throw Exception('Failed to delete habit log: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to delete habit log: $e');
    }
  }
}
