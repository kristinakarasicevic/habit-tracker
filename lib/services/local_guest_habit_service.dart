import 'dart:convert';

import 'package:habit_tracker/models/habit_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalGuestHabitService {
  static const String _guestHabitsKey = 'guest_habits';

  Future<List<HabitModel>> getHabits() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_guestHabitsKey);
    if (raw == null || raw.isEmpty) return <HabitModel>[];

    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((item) => HabitModel.fromMap(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveHabits(List<HabitModel> habits) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = habits.map((habit) => habit.toMap()).toList();
    await prefs.setString(_guestHabitsKey, jsonEncode(payload));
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
  }

  Future<void> clearHabits() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_guestHabitsKey);
  }
}
