import 'package:flutter/material.dart';
import 'package:habit_tracker/models/habit_log_model.dart';
import 'package:habit_tracker/models/habit_model.dart';
import 'package:habit_tracker/pages/tabs/components/login_link_text.dart';
import 'package:habit_tracker/services/firestore_habit_service.dart';
import 'package:habit_tracker/services/local_guest_habit_service.dart';

class CalendarTab extends StatefulWidget {
  final String? userId;
  final FirestoreHabitService service;
  final LocalGuestHabitService localGuestHabitService;
  final VoidCallback onLoginRequested;

  const CalendarTab({
    super.key,
    required this.userId,
    required this.service,
    required this.localGuestHabitService,
    required this.onLoginRequested,
  });

  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);

  void _changeMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final userId = widget.userId;
    if (userId == null) {
      return StreamBuilder<List<HabitModel>>(
        stream: widget.localGuestHabitService.watchHabits(),
        builder: (context, habitsSnapshot) {
          if (habitsSnapshot.connectionState == ConnectionState.waiting &&
              !habitsSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (habitsSnapshot.hasError) {
            return _CenteredMessage(
              message: 'Could not load local habits.\n${habitsSnapshot.error}',
            );
          }

          final habits = habitsSnapshot.data ?? const <HabitModel>[];
          if (habits.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'No local habits yet.\nCreate a habit to start building streaks.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    LoginLinkText(
                      prefix: '',
                      suffix: ' later if you want to sync this progress.',
                      onTap: widget.onLoginRequested,
                    ),
                  ],
                ),
              ),
            );
          }

          return StreamBuilder<List<HabitLogModel>>(
            stream: widget.localGuestHabitService.watchHabitLogs(),
            builder: (context, logsSnapshot) {
              if (logsSnapshot.connectionState == ConnectionState.waiting &&
                  !logsSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              if (logsSnapshot.hasError) {
                return _CenteredMessage(
                  message:
                      'Could not load local habit activity.\n${logsSnapshot.error}',
                );
              }

              return _CalendarContent(
                visibleMonth: _visibleMonth,
                onPreviousMonth: () => _changeMonth(-1),
                onNextMonth: () => _changeMonth(1),
                habits: habits,
                logs: logsSnapshot.data ?? const <HabitLogModel>[],
              );
            },
          );
        },
      );
    }

    return StreamBuilder<List<HabitModel>>(
      stream: widget.service.getUserHabits(userId: userId),
      builder: (context, habitsSnapshot) {
        if (habitsSnapshot.hasError) {
          return _CenteredMessage(
            message: 'Could not load habits.\n${habitsSnapshot.error}',
          );
        }

        if (habitsSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final habits = habitsSnapshot.data ?? const <HabitModel>[];
        if (habits.isEmpty) {
          return const _CenteredMessage(
            message:
                'No habits yet.\nCreate a habit to start building streaks.',
          );
        }

        return StreamBuilder<List<HabitLogModel>>(
          stream: widget.service.getUserHabitLogs(userId: userId),
          builder: (context, logsSnapshot) {
            if (logsSnapshot.hasError) {
              return _CenteredMessage(
                message: 'Could not load habit activity.\n${logsSnapshot.error}',
              );
            }

            if (logsSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final logs = logsSnapshot.data ?? const <HabitLogModel>[];
            final completedDatesByHabitId = _buildCompletedDatesByHabitId(logs);
            final completedHabitsByDate = _buildCompletedHabitsByDate(logs);

            return _CalendarContent(
              visibleMonth: _visibleMonth,
              onPreviousMonth: () => _changeMonth(-1),
              onNextMonth: () => _changeMonth(1),
              habits: habits,
              logs: logs,
            );
          },
        );
      },
    );
  }
}

class _CalendarContent extends StatelessWidget {
  final DateTime visibleMonth;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final List<HabitModel> habits;
  final List<HabitLogModel> logs;

  const _CalendarContent({
    required this.visibleMonth,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.habits,
    required this.logs,
  });

