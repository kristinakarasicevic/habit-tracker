import 'dart:convert';
import 'dart:async';

import 'package:habit_tracker/models/habit_log_model.dart';
import 'package:habit_tracker/models/habit_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalGuestHabitService {
  static const String _guestHabitsKey = 'guest_habits';
  static const String _guestHabitLogsKey = 'guest_habit_logs';
  static const String _guestUserId = 'guest_local_user';

  final StreamController<List<HabitModel>> _habitsController =
      StreamController<List<HabitModel>>.broadcast();
  final StreamController<List<HabitLogModel>> _habitLogsController =
      StreamController<List<HabitLogModel>>.broadcast();

  Future<List<HabitModel>> getHabits() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_guestHabitsKey);
    if (raw == null || raw.isEmpty) return <HabitModel>[];

    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((item) => HabitModel.fromMap(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<HabitLogModel>> getHabitLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_guestHabitLogsKey);
    if (raw == null || raw.isEmpty) return <HabitLogModel>[];

    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((item) => HabitLogModel.fromMap(item as Map<String, dynamic>))
        .toList();
  }

  Stream<List<HabitModel>> watchHabits() async* {
    yield await getHabits();
    yield* _habitsController.stream;
  }

  Stream<List<HabitLogModel>> watchHabitLogs() async* {
    yield await getHabitLogs();
    yield* _habitLogsController.stream;
  }

  Future<void> saveHabits(List<HabitModel> habits) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = habits.map((habit) => habit.toMap()).toList();
    await prefs.setString(_guestHabitsKey, jsonEncode(payload));
    _habitsController.add(List<HabitModel>.unmodifiable(habits));
  }

  Future<void> saveHabitLogs(List<HabitLogModel> logs) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = logs
        .map(
          (log) => <String, dynamic>{
            'logId': log.logId,
            'habitId': log.habitId,
            'userId': log.userId,
            'date': log.date.toIso8601String(),
            'completed': log.completed,
          },
        )
        .toList();
    await prefs.setString(_guestHabitLogsKey, jsonEncode(payload));
    _habitLogsController.add(List<HabitLogModel>.unmodifiable(logs));
  }

  Future<void> addHabit(HabitModel habit) async {
    final habits = await getHabits();
    habits.add(habit);
    await saveHabits(habits);
  }

  Future<void> updateHabit(HabitModel habit) async {
    final habits = await getHabits();
    final index = habits.indexWhere((item) => item.habitId == habit.habitId);
    if (index == -1) return;
    habits[index] = habit;
    await saveHabits(habits);
  }

  Future<void> deleteHabit(String habitId) async {
    final habits = await getHabits();
    habits.removeWhere((habit) => habit.habitId == habitId);
    await saveHabits(habits);

    final logs = await getHabitLogs();
    logs.removeWhere((log) => log.habitId == habitId);
    await saveHabitLogs(logs);
  }

  Future<void> setHabitCompletionForDate({
    required String habitId,
    required DateTime date,
    required bool completed,
  }) async {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final logId =
        '${_guestUserId}_${habitId}_${normalizedDate.year.toString().padLeft(4, '0')}${normalizedDate.month.toString().padLeft(2, '0')}${normalizedDate.day.toString().padLeft(2, '0')}';

    final logs = await getHabitLogs();
    final index = logs.indexWhere((log) => log.logId == logId);
    final updatedLog = HabitLogModel(
      logId: logId,
      habitId: habitId,
      userId: _guestUserId,
      date: normalizedDate,
      completed: completed,
    );

    if (index == -1) {
      logs.add(updatedLog);
    } else {
      logs[index] = updatedLog;
    }

    await saveHabitLogs(logs);
  }

  Future<void> clearHabits() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_guestHabitsKey);
    await prefs.remove(_guestHabitLogsKey);
    _habitsController.add(const <HabitModel>[]);
    _habitLogsController.add(const <HabitLogModel>[]);
  }
}
