import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_tracker/models/challenge_model.dart';
import 'package:habit_tracker/pages/tabs/components/login_link_text.dart';
import 'package:habit_tracker/services/challenge_service.dart';
import 'package:habit_tracker/utils/admin_config.dart';
import 'package:habit_tracker/utils/input_length_validators.dart';

const List<int> _challengeColorPresets = <int>[
  0xFFFFD9E8,
  0xFFFFE4CC,
  0xFFFFF1B8,
  0xFFD7F3D9,
  0xFFD6ECFF,
  0xFFE2DAFF,
  0xFFF8D8F1,
  0xFFD8F7F0,
];

class ChallengesTab extends StatefulWidget {
  final String? currentUserId;
  final ChallengeService challengeService;
  final VoidCallback onLoginRequested;

  const ChallengesTab({
    super.key,
    required this.currentUserId,
    required this.challengeService,
    required this.onLoginRequested,
  });

  @override
  State<ChallengesTab> createState() => ChallengesTabState();
}

class ChallengesTabState extends State<ChallengesTab> {
  Future<void> openCreateChallengeDialog() async {
    final userId = widget.currentUserId;
    if (userId == null) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _ChallengeEditorPage(
          currentUserId: userId,
          challengeService: widget.challengeService,
        ),
        fullscreenDialog: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = widget.currentUserId;
    if (currentUserId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LoginLinkText(
                prefix: '',
                suffix: ' to create and join challenges.',
                onTap: widget.onLoginRequested,
              ),
            ],
          ),
        ),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('Users').snapshots(),
      builder: (context, usersSnapshot) {
        if (usersSnapshot.hasError) {
          return _CenteredChallengesMessage(
            message: 'Could not load users.\n${usersSnapshot.error}',
          );
        }
        if (!usersSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final usersById = <String, Map<String, dynamic>>{
          for (final doc in usersSnapshot.data!.docs)
            if (!isAdminUserData(doc.data())) doc.id: doc.data(),
        };

        return StreamBuilder<List<ChallengeModel>>(
          stream: widget.challengeService.getJoinedChallenges(userId: currentUserId),
          builder: (context, challengesSnapshot) {
            if (challengesSnapshot.hasError) {
              return _CenteredChallengesMessage(
                message: 'Could not load challenges.\n${challengesSnapshot.error}',
              );
            }
            if (!challengesSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final challenges = challengesSnapshot.data ?? const <ChallengeModel>[];
            if (challenges.isEmpty) {
              return const _CenteredChallengesMessage(
                message:
                    'You are not part of any challenges yet.\nCreate one or accept an invite.',
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              itemCount: challenges.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final challenge = challenges[index];
                return _ChallengeCard(
                  challenge: challenge,
                  currentUserId: currentUserId,
                  usersById: usersById,
                  challengeService: widget.challengeService,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  final ChallengeModel challenge;
  final String currentUserId;
  final Map<String, Map<String, dynamic>> usersById;
  final ChallengeService challengeService;

  const _ChallengeCard({
    required this.challenge,
    required this.currentUserId,
    required this.usersById,
    required this.challengeService,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ChallengeCompletionModel>>(
      stream: challengeService.getChallengeCompletions(challengeId: challenge.challengeId),
      builder: (context, snapshot) {
        final entries = _buildChallengeLeaderboard(
          challenge: challenge,
          completions: snapshot.data ?? const <ChallengeCompletionModel>[],
          usersById: usersById,
        );
        final leader = entries.isNotEmpty ? entries.first : null;

        return Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => _ChallengeDetailPage(
                  challengeId: challenge.challengeId,
                  currentUserId: currentUserId,
                  challengeService: challengeService,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          challenge.title,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_formatDate(challenge.startDate)} - ${_formatDate(challenge.endDate)}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${challenge.participantIds.length} participants',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Row(
                    children: [
                      const Icon(Icons.emoji_events, color: Color(0xFFFFB300)),
                      const SizedBox(width: 8),
                      _UserAvatar(
                        userName: leader?.userName ?? challenge.authorName,
                        photoUrl: leader?.photoUrl,
                        radius: 22,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ChallengeDetailPage extends StatelessWidget {
  final String challengeId;
  final String currentUserId;
  final ChallengeService challengeService;

  const _ChallengeDetailPage({
    required this.challengeId,
    required this.currentUserId,
    required this.challengeService,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('Challenges')
          .doc(challengeId)
          .snapshots(),
      builder: (context, challengeSnapshot) {
        if (challengeSnapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Challenge')),
            body: _CenteredChallengesMessage(
              message: 'Could not load challenge.\n${challengeSnapshot.error}',
            ),
          );
        }
        if (!challengeSnapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!challengeSnapshot.data!.exists) {
          return Scaffold(
            appBar: AppBar(title: const Text('Challenge')),
            body: const _CenteredChallengesMessage(
              message: 'This challenge is no longer available.',
            ),
          );
        }

        final challenge = ChallengeModel.fromMap(
          challengeSnapshot.data!.data() ?? <String, dynamic>{},
        );

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('Users').snapshots(),
          builder: (context, usersSnapshot) {
            if (!usersSnapshot.hasData) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final usersById = <String, Map<String, dynamic>>{
              for (final doc in usersSnapshot.data!.docs) doc.id: doc.data(),
            };

            return StreamBuilder<List<ChallengeCompletionModel>>(
              stream: challengeService.getChallengeCompletions(
                challengeId: challenge.challengeId,
              ),
              builder: (context, completionsSnapshot) {
                final completions =
                    completionsSnapshot.data ?? const <ChallengeCompletionModel>[];
                final leaderboard = _buildChallengeLeaderboard(
                  challenge: challenge,
                  completions: completions,
                  usersById: usersById,
                );

                return Scaffold(
                  appBar: AppBar(
                    title: Text(challenge.title),
                    actions: [
                      if (challenge.authorId == currentUserId)
                        IconButton(
                          tooltip: 'Edit challenge',
                          onPressed: () async {
                            final result = await Navigator.of(context).push<_ChallengeEditorResult>(
                              MaterialPageRoute<_ChallengeEditorResult>(
                                builder: (context) => _ChallengeEditorPage(
                                  currentUserId: currentUserId,
                                  challengeService: challengeService,
                                  initialChallenge: challenge,
                                ),
                                fullscreenDialog: true,
                              ),
                            );
                            if (result == _ChallengeEditorResult.deleted && context.mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                          icon: const Icon(Icons.edit_outlined),
                        ),
                    ],
                  ),
                  body: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      _ChallengeSummaryCard(challenge: challenge),
                      const SizedBox(height: 16),
                      _ChallengeHabitsCard(habits: challenge.habits),
                      const SizedBox(height: 16),
                      _ChallengeLeaderboardCard(
                        challenge: challenge,
                        leaderboard: leaderboard,
                        onUserTap: (entry) {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (context) => _ChallengeMemberCalendarPage(
                                challenge: challenge,
                                userId: entry.userId,
                                userName: entry.userName,
                                challengeService: challengeService,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      if (challenge.participantIds.contains(currentUserId))
                        _ChallengeTodayCard(
                          challenge: challenge,
                          currentUserId: currentUserId,
                          completions: completions,
                          challengeService: challengeService,
                        ),
                      if (challenge.participantIds.contains(currentUserId))
                        const SizedBox(height: 16),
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
}

class _ChallengeSummaryCard extends StatelessWidget {
  final ChallengeModel challenge;

  const _ChallengeSummaryCard({required this.challenge});

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    challenge.title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: challenge.status == 'active'
                        ? const Color(0xFFD7F3D9)
                        : Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _capitalize(challenge.status),
                    style: TextStyle(
                      color: challenge.status == 'active'
                          ? const Color(0xFF2E7D32)
                          : Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Author: ${challenge.authorName}'),
            const SizedBox(height: 6),
            Text(
              '${_formatDate(challenge.startDate)} - ${_formatDate(challenge.endDate)}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (challenge.description.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(challenge.description),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChallengeHabitsCard extends StatelessWidget {
  final List<ChallengeHabitModel> habits;

  const _ChallengeHabitsCard({required this.habits});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Color.alphaBlend(
        Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        Theme.of(context).colorScheme.surface,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Challenge Habits',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            ...habits.map(
              (habit) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Color(habit.colorValue).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    habit.emoji.isEmpty ? habit.title : '${habit.emoji} ${habit.title}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChallengeTodayCard extends StatelessWidget {
  final ChallengeModel challenge;
  final String currentUserId;
  final List<ChallengeCompletionModel> completions;
  final ChallengeService challengeService;

  const _ChallengeTodayCard({
    required this.challenge,
    required this.currentUserId,
    required this.completions,
    required this.challengeService,
  });

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final completionByHabitId = <String, bool>{};

    for (final completion in completions) {
      final day = DateTime(
        completion.date.year,
        completion.date.month,
        completion.date.day,
      );
      if (completion.userId == currentUserId &&
          day == normalizedToday &&
          completion.completed) {
        completionByHabitId[completion.habitId] = true;
      }
    }

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Today\'s Progress',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            ...challenge.habits.map(
              (habit) => CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  habit.emoji.isEmpty ? habit.title : '${habit.emoji} ${habit.title}',
                ),
                value: completionByHabitId[habit.habitId] ?? false,
                onChanged: (value) {
                  challengeService.setChallengeHabitCompletionForDate(
                    challengeId: challenge.challengeId,
                    userId: currentUserId,
                    habitId: habit.habitId,
                    date: normalizedToday,
                    completed: value ?? false,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChallengeLeaderboardCard extends StatelessWidget {
  final ChallengeModel challenge;
  final List<_ChallengeLeaderboardEntry> leaderboard;
  final ValueChanged<_ChallengeLeaderboardEntry> onUserTap;

  const _ChallengeLeaderboardCard({
    required this.challenge,
    required this.leaderboard,
    required this.onUserTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Leaderboard',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            if (leaderboard.isEmpty)
              const Text('No one has logged challenge habits yet.')
            else
              ...leaderboard.map(
                (entry) => InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onUserTap(entry),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surface
                            .withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text(
                              '${entry.rank}.',
                              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          _UserAvatar(
                            userName: entry.userName,
                            photoUrl: entry.photoUrl,
                            radius: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(entry.userName)),
                          Text(
                            '${entry.score}',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChallengeEditorPage extends StatefulWidget {
  final String currentUserId;
  final ChallengeService challengeService;
  final ChallengeModel? initialChallenge;

  const _ChallengeEditorPage({
    required this.currentUserId,
    required this.challengeService,
    this.initialChallenge,
  });

  @override
  State<_ChallengeEditorPage> createState() => _ChallengeEditorPageState();
}

class _ChallengeEditorPageState extends State<_ChallengeEditorPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late DateTime _startDate;
  late DateTime _endDate;
  late List<_ChallengeHabitDraft> _habitDrafts;
  final Set<String> _selectedFriendIds = <String>{};
  bool _saving = false;

  bool get _isEdit => widget.initialChallenge != null;
  bool get _canDeleteChallenge =>
      _isEdit && widget.initialChallenge!.authorId == widget.currentUserId;

  DateTime get _today => _normalizeDay(DateTime.now());

  String? get _startDateError {
    final normalizedStartDate = _normalizeDay(_startDate);
    final initialStartDate = widget.initialChallenge == null
        ? null
        : _normalizeDay(widget.initialChallenge!.startDate);

    if (normalizedStartDate.isBefore(_today) &&
        (!_isEdit || normalizedStartDate != initialStartDate)) {
      return 'Start date cannot be before today.';
    }

    return null;
  }

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.initialChallenge?.title ?? '',
    );
    _descriptionController = TextEditingController(
      text: widget.initialChallenge?.description ?? '',
    );
    _startDate = widget.initialChallenge?.startDate ?? DateTime.now();
    _endDate = widget.initialChallenge?.endDate ?? DateTime.now().add(const Duration(days: 6));
    _habitDrafts =
        widget.initialChallenge?.habits
            .map(
              (habit) => _ChallengeHabitDraft(
                habitId: habit.habitId,
                titleController: TextEditingController(text: habit.title),
                emojiController: TextEditingController(text: habit.emoji),
                colorValue: habit.colorValue,
              ),
            )
            .toList() ??
        <_ChallengeHabitDraft>[
          _ChallengeHabitDraft(
            habitId: _buildChallengeHabitId(),
            titleController: TextEditingController(),
            emojiController: TextEditingController(),
            colorValue: _challengeColorPresets.first,
          ),
        ];

    _selectedFriendIds.addAll(widget.initialChallenge?.pendingInviteUserIds ?? const <String>[]);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    for (final habit in _habitDrafts) {
      habit.titleController.dispose();
      habit.emojiController.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initialDate = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = DateTime(picked.year, picked.month, picked.day);
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      } else {
        _endDate = DateTime(picked.year, picked.month, picked.day);
      }
    });
  }

  void _addHabit() {
    setState(() {
      _habitDrafts.add(
        _ChallengeHabitDraft(
          habitId: _buildChallengeHabitId(),
          titleController: TextEditingController(),
          emojiController: TextEditingController(),
          colorValue: _challengeColorPresets.first,
        ),
      );
    });
  }

  void _removeHabit(_ChallengeHabitDraft draft) {
    if (_habitDrafts.length == 1) return;
    setState(() {
      _habitDrafts.remove(draft);
      draft.titleController.dispose();
      draft.emojiController.dispose();
    });
  }

  Future<void> _deleteChallenge() async {
    final challenge = widget.initialChallenge;
    if (challenge == null || !_canDeleteChallenge) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete challenge'),
          content: Text(
            'Are you sure you want to delete "${challenge.title}"? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true || !mounted) return;

    setState(() => _saving = true);
    try {
      await widget.challengeService.deleteChallenge(
        challenge: challenge,
        currentUserId: widget.currentUserId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(_ChallengeEditorResult.deleted);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete challenge: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _save(String authorName) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final startDateError = _startDateError;
    if (startDateError != null) {
      setState(() {});
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(startDateError)));
      return;
    }
    if (_endDate.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End date must be on or after start date.')),
      );
      return;
    }

    setState(() => _saving = true);
    final habits = _habitDrafts
        .map(
          (draft) => ChallengeHabitModel(
            habitId: draft.habitId,
            title: draft.titleController.text.trim(),
            colorValue: draft.colorValue,
            emoji: draft.emojiController.text.trim(),
          ),
        )
        .toList();

    try {
      if (_isEdit) {
        await widget.challengeService.updateChallenge(
          challenge: widget.initialChallenge!,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          startDate: _startDate,
          endDate: _endDate,
          habits: habits,
          invitedUserIds: _selectedFriendIds.toList(),
        );
      } else {
        await widget.challengeService.createChallenge(
          authorId: widget.currentUserId,
          authorName: authorName,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          startDate: _startDate,
          endDate: _endDate,
          habits: habits,
          invitedUserIds: _selectedFriendIds.toList(),
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to save challenge: $e')));
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('Users')
          .doc(widget.currentUserId)
          .snapshots(),
      builder: (context, currentUserSnapshot) {
        final currentUserData =
            currentUserSnapshot.data?.data() ?? <String, dynamic>{};
        final authorName = (currentUserData['name'] as String? ?? 'User').trim();
        final friendIds =
            (currentUserData['friends'] as List<dynamic>? ?? <dynamic>[])
                .map((value) => value.toString())
                .toSet();

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('Users').snapshots(),
          builder: (context, usersSnapshot) {
            final friendDocs = usersSnapshot.data?.docs
                    .where(
                      (doc) =>
                          friendIds.contains(doc.id) && !isAdminUserData(doc.data()),
                    )
                    .toList() ??
                <QueryDocumentSnapshot<Map<String, dynamic>>>[];

            return Scaffold(
              appBar: AppBar(
                title: Text(_isEdit ? 'Edit Challenge' : 'Create Challenge'),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Center(
                      child: FilledButton(
                        onPressed: _saving ? null : () => _save(authorName),
                        child: Text(_saving ? 'Saving...' : 'Save'),
                      ),
                    ),
                  ),
                ],
              ),
              body: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    TextFormField(
                      controller: _titleController,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      decoration: const InputDecoration(labelText: 'Title'),
                      validator: (value) {
                        return validateRequiredMaxLength(
                          value,
                          fieldName: 'Title',
                          maxLength: InputLimits.shortLabel,
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      minLines: 3,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        alignLabelWithHint: true,
                      ),
                      validator: (value) {
                        return validateOptionalMaxLength(
                          value,
                          fieldName: 'Description',
                          maxLength: InputLimits.description,
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () => _pickDate(isStart: true),
                            child: Text('Start: ${_formatDate(_startDate)}'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () => _pickDate(isStart: false),
                            child: Text('End: ${_formatDate(_endDate)}'),
                          ),
                        ),
                      ],
                    ),
                    if (_startDateError != null) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _startDateError!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Challenge Habits',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _addHabit,
                          icon: const Icon(Icons.add),
                          label: const Text('Add habit'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ..._habitDrafts.map(
                      (draft) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _ChallengeHabitDraftCard(
                          draft: draft,
                          onRemove: _habitDrafts.length == 1
                              ? null
                              : () => _removeHabit(draft),
                          removeLabel: _isEdit ? 'Delete habit' : 'Remove',
                          onChanged: () => setState(() {}),
                        ),
                      ),
                    ),
                    if (_canDeleteChallenge) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _deleteChallenge,
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete challenge'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.error,
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.error,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Invite Friends',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (friendDocs.isEmpty)
                      const Text('You do not have any friends to invite yet.')
                    else
                      ...friendDocs.map((friendDoc) {
                        final friendData = friendDoc.data();
                        final friendName =
                            (friendData['name'] as String? ?? 'Friend').trim();
                        final selected = _selectedFriendIds.contains(friendDoc.id);
                        final alreadyParticipant =
                            widget.initialChallenge?.participantIds.contains(friendDoc.id) ??
                                false;
                        return CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(friendName),
                          subtitle: alreadyParticipant
                              ? const Text('Already joined')
                              : null,
                          value: selected || alreadyParticipant,
                          onChanged: alreadyParticipant
                              ? null
                              : (value) {
                                  setState(() {
                                    if (value ?? false) {
                                      _selectedFriendIds.add(friendDoc.id);
                                    } else {
                                      _selectedFriendIds.remove(friendDoc.id);
                                    }
                                  });
                                },
                        );
                      }),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ChallengeHabitDraftCard extends StatelessWidget {
  final _ChallengeHabitDraft draft;
  final VoidCallback? onRemove;
  final String removeLabel;
  final VoidCallback onChanged;

  const _ChallengeHabitDraftCard({
    required this.draft,
    required this.onRemove,
    required this.removeLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            TextFormField(
              controller: draft.titleController,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              decoration: const InputDecoration(labelText: 'Habit title'),
              validator: (value) {
                return validateRequiredMaxLength(
                  value,
                  fieldName: 'Habit title',
                  maxLength: InputLimits.shortLabel,
                );
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: draft.emojiController,
              inputFormatters: <TextInputFormatter>[
                LengthLimitingTextInputFormatter(1),
              ],
              decoration: const InputDecoration(
                labelText: 'Emoji',
                helperText: 'Optional.',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _challengeColorPresets
                  .map(
                    (colorValue) => GestureDetector(
                      onTap: () {
                        draft.colorValue = colorValue;
                        onChanged();
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Color(colorValue),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: draft.colorValue == colorValue
                                ? Theme.of(context).colorScheme.primary
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            if (onRemove != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(removeLabel),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _ChallengeEditorResult { deleted }

class _ChallengeMemberCalendarPage extends StatefulWidget {
  final ChallengeModel challenge;
  final String userId;
  final String userName;
  final ChallengeService challengeService;

  const _ChallengeMemberCalendarPage({
    required this.challenge,
    required this.userId,
    required this.userName,
    required this.challengeService,
  });

  @override
  State<_ChallengeMemberCalendarPage> createState() =>
      _ChallengeMemberCalendarPageState();
}

class _ChallengeMemberCalendarPageState extends State<_ChallengeMemberCalendarPage> {
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    _visibleMonth = DateTime(
      widget.challenge.startDate.year,
      widget.challenge.startDate.month,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ChallengeCompletionModel>>(
      stream: widget.challengeService.getChallengeCompletions(
        challengeId: widget.challenge.challengeId,
      ),
      builder: (context, snapshot) {
        final completions = (snapshot.data ?? const <ChallengeCompletionModel>[])
            .where((completion) => completion.userId == widget.userId && completion.completed)
            .toList();
        final completedHabitsByDate = <DateTime, List<ChallengeHabitModel>>{};
        final habitsById = {
          for (final habit in widget.challenge.habits) habit.habitId: habit,
        };

        for (final completion in completions) {
          final normalizedDate = DateTime(
            completion.date.year,
            completion.date.month,
            completion.date.day,
          );
          final habit = habitsById[completion.habitId];
          if (habit == null) continue;
          final list = completedHabitsByDate.putIfAbsent(
            normalizedDate,
            () => <ChallengeHabitModel>[],
          );
          if (!list.any((item) => item.habitId == habit.habitId)) {
            list.add(habit);
          }
        }

        return Scaffold(
          appBar: AppBar(title: Text('${widget.userName} Calendar')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _ChallengeHabitsCard(habits: widget.challenge.habits),
              const SizedBox(height: 16),
              _ChallengeCalendarHeader(
                visibleMonth: _visibleMonth,
                onPrevious: () {
                  setState(() {
                    _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1);
                  });
                },
                onNext: () {
                  setState(() {
                    _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1);
                  });
                },
              ),
              const SizedBox(height: 16),
              _ChallengeMemberMonthCalendar(
                visibleMonth: _visibleMonth,
                completedHabitsByDate: completedHabitsByDate,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ChallengeCalendarHeader extends StatelessWidget {
  final DateTime visibleMonth;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _ChallengeCalendarHeader({
    required this.visibleMonth,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(10),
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
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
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
      ),
    );
  }
}

class _ChallengeMemberMonthCalendar extends StatelessWidget {
  final DateTime visibleMonth;
  final Map<DateTime, List<ChallengeHabitModel>> completedHabitsByDate;

  const _ChallengeMemberMonthCalendar({
    required this.visibleMonth,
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
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            children: _weekdayLabels
                .map(
                  (label) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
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
              if (day == null) return const SizedBox.shrink();
              final date = DateTime(visibleMonth.year, visibleMonth.month, day);
              final habits = completedHabitsByDate[date] ?? const <ChallengeHabitModel>[];
              return _ChallengeDayCell(
                dayNumber: day,
                date: date,
                habits: habits,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ChallengeDayCell extends StatelessWidget {
  final int dayNumber;
  final DateTime date;
  final List<ChallengeHabitModel> habits;

  const _ChallengeDayCell({
    required this.dayNumber,
    required this.date,
    required this.habits,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: habits.isEmpty
          ? null
          : () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text('${_monthName(date.month)} ${date.day}, ${date.year}'),
                content: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: habits
                        .map(
                          (habit) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Color(habit.colorValue),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                habit.emoji.isEmpty
                                    ? habit.title
                                    : '${habit.emoji} ${habit.title}',
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            ),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$dayNumber'),
            const SizedBox(height: 6),
            ...habits.take(3).map(
              (habit) => Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Container(
                  width: double.infinity,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Color(habit.colorValue),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
            if (habits.length > 3)
              Text(
                'and ${habits.length - 3} more',
                style: Theme.of(context).textTheme.labelSmall,
              ),
          ],
        ),
      ),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  final String userName;
  final String? photoUrl;
  final double radius;

  const _UserAvatar({
    required this.userName,
    required this.photoUrl,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      backgroundImage:
          photoUrl != null && photoUrl!.trim().isNotEmpty ? NetworkImage(photoUrl!) : null,
      child: photoUrl == null || photoUrl!.trim().isEmpty
          ? Text(
              userName.isEmpty ? 'U' : userName.substring(0, 1).toUpperCase(),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            )
          : null,
    );
  }
}

class _CenteredChallengesMessage extends StatelessWidget {
  final String message;

  const _CenteredChallengesMessage({required this.message});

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

class _ChallengeHabitDraft {
  final String habitId;
  final TextEditingController titleController;
  final TextEditingController emojiController;
  int colorValue;

  _ChallengeHabitDraft({
    required this.habitId,
    required this.titleController,
    required this.emojiController,
    required this.colorValue,
  });
}

class _ChallengeLeaderboardEntry {
  final int rank;
  final String userId;
  final String userName;
  final String? photoUrl;
  final int score;
  final List<DateTime> orderedCompletionMoments;

  const _ChallengeLeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.userName,
    required this.photoUrl,
    required this.score,
    required this.orderedCompletionMoments,
  });

  bool tiesWith(_ChallengeLeaderboardEntry other) {
    return score == other.score && _compareCompletionAdvantage(this, other) == 0;
  }
}

List<_ChallengeLeaderboardEntry> _buildChallengeLeaderboard({
  required ChallengeModel challenge,
  required List<ChallengeCompletionModel> completions,
  required Map<String, Map<String, dynamic>> usersById,
}) {
  final challengeHabitIds = challenge.habits.map((habit) => habit.habitId).toSet();
  final relevantCompletions = completions.where((completion) {
    final normalizedDate = DateTime(
      completion.date.year,
      completion.date.month,
      completion.date.day,
    );
    return completion.completed &&
        challengeHabitIds.contains(completion.habitId) &&
        !normalizedDate.isBefore(_normalizeDay(challenge.startDate)) &&
        !normalizedDate.isAfter(_normalizeDay(challenge.endDate));
  });

  final scoreByUserId = <String, int>{};
  final completedHabitsByUserAndDate = <String, Map<DateTime, Set<String>>>{};
  final orderedCompletionMomentsByUserId = <String, List<DateTime>>{};

  for (final completion in relevantCompletions) {
    scoreByUserId[completion.userId] = (scoreByUserId[completion.userId] ?? 0) + 1;
    orderedCompletionMomentsByUserId
        .putIfAbsent(completion.userId, () => <DateTime>[])
        .add(completion.completionMoment);
    final normalizedDate = _normalizeDay(completion.date);
    final datesByUser = completedHabitsByUserAndDate.putIfAbsent(
      completion.userId,
      () => <DateTime, Set<String>>{},
    );
    datesByUser.putIfAbsent(normalizedDate, () => <String>{}).add(completion.habitId);
  }

  final provisional = challenge.participantIds.map((userId) {
    final userData = usersById[userId] ?? <String, dynamic>{};
    final name = (userData['name'] as String? ?? 'User').trim();
    final photoUrl = userData['profileImageUrl'] as String?;

    final orderedCompletionMoments =
        (orderedCompletionMomentsByUserId[userId] ?? <DateTime>[])
          ..sort((a, b) => a.compareTo(b));

    return _ChallengeLeaderboardEntry(
      rank: 0,
      userId: userId,
      userName: name.isEmpty ? 'User' : name,
      photoUrl: photoUrl,
      score: scoreByUserId[userId] ?? 0,
      orderedCompletionMoments: orderedCompletionMoments,
    );
  }).toList()
    ..sort((a, b) {
      final scoreCompare = b.score.compareTo(a.score);
      if (scoreCompare != 0) return scoreCompare;

      final completionAdvantageCompare = _compareCompletionAdvantage(a, b);
      if (completionAdvantageCompare != 0) {
        return completionAdvantageCompare;
      }
      return a.userName.compareTo(b.userName);
    });

  final ranked = <_ChallengeLeaderboardEntry>[];
  for (var index = 0; index < provisional.length; index++) {
    final entry = provisional[index];
    final rank = index == 0
        ? 1
        : (entry.tiesWith(provisional[index - 1]) ? ranked.last.rank : index + 1);
    ranked.add(
      _ChallengeLeaderboardEntry(
        rank: rank,
        userId: entry.userId,
        userName: entry.userName,
        photoUrl: entry.photoUrl,
        score: entry.score,
        orderedCompletionMoments: entry.orderedCompletionMoments,
      ),
    );
  }
  return ranked;
}

int _compareCompletionAdvantage(
  _ChallengeLeaderboardEntry a,
  _ChallengeLeaderboardEntry b,
) {
  final sharedLength = a.orderedCompletionMoments.length < b.orderedCompletionMoments.length
      ? a.orderedCompletionMoments.length
      : b.orderedCompletionMoments.length;

  var aEarlierCount = 0;
  var bEarlierCount = 0;

  for (var index = 0; index < sharedLength; index++) {
    final comparison = a.orderedCompletionMoments[index].compareTo(
      b.orderedCompletionMoments[index],
    );
    if (comparison < 0) {
      aEarlierCount++;
    } else if (comparison > 0) {
      bEarlierCount++;
    }
  }

  if (aEarlierCount == bEarlierCount) {
    return 0;
  }
  return bEarlierCount.compareTo(aEarlierCount);
}

DateTime _normalizeDay(DateTime date) {
  return DateTime(date.year, date.month, date.day);
}

String _buildChallengeHabitId() {
  return DateTime.now().microsecondsSinceEpoch.toString();
}

String _formatDate(DateTime date) {
  final dd = date.day.toString().padLeft(2, '0');
  final mm = date.month.toString().padLeft(2, '0');
  return '$dd.$mm.${date.year}';
}

String _capitalize(String value) {
  if (value.isEmpty) return value;
  return value[0].toUpperCase() + value.substring(1);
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