  @override
  Widget build(BuildContext context) {
    final completedDatesByHabitId = _buildCompletedDatesByHabitId(logs);
    final completedHabitsByDate = _buildCompletedHabitsByDate(logs);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _HabitLegend(habits: habits),
        const SizedBox(height: 20),
        _MonthHeader(
          visibleMonth: visibleMonth,
          onPrevious: onPreviousMonth,
          onNext: onNextMonth,
        ),
        const SizedBox(height: 16),
        _MonthCalendar(
          visibleMonth: visibleMonth,
          habits: habits,
          completedHabitsByDate: completedHabitsByDate,
        ),
        const SizedBox(height: 24),
        Text(
          'Streaks',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        ...habits.map(
          (habit) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _HabitStreakCard(
              habit: habit,
              streak: _calculateStreak(
                completedDatesByHabitId[habit.habitId] ?? const <DateTime>{},
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Map<String, Set<DateTime>> _buildCompletedDatesByHabitId(List<HabitLogModel> logs) {
  final result = <String, Set<DateTime>>{};
  for (final log in logs) {
    if (!log.completed) continue;
    result.putIfAbsent(log.habitId, () => <DateTime>{}).add(
      DateTime(log.date.year, log.date.month, log.date.day),
    );
  }
  return result;
}

Map<DateTime, List<String>> _buildCompletedHabitsByDate(List<HabitLogModel> logs) {
  final result = <DateTime, List<String>>{};
  for (final log in logs) {
    if (!log.completed) continue;
    final day = DateTime(log.date.year, log.date.month, log.date.day);
    final ids = result.putIfAbsent(day, () => <String>[]);
    if (!ids.contains(log.habitId)) {
      ids.add(log.habitId);
    }
  }
  return result;
}

_HabitStreak _calculateStreak(Set<DateTime> completedDays) {
  if (completedDays.isEmpty) {
    return const _HabitStreak(current: 0, best: 0, totalCompletedDays: 0);
  }

  final orderedDays = completedDays.toList()..sort((a, b) => a.compareTo(b));
  var best = 1;
  var running = 1;
  for (var i = 1; i < orderedDays.length; i++) {
    final previous = orderedDays[i - 1];
    final current = orderedDays[i];
    if (current.difference(previous).inDays == 1) {
      running++;
      if (running > best) {
        best = running;
      }
    } else {
      running = 1;
    }
  }

  final today = DateTime.now();
  var cursor = DateTime(today.year, today.month, today.day);
  var current = 0;
  while (completedDays.contains(cursor)) {
    current++;
    cursor = cursor.subtract(const Duration(days: 1));
  }

  return _HabitStreak(
    current: current,
    best: best,
    totalCompletedDays: completedDays.length,
  );
}

class _MonthHeader extends StatelessWidget {
  final DateTime visibleMonth;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _MonthHeader({
    required this.visibleMonth,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Text(
              '${_monthName(visibleMonth.month)} ${visibleMonth.year}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _HabitLegend extends StatelessWidget {
  final List<HabitModel> habits;

  const _HabitLegend({required this.habits});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Habit Colors',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: habits
                .map(
                  (habit) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Color(habit.colorValue).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Color(habit.colorValue),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (habit.emoji.isNotEmpty) ...[
                          Text(habit.emoji),
                          const SizedBox(width: 6),
                        ],
                        Text(habit.title),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _MonthCalendar extends StatelessWidget {
  final DateTime visibleMonth;
  final List<HabitModel> habits;
  final Map<DateTime, List<String>> completedHabitsByDate;

  const _MonthCalendar({
    required this.visibleMonth,
    required this.habits,
    required this.completedHabitsByDate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firstDay = DateTime(visibleMonth.year, visibleMonth.month, 1);
    final daysInMonth = DateUtils.getDaysInMonth(
      visibleMonth.year,
      visibleMonth.month,
    );
    final leadingEmpty = (firstDay.weekday + 6) % 7;
    final totalSlots = leadingEmpty + daysInMonth;
    final trailingEmpty = (7 - (totalSlots % 7)) % 7;
    final cells = List<int?>.filled(leadingEmpty, null, growable: true)
      ..addAll(List<int>.generate(daysInMonth, (index) => index + 1))
      ..addAll(List<int?>.filled(trailingEmpty, null));

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: _weekdayLabels
                .map(
                  (label) => Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 1,
              crossAxisSpacing: 1,
              childAspectRatio: 0.5,
            ),
            itemCount: cells.length,
            itemBuilder: (context, index) {
              final day = cells[index];
              if (day == null) {
                return const SizedBox.shrink();
              }

              final date = DateTime(visibleMonth.year, visibleMonth.month, day);
              final habitIds = completedHabitsByDate[date] ?? const <String>[];
              final isToday = DateUtils.isSameDay(date, DateTime.now());
              final completedHabits = habits
                  .where((habit) => habitIds.contains(habit.habitId))
                  .toList();

              return _CalendarDayCell(
                dayNumber: day,
                date: date,
                isToday: isToday,
                completedHabits: completedHabits,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  final int dayNumber;
  final DateTime date;
  final bool isToday;
  final List<HabitModel> completedHabits;

  const _CalendarDayCell({
    required this.dayNumber,
    required this.date,
    required this.isToday,
    required this.completedHabits,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: completedHabits.isEmpty
            ? null
            : () => _showDayHabitsDialog(context, date, completedHabits),
        child: Container(
          padding: const EdgeInsets.fromLTRB(3, 3, 3, 3),
          decoration: BoxDecoration(
            color: isToday
                ? theme.colorScheme.primary.withValues(alpha: 0.10)
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: isToday
                  ? theme.colorScheme.primary.withValues(alpha: 0.55)
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.75),
              width: 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 18,
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$dayNumber',
                    maxLines: 1,
                    softWrap: false,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const itemHeight = 10.0;
                    const itemSpacing = 2.0;
                    const moreHeight = 14.0;

                    final totalHabits = completedHabits.length;
                    var visibleCount = 0;
                    var usedHeight = 0.0;

                    while (visibleCount < totalHabits) {
                      final nextHeight =
                          usedHeight + (visibleCount == 0 ? 0 : itemSpacing) + itemHeight;
                      final remainingAfterNext = totalHabits - (visibleCount + 1);
                      final needsMoreLabel = remainingAfterNext > 0;
                      final reservedMoreHeight = needsMoreLabel
                          ? ((visibleCount + 1) > 0 ? itemSpacing : 0) + moreHeight
                          : 0.0;

                      if (nextHeight + reservedMoreHeight > constraints.maxHeight) {
                        break;
                      }

                      usedHeight = nextHeight;
                      visibleCount++;
                    }

                    final visibleHabits = completedHabits.take(visibleCount).toList();
                    final hiddenHabitsCount = totalHabits - visibleHabits.length;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...visibleHabits.asMap().entries.map(
                          (entry) => Padding(
                            padding: EdgeInsets.only(
                              bottom: entry.key == visibleHabits.length - 1 ? 0 : itemSpacing,
                            ),
                            child: _DayHabitStripe(color: Color(entry.value.colorValue)),
                          ),
                        ),
                        if (hiddenHabitsCount > 0) ...[
                          if (visibleHabits.isNotEmpty) const SizedBox(height: itemSpacing),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'and $hiddenHabitsCount more',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayHabitPill extends StatelessWidget {
  final HabitModel habit;

  const _DayHabitPill({required this.habit});

  @override
  Widget build(BuildContext context) {
    final backgroundColor = Color(habit.colorValue);
    final foregroundColor = ThemeData.estimateBrightnessForColor(backgroundColor) ==
            Brightness.dark
        ? Colors.white
        : Colors.black87;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        habit.emoji.isEmpty ? habit.title : '${habit.emoji} ${habit.title}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foregroundColor,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}

class _DayHabitStripe extends StatelessWidget {
  final Color color;

  const _DayHabitStripe({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

Future<void> _showDayHabitsDialog(
  BuildContext context,
  DateTime date,
  List<HabitModel> completedHabits,
) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text('${_monthName(date.month)} ${date.day}, ${date.year}'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: completedHabits
                  .map(
                    (habit) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _DayHabitPill(habit: habit),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    },
  );
}

class _HabitStreakCard extends StatelessWidget {
  final HabitModel habit;
  final _HabitStreak streak;

  const _HabitStreakCard({required this.habit, required this.streak});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final habitColor = Color(habit.colorValue);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          habitColor.withValues(alpha: 0.22),
          theme.colorScheme.surface,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: habitColor, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: habit.emoji.isEmpty
                    ? Icon(
                        Icons.checklist_rounded,
                        color: theme.colorScheme.onPrimaryContainer,
                      )
                    : Text(habit.emoji, style: const TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  habit.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StreakMetric(
                  label: 'Current streak',
                  value: '${streak.current}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StreakMetric(
                  label: 'Best streak',
                  value: '${streak.best}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StreakMetric(
                  label: 'Completed days',
                  value: '${streak.totalCompletedDays}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StreakMetric extends StatelessWidget {
  final String label;
  final String value;

  const _StreakMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  final String message;

  const _CenteredMessage({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}

class _HabitStreak {
  final int current;
  final int best;
  final int totalCompletedDays;

  const _HabitStreak({
    required this.current,
    required this.best,
    required this.totalCompletedDays,
  });
}

const List<String> _weekdayLabels = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

String _monthName(int month) {
  const monthNames = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return monthNames[month - 1];
}
