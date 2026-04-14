import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:habit_tracker/models/habit_log_model.dart';
import 'package:habit_tracker/models/habit_model.dart';
import 'package:habit_tracker/services/firestore_habit_service.dart';
import 'package:habit_tracker/services/local_guest_habit_service.dart';
import 'package:habit_tracker/services/social_service.dart';

class HabitsTab extends StatefulWidget {
  final String? userId;
  final FirestoreHabitService service;
  final SocialService socialService;
  final LocalGuestHabitService localGuestHabitService;

  const HabitsTab({
    super.key,
    required this.userId,
    required this.service,
    required this.socialService,
    required this.localGuestHabitService,
  });

  @override
  State<HabitsTab> createState() => HabitsTabState();
}

class HabitsTabState extends State<HabitsTab> {
  bool _loadingGuestHabits = false;
  final Set<String> pendingCompletionHabitIds = <String>{};
  List<HabitModel> _guestHabits = const [];

  @override
  void initState() {
    super.initState();
    if (widget.userId == null) {
      loadGuestHabits();
    }
  }

  @override
  void didUpdateWidget(covariant HabitsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId && widget.userId == null) {
      loadGuestHabits();
    }
  }

  Future<void> loadGuestHabits() async {
    setState(() => _loadingGuestHabits = true);
    try {
      final habits = await widget.localGuestHabitService.getHabits();
      if (!mounted) return;
      setState(() {
        _guestHabits = habits;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load local habits: $e')),
      );
    } finally {
      if (mounted) setState(() => _loadingGuestHabits = false);
    }
  }

  Future<void> migrateGuestHabitsToCloud(String userId) async {
    try {
      final guestHabits = await widget.localGuestHabitService.getHabits();
      for (final habit in guestHabits) {
        await widget.service.addHabit(
          userId: userId,
          habit: HabitModel(
            habitId: '',
            title: habit.title,
            description: habit.description,
            goalDays: habit.goalDays,
          ),
        );
      }
      await widget.localGuestHabitService.clearHabits();
      if (!mounted) return;
      setState(() {
        _guestHabits = const [];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Guest habits moved to your profile.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to migrate guest habits: $e')),
      );
    }
  }

  Future<void> openAddHabitDialog() async {
    final result = await showHabitFormDialog();
    if (result == null || !mounted) return;

    if (widget.userId == null) {
      try {
        final localHabit = HabitModel(
          habitId: DateTime.now().microsecondsSinceEpoch.toString(),
          title: result.title,
          description: result.description,
          goalDays: result.goalDays,
        );
        await widget.localGuestHabitService.addHabit(localHabit);
        await loadGuestHabits();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Habit saved locally on this device.')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
      return;
    }

    try {
      await widget.service.addHabit(
        userId: widget.userId!,
        habit: HabitModel(
          habitId: '',
          title: result.title,
          description: result.description,
          goalDays: result.goalDays,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Habit added successfully.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> openEditHabitDialog(HabitModel habit) async {
    final result = await showHabitFormDialog(habit: habit, isEdit: true);
    if (!mounted || result == null) return;

    if (widget.userId == null) {
      try {
        await widget.localGuestHabitService.updateHabit(
          HabitModel(
            habitId: habit.habitId,
            title: result.title,
            description: result.description,
            goalDays: result.goalDays,
          ),
        );
        await loadGuestHabits();
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Local habit updated.')));
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
      return;
    }

    try {
      await widget.service.updateHabit(
        habitId: habit.habitId,
        userId: widget.userId!,
        habit: HabitModel(
          habitId: habit.habitId,
          title: result.title,
          description: result.description,
          goalDays: result.goalDays,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Habit updated successfully.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> deleteHabit(HabitModel habit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Confirm Delete'),
          content: Text('Are you sure you want to delete "${habit.title}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    if (widget.userId == null) {
      try {
        await widget.localGuestHabitService.deleteHabit(habit.habitId);
        await loadGuestHabits();
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Local habit deleted.')));
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
      return;
    }

    try {
      await widget.service.deleteHabit(habitId: habit.habitId);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Habit deleted.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> toggleHabitCompletion(HabitModel habit, bool completed) async {
    final userId = widget.userId;
    if (userId == null) return;

    setState(() => pendingCompletionHabitIds.add(habit.habitId));
    try {
      await widget.service.setHabitCompletionForDate(
        userId: userId,
        habitId: habit.habitId,
        date: DateTime.now(),
        completed: completed,
      );
      if (completed) {
        final actorName =
            (FirebaseAuth.instance.currentUser?.displayName ?? '')
                .trim()
                .isNotEmpty
            ? FirebaseAuth.instance.currentUser!.displayName!.trim()
            : 'Your friend';
        await widget.socialService.notifyFriendsAboutHabitCompletion(
          userId: userId,
          userName: actorName,
          habitId: habit.habitId,
          habitTitle: habit.title,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update habit status: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => pendingCompletionHabitIds.remove(habit.habitId));
      }
    }
  }

  Future<HabitFormResult?> showHabitFormDialog({
    HabitModel? habit,
    bool isEdit = false,
  }) async {
    final formKey = GlobalKey<FormState>();
    var titleValue = habit?.title ?? '';
    var descriptionValue = habit?.description ?? '';
    var goalDaysValue = habit?.goalDays.toString() ?? '';

    final result = await showDialog<HabitFormResult>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isEdit ? 'Edit Habit' : 'Add Habit'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      initialValue: titleValue,
                      decoration: const InputDecoration(labelText: 'Title'),
                      onChanged: (value) => titleValue = value,
                      validator: (value) {
                        if ((value ?? '').trim().isEmpty) {
                          return 'Title is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: descriptionValue,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                      onChanged: (value) => descriptionValue = value,
                      validator: (value) {
                        if ((value ?? '').trim().isEmpty) {
                          return 'Description is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: goalDaysValue,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Goal Days'),
                      onChanged: (value) => goalDaysValue = value,
                      validator: (value) {
                        final days = int.tryParse((value ?? '').trim());
                        if (days == null || days <= 0)
                          return 'Enter a valid number';
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                Navigator.of(context).pop(
                  HabitFormResult(
                    title: titleValue.trim(),
                    description: descriptionValue.trim(),
                    goalDays: int.parse(goalDaysValue.trim()),
                  ),
                );
              },
              child: Text(isEdit ? 'Save' : 'Add'),
            ),
          ],
        );
      },
    );
    return result;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.userId == null) {
      if (_loadingGuestHabits) {
        return const Center(child: CircularProgressIndicator());
      }
      if (_guestHabits.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No local habits yet.\nTap "Add Habit" to create one.\nWhen you register, these habits will be moved to your profile.',
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: _guestHabits.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final habit = _guestHabits[index];
          return Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              onTap: () => openEditHabitDialog(habit),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              leading: Icon(
                Icons.track_changes,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(habit.title),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Chip(label: Text('${habit.goalDays} days')),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Delete habit',
                    onPressed: () => deleteHabit(habit),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return StreamBuilder<List<HabitModel>>(
      stream: widget.service.getUserHabits(userId: widget.userId!),
      builder: (context, habitsSnapshot) {
        if (habitsSnapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load habits.\n${habitsSnapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        if (habitsSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final habits = habitsSnapshot.data ?? const <HabitModel>[];
        if (habits.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No habits yet.\nTap "Add Habit" to create your first one.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        return StreamBuilder<List<HabitLogModel>>(
          stream: widget.service.getUserHabitLogs(userId: widget.userId!),
          builder: (context, logsSnapshot) {
            if (logsSnapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load habit completion status.\n${logsSnapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (logsSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final today = DateTime.now();
            final normalizedToday = DateTime(
              today.year,
              today.month,
              today.day,
            );
            final completedByHabitId = <String, bool>{};

            for (final log in logsSnapshot.data ?? const <HabitLogModel>[]) {
              final logDay = DateTime(
                log.date.year,
                log.date.month,
                log.date.day,
              );
              if (logDay == normalizedToday) {
                completedByHabitId[log.habitId] = log.completed;
              }
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: habits.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final habit = habits[index];
                final isCompleted = completedByHabitId[habit.habitId] ?? false;
                final isUpdating = pendingCompletionHabitIds.contains(
                  habit.habitId,
                );

                return Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ListTile(
                    onTap: () => openEditHabitDialog(habit),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: Checkbox(
                      value: isCompleted,
                      onChanged: isUpdating
                          ? null
                          : (value) =>
                                toggleHabitCompletion(habit, value ?? false),
                    ),
                    title: Text(habit.title),
                    subtitle: Text(
                      isCompleted ? 'Completed today' : 'Not completed today',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isUpdating)
                          const Padding(
                            padding: EdgeInsets.only(right: 8),
                            child: SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        Chip(label: Text('${habit.goalDays} days')),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Delete habit',
                          onPressed: () => deleteHabit(habit),
                          icon: const Icon(Icons.delete_outline),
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
  }
}

class HabitFormResult {
  final String title;
  final String description;
  final int goalDays;

  const HabitFormResult({
    required this.title,
    required this.description,
    required this.goalDays,
  });
}
