import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_tracker/models/habit_log_model.dart';
import 'package:habit_tracker/models/habit_model.dart';
import 'package:habit_tracker/services/firestore_habit_service.dart';
import 'package:habit_tracker/services/local_guest_habit_service.dart';
import 'package:habit_tracker/services/social_service.dart';

const List<int> _habitColorPresets = <int>[
  HabitModel.defaultColorValue,
  0xFFFFE4CC,
  0xFFFFF1B8,
  0xFFD7F3D9,
  0xFFD6ECFF,
  0xFFE2DAFF,
  0xFFF8D8F1,
  0xFFD8F7F0,
];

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
      if (mounted) {
        setState(() => _loadingGuestHabits = false);
      }
    }
  }

  Future<void> migrateGuestHabitsToCloud(String userId) async {
    try {
      final guestHabits = await widget.localGuestHabitService.getHabits();
      for (final habit in guestHabits) {
        await widget.service.addHabit(
          userId: userId,
          habit: HabitModel(
            habitId: habit.habitId,
            title: habit.title,
            description: habit.description,
            colorValue: habit.colorValue,
            emoji: habit.emoji,
          ),
        );
      }

      final guestLogs = await widget.localGuestHabitService.getHabitLogs();
      for (final log in guestLogs) {
        await widget.service.setHabitCompletionForDate(
          userId: userId,
          habitId: log.habitId,
          date: log.date,
          completed: log.completed,
        );
      }

      await widget.localGuestHabitService.clearHabits();
      if (!mounted) return;
      setState(() {
        _guestHabits = const [];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Guest habits and local progress moved to your profile.'),
        ),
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
    if (result == null || result.action != HabitFormAction.save || !mounted) {
      return;
    }

    if (widget.userId == null) {
      try {
        final localHabit = HabitModel(
          habitId: DateTime.now().microsecondsSinceEpoch.toString(),
          title: result.title,
          description: result.description,
          colorValue: result.colorValue,
          emoji: result.emoji,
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
          colorValue: result.colorValue,
          emoji: result.emoji,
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

    if (result.action == HabitFormAction.delete) {
      await deleteHabit(habit);
      return;
    }

    if (widget.userId == null) {
      try {
        await widget.localGuestHabitService.updateHabit(
          HabitModel(
            habitId: habit.habitId,
            title: result.title,
            description: result.description,
            colorValue: result.colorValue,
            emoji: result.emoji,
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
          colorValue: result.colorValue,
          emoji: result.emoji,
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
    setState(() => pendingCompletionHabitIds.add(habit.habitId));
    try {
      if (userId == null) {
        await widget.localGuestHabitService.setHabitCompletionForDate(
          habitId: habit.habitId,
          date: DateTime.now(),
          completed: completed,
        );
      } else {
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
  }) {
    return Navigator.of(context).push<HabitFormResult>(
      MaterialPageRoute<HabitFormResult>(
        builder: (context) => _HabitFormPage(habit: habit, isEdit: isEdit),
        fullscreenDialog: true,
      ),
    );
  }

  Widget _buildGuestHabits() {
    return StreamBuilder<List<HabitModel>>(
      stream: widget.localGuestHabitService.watchHabits(),
      builder: (context, habitsSnapshot) {
        if (_loadingGuestHabits &&
            habitsSnapshot.connectionState == ConnectionState.waiting &&
            !habitsSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (habitsSnapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load local habits.\n${habitsSnapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final habits = habitsSnapshot.data ?? const <HabitModel>[];
        if (habits.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No local habits yet.\nTap "Add Habit" to create one.\nWhen you register, these habits and local progress will be moved to your profile.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        return StreamBuilder<List<HabitLogModel>>(
          stream: widget.localGuestHabitService.watchHabitLogs(),
          builder: (context, logsSnapshot) {
            if (logsSnapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load local habit progress.\n${logsSnapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            final today = DateTime.now();
            final normalizedToday = DateTime(today.year, today.month, today.day);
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

                return _HabitCard(
                  habit: habit,
                  onTap: () => openEditHabitDialog(habit),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isUpdating)
                        const Padding(
                          padding: EdgeInsets.only(right: 10),
                          child: SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      _RoundedCompletionCheckbox(
                        value: isCompleted,
                        onChanged: isUpdating
                            ? null
                            : (value) =>
                                  toggleHabitCompletion(habit, value ?? false),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildAuthenticatedHabits() {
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

                return _HabitCard(
                  habit: habit,
                  onTap: () => openEditHabitDialog(habit),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isUpdating)
                        const Padding(
                          padding: EdgeInsets.only(right: 10),
                          child: SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      _RoundedCompletionCheckbox(
                        value: isCompleted,
                        onChanged: isUpdating
                            ? null
                            : (value) =>
                                  toggleHabitCompletion(habit, value ?? false),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.userId == null) {
      return _buildGuestHabits();
    }

    return _buildAuthenticatedHabits();
  }
}

class _HabitCard extends StatelessWidget {
  final HabitModel habit;
  final VoidCallback onTap;
  final Widget trailing;

  const _HabitCard({
    required this.habit,
    required this.onTap,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final habitColor = Color(habit.colorValue);
    final cardColor = Color.alphaBlend(
      habitColor.withValues(alpha: 0.26),
      theme.colorScheme.surface,
    );

    return Card(
      color: cardColor,
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              _HabitAvatar(color: habitColor, emoji: habit.emoji, size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      habit.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (habit.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        habit.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _HabitAvatar extends StatelessWidget {
  final Color color;
  final String emoji;
  final double size;

  const _HabitAvatar({
    required this.color,
    required this.emoji,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: emoji.trim().isEmpty
          ? Icon(
              Icons.track_changes_rounded,
              color: theme.colorScheme.onPrimaryContainer,
              size: size * 0.52,
            )
          : Text(emoji, style: TextStyle(fontSize: size * 0.52, height: 1)),
    );
  }
}

class _RoundedCompletionCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool?>? onChanged;

  const _RoundedCompletionCheckbox({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final outlineColor = Theme.of(
      context,
    ).colorScheme.outline.withValues(alpha: 0.7);

    return Checkbox(
      value: value,
      onChanged: onChanged,
      shape: const CircleBorder(),
      side: BorderSide(
        color: value ? const Color(0xFFA5D6A7) : outlineColor,
        width: 1.8,
      ),
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const Color(0xFFA5D6A7);
        }
        return Colors.transparent;
      }),
      checkColor: const Color(0xFF2E7D32),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      splashRadius: 20,
    );
  }
}

class _HabitFormPage extends StatefulWidget {
  final HabitModel? habit;
  final bool isEdit;

  const _HabitFormPage({required this.habit, required this.isEdit});

  @override
  State<_HabitFormPage> createState() => _HabitFormPageState();
}

class _HabitFormPageState extends State<_HabitFormPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _emojiController;
  late int _selectedColorValue;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.habit?.title ?? '');
    _descriptionController = TextEditingController(
      text: widget.habit?.description ?? '',
    );
    _emojiController = TextEditingController(text: widget.habit?.emoji ?? '');
    _selectedColorValue =
        widget.habit?.colorValue ?? HabitModel.defaultColorValue;

    _titleController.addListener(_handleFormChanged);
    _descriptionController.addListener(_handleFormChanged);
    _emojiController.addListener(_handleFormChanged);
  }

  @override
  void dispose() {
    _titleController.removeListener(_handleFormChanged);
    _descriptionController.removeListener(_handleFormChanged);
    _emojiController.removeListener(_handleFormChanged);
    _titleController.dispose();
    _descriptionController.dispose();
    _emojiController.dispose();
    super.dispose();
  }

  void _handleFormChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _saveHabit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    Navigator.of(context).pop(
      HabitFormResult.save(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        colorValue: _selectedColorValue,
        emoji: HabitModel.normalizeEmoji(_emojiController.text),
      ),
    );
  }

  void _deleteHabit() {
    Navigator.of(context).pop(const HabitFormResult.delete());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final previewColor = Color(_selectedColorValue);
    final previewEmoji = HabitModel.normalizeEmoji(_emojiController.text);
    final titlePreview = _titleController.text.trim().isEmpty
        ? 'Habit title'
        : _titleController.text.trim();
    final descriptionPreview = _descriptionController.text.trim().isEmpty
        ? 'A short description will appear here.'
        : _descriptionController.text.trim();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Edit Habit' : 'Add Habit'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: FilledButton(
                onPressed: _saveHabit,
                child: Text(widget.isEdit ? 'Save' : 'Create'),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  24 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 760,
                      minHeight: constraints.maxHeight - 40,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: Color.alphaBlend(
                              previewColor.withValues(alpha: 0.3),
                              theme.colorScheme.surface,
                            ),
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Row(
                            children: [
                              _HabitAvatar(
                                color: previewColor,
                                emoji: previewEmoji,
                                size: 56,
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      titlePreview,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      descriptionPreview,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'Details',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _emojiController,
                          textInputAction: TextInputAction.next,
                          inputFormatters: <TextInputFormatter>[
                            LengthLimitingTextInputFormatter(1),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Emoji',
                            hintText: '✨',
                            helperText:
                                'Choose one emoji that will represent your habit.',
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _titleController,
                          autofocus: !widget.isEdit,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Title'),
                          validator: (value) {
                            if ((value ?? '').trim().isEmpty) {
                              return 'Title is required';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _descriptionController,
                          minLines: 4,
                          maxLines: 6,
                          decoration: const InputDecoration(
                            labelText: 'Description',
                            alignLabelWithHint: true,
                            helperText: 'Optional.',
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'Color',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Choose one of the pastel presets for this habit.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 14,
                          runSpacing: 14,
                          children: _habitColorPresets
                              .map(
                                (colorValue) => _ColorPresetButton(
                                  colorValue: colorValue,
                                  isSelected: colorValue == _selectedColorValue,
                                  onTap: () {
                                    setState(() {
                                      _selectedColorValue = colorValue;
                                    });
                                  },
                                ),
                              )
                              .toList(),
                        ),
                        if (widget.isEdit) ...[
                          const SizedBox(height: 32),
                          OutlinedButton.icon(
                            onPressed: _deleteHabit,
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Delete habit'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: theme.colorScheme.error,
                              side: BorderSide(color: theme.colorScheme.error),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 16,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ColorPresetButton extends StatelessWidget {
  final int colorValue;
  final bool isSelected;
  final VoidCallback onTap;

  const _ColorPresetButton({
    required this.colorValue,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = isSelected
        ? theme.colorScheme.primary
        : theme.colorScheme.outline.withValues(alpha: 0.25);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color(colorValue),
          border: Border.all(color: borderColor, width: isSelected ? 3 : 1.5),
        ),
        child: isSelected
            ? Icon(
                Icons.check_rounded,
                color: theme.colorScheme.onPrimaryContainer,
              )
            : null,
      ),
    );
  }
}

enum HabitFormAction { save, delete }

class HabitFormResult {
  final HabitFormAction action;
  final String title;
  final String description;
  final int colorValue;
  final String emoji;

  const HabitFormResult.save({
    required this.title,
    required this.description,
    required this.colorValue,
    required this.emoji,
  }) : action = HabitFormAction.save;

  const HabitFormResult.delete()
    : action = HabitFormAction.delete,
      title = '',
      description = '',
      colorValue = HabitModel.defaultColorValue,
      emoji = '';
}
