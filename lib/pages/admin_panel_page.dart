import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:habit_tracker/pages/main_navigation_page.dart';
import 'package:habit_tracker/utils/admin_config.dart';
import 'package:habit_tracker/utils/input_length_validators.dart';

const List<int> _challengeHabitColorPresets = <int>[
  0xFFFFD9E8,
  0xFFFFE4CC,
  0xFFFFF1B8,
  0xFFD7F3D9,
  0xFFD6ECFF,
  0xFFE2DAFF,
  0xFFF8D8F1,
  0xFFD8F7F0,
];

class AdminPanelPage extends StatefulWidget {
  const AdminPanelPage({super.key});

  @override
  State<AdminPanelPage> createState() => _AdminPanelPageState();
}

class _AdminPanelPageState extends State<AdminPanelPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late final List<_AdminCollectionConfig> _collections =
      <_AdminCollectionConfig>[
        _AdminCollectionConfig(
          title: 'Users',
          collection: 'Users',
          idField: 'uid',
          previewFields: const <String>['name', 'email', 'role', 'friends'],
          template: <String, dynamic>{
            'uid': '',
            'name': '',
            'email': '',
            'role': 'user',
            'friends': <String>[],
          },
        ),
        _AdminCollectionConfig(
          title: 'Habits',
          collection: 'Habits',
          idField: 'habitId',
          previewFields: const <String>['title', 'userId', 'emoji', 'colorValue'],
          template: <String, dynamic>{
            'habitId': '',
            'userId': '',
            'title': '',
            'description': '',
            'emoji': '',
            'colorValue': 4294955496,
          },
        ),
        _AdminCollectionConfig(
          title: 'Habit Logs',
          collection: 'HabitLogs',
          idField: 'logId',
          previewFields: const <String>['userId', 'habitId', 'completed', 'date'],
          template: <String, dynamic>{
            'logId': '',
            'userId': '',
            'habitId': '',
            'completed': false,
            'date': Timestamp.fromDate(DateTime(2026, 1, 1)),
          },
        ),
        _AdminCollectionConfig(
          title: 'Challenges',
          collection: 'Challenges',
          idField: 'challengeId',
          previewFields: const <String>[
            'title',
            'authorName',
            'status',
            'participantIds',
          ],
          template: <String, dynamic>{
            'challengeId': '',
            'title': '',
            'description': '',
            'authorId': '',
            'authorName': '',
            'habits': <dynamic>[],
            'participantIds': <dynamic>[],
            'pendingInviteUserIds': <dynamic>[],
            'startDate': Timestamp.fromDate(DateTime(2026, 1, 1)),
            'endDate': Timestamp.fromDate(DateTime(2026, 1, 7)),
            'status': 'upcoming',
          },
        ),
        _AdminCollectionConfig(
          title: 'Invites',
          collection: 'ChallengeInvites',
          idField: 'inviteId',
          previewFields: const <String>[
            'senderName',
            'receiverId',
            'challengeTitle',
            'status',
          ],
          template: <String, dynamic>{
            'inviteId': '',
            'challengeId': '',
            'challengeTitle': '',
            'senderId': '',
            'senderName': '',
            'receiverId': '',
            'status': 'pending',
          },
        ),
        _AdminCollectionConfig(
          title: 'Completions',
          collection: 'ChallengeCompletions',
          idField: 'completionId',
          previewFields: const <String>[
            'challengeId',
            'userId',
            'habitId',
            'completed',
          ],
          template: <String, dynamic>{
            'completionId': '',
            'challengeId': '',
            'userId': '',
            'habitId': '',
            'completed': false,
            'date': Timestamp.fromDate(DateTime(2026, 1, 1)),
          },
        ),
        _AdminCollectionConfig(
          title: 'Friend Requests',
          collection: 'FriendRequests',
          idField: 'requestId',
          previewFields: const <String>['senderName', 'receiverId', 'status'],
          template: const <String, dynamic>{
            'requestId': '',
            'senderId': '',
            'senderName': '',
            'receiverId': '',
            'status': 'pending',
          },
        ),
        _AdminCollectionConfig(
          title: 'Notifications',
          collection: 'Notifications',
          idField: 'notificationId',
          previewFields: const <String>['title', 'targetUserId', 'type', 'read'],
          template: const <String, dynamic>{
            'notificationId': '',
            'targetUserId': '',
            'type': '',
            'title': '',
            'body': '',
            'read': false,
          },
        ),
      ];

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainNavigationPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: _collections.length,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F7FB),
        appBar: AppBar(
          elevation: 0,
          backgroundColor: const Color(0xFF0F172A),
          foregroundColor: Colors.white,
          title: const Text('Admin Panel'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white24),
                ),
              ),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: const Color(0xFFF59E0B),
            tabs: _collections.map((config) => Tab(text: config.title)).toList(),
          ),
        ),
        body: TabBarView(
          children: _collections
              .map(
                (config) => _AdminCollectionView(
                  firestore: _firestore,
                  config: config,
                  accentColor: colorScheme.primary,
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _AdminCollectionView extends StatefulWidget {
  final FirebaseFirestore firestore;
  final _AdminCollectionConfig config;
  final Color accentColor;

  const _AdminCollectionView({
    required this.firestore,
    required this.config,
    required this.accentColor,
  });

  @override
  State<_AdminCollectionView> createState() => _AdminCollectionViewState();
}

class _AdminCollectionViewState extends State<_AdminCollectionView> {
  late Future<Map<String, Map<String, String>>> _previewReferencesFuture;

  @override
  void initState() {
    super.initState();
    _previewReferencesFuture = _loadPreviewReferences();
  }

  @override
  void didUpdateWidget(covariant _AdminCollectionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config.collection != widget.config.collection ||
        oldWidget.config.previewFields.join('|') !=
            widget.config.previewFields.join('|')) {
      _previewReferencesFuture = _loadPreviewReferences();
    }
  }

  Future<Map<String, Map<String, String>>> _loadPreviewReferences() async {
    final collections = widget.config.previewFields
        .map(_previewReferenceCollectionForField)
        .whereType<String>()
        .toSet();

    if (collections.isEmpty) {
      return const <String, Map<String, String>>{};
    }

    final result = <String, Map<String, String>>{};
    for (final collection in collections) {
      final snapshot = await widget.firestore.collection(collection).get();
      result[collection] = <String, String>{
        for (final doc in snapshot.docs)
          doc.id: _referenceLabelForDocument(
            collection: collection,
            documentId: doc.id,
            data: doc.data(),
          ),
      };
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, Map<String, String>>>(
      future: _previewReferencesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final previewReferences =
            snapshot.data ?? const <String, Map<String, String>>{};

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: widget.firestore
              .collection(widget.config.collection)
              .snapshots(),
          builder: (context, docsSnapshot) {
            if (docsSnapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Failed to load ${widget.config.title}.\n${docsSnapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (!docsSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final docs = docsSnapshot.data!.docs.toList()
              ..sort((a, b) => a.id.compareTo(b.id));

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.config.title,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${docs.length} documents in ${widget.config.collection}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () => _openEditor(context),
                          icon: const Icon(Icons.add),
                          label: const Text('Add document'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.all(12),
                    child: DataTable(
                      headingRowColor: WidgetStatePropertyAll(
                        widget.accentColor.withValues(alpha: 0.08),
                      ),
                      columns: <DataColumn>[
                        const DataColumn(label: Text('Document ID')),
                        ...widget.config.previewFields.map(
                          (field) => DataColumn(label: Text(field)),
                        ),
                        const DataColumn(label: Text('Actions')),
                      ],
                      rows: docs.isEmpty
                          ? <DataRow>[
                              DataRow(
                                cells: List<DataCell>.generate(
                                  widget.config.previewFields.length + 2,
                                  (index) => DataCell(
                                    Text(index == 0 ? 'No documents' : '-'),
                                  ),
                                ),
                              ),
                            ]
                          : docs.map((doc) {
                              final data = doc.data();
                              return DataRow(
                                cells: <DataCell>[
                                  DataCell(
                                    SizedBox(
                                      width: 170,
                                      child: Text(
                                        doc.id,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  ...widget.config.previewFields.map(
                                    (field) => DataCell(
                                      SizedBox(
                                        width: 180,
                                        child: Text(
                                          _formatPreviewFieldValue(
                                            fieldName: field,
                                            value: data[field],
                                            previewReferences:
                                                previewReferences,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    SizedBox(
                                      width: 200,
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton(
                                              onPressed: () => _openEditor(
                                                context,
                                                documentId: doc.id,
                                                initialData: data,
                                              ),
                                              child: const Text('Edit'),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: OutlinedButton(
                                              onPressed: () => _confirmDelete(
                                                context,
                                                documentId: doc.id,
                                                data: data,
                                              ),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    Theme.of(context)
                                                        .colorScheme
                                                        .error,
                                                side: BorderSide(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .error,
                                                ),
                                              ),
                                              child: const Text('Delete'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _formatPreviewFieldValue({
    required String fieldName,
    required dynamic value,
    required Map<String, Map<String, String>> previewReferences,
  }) {
    final collection = _previewReferenceCollectionForField(fieldName);
    if (collection == null) {
      return _previewValue(value);
    }

    final labelsById = previewReferences[collection] ?? const <String, String>{};
    if (value is List) {
      final labels = value
          .map((item) => labelsById[item.toString()] ?? item.toString())
          .toList();
      return labels.isEmpty ? '-' : labels.join(', ');
    }

    final rawId = value?.toString();
    if (rawId == null || rawId.isEmpty) {
      return '-';
    }
    return labelsById[rawId] ?? rawId;
  }

  Future<void> _openEditor(
    BuildContext context, {
    String? documentId,
    Map<String, dynamic>? initialData,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _AdminDocumentFormDialog(
        config: widget.config,
        documentId: documentId,
        initialData: initialData,
        onSave: (targetId, payload) async {
          await widget.firestore
              .collection(widget.config.collection)
              .doc(targetId)
              .set(payload);
          if (mounted) {
            setState(() {
              _previewReferencesFuture = _loadPreviewReferences();
            });
          }
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context, {
    required String documentId,
    required Map<String, dynamic> data,
  }) async {
    final isProtectedAdmin =
        widget.config.collection == 'Users' && isAdminUserData(data);
    if (isProtectedAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The admin account cannot be deleted.')),
      );
      return;
    }

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete document'),
          content: Text(
            'Delete document "$documentId" from ${widget.config.collection}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true) return;

    try {
      await widget.firestore
          .collection(widget.config.collection)
          .doc(documentId)
          .delete();
      if (mounted) {
        setState(() {
          _previewReferencesFuture = _loadPreviewReferences();
        });
      }
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete failed: $error')),
      );
    }
  }
}

class _AdminDocumentFormDialog extends StatefulWidget {
  final _AdminCollectionConfig config;
  final String? documentId;
  final Map<String, dynamic>? initialData;
  final Future<void> Function(String targetId, Map<String, dynamic> payload) onSave;

  const _AdminDocumentFormDialog({
    required this.config,
    required this.documentId,
    required this.initialData,
    required this.onSave,
  });

  @override
  State<_AdminDocumentFormDialog> createState() => _AdminDocumentFormDialogState();
}

class _AdminDocumentFormDialogState extends State<_AdminDocumentFormDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers =
      <String, TextEditingController>{};
  final Map<String, dynamic> _fieldValues = <String, dynamic>{};
  late final Map<String, _AdminFieldSpec> _fieldSpecs;
  late final List<String> _fieldNames;
  Map<String, List<_ReferenceOption>> _referenceOptions =
      <String, List<_ReferenceOption>>{};
  bool _loadingReferences = true;
  bool _saving = false;

  bool get _isEdit => widget.documentId != null;

  @override
  void initState() {
    super.initState();
    final source = _prepareFormData(widget.config, widget.initialData);
    _fieldNames = source.keys
        .where((key) => key != widget.config.idField && !_isSystemManagedField(key))
        .toList(growable: false);
    _fieldSpecs = <String, _AdminFieldSpec>{
      for (final fieldName in _fieldNames)
        fieldName: _fieldSpecFor(
          config: widget.config,
          fieldName: fieldName,
          rawValue: source[fieldName],
        ),
    };

    for (final fieldName in _fieldNames) {
      final spec = _fieldSpecs[fieldName]!;
      final initialValue = _coerceInitialValue(spec, source[fieldName]);
      _fieldValues[fieldName] = initialValue;
      if (_usesTextController(spec)) {
        _controllers[fieldName] = TextEditingController(
          text: _textValueForSpec(spec, initialValue),
        );
      }
    }

    _loadReferenceOptions();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadReferenceOptions() async {
    final collections = _fieldSpecs.values
        .map((spec) => spec.referenceCollection)
        .whereType<String>()
        .toSet();

    if (collections.isEmpty) {
      _loadingReferences = false;
      _syncDerivedFields();
      return;
    }

    try {
      final snapshots = await Future.wait(
        collections.map(
          (collection) =>
              FirebaseFirestore.instance.collection(collection).get(),
        ),
      );

      final loadedOptions = <String, List<_ReferenceOption>>{};
      for (var i = 0; i < collections.length; i++) {
        final collection = collections.elementAt(i);
        final docs = snapshots[i].docs;
        final options = docs
            .map(
              (doc) => _ReferenceOption(
                id: doc.id,
                label: _referenceLabelForDocument(
                  collection: collection,
                  documentId: doc.id,
                  data: doc.data(),
                ),
                data: doc.data(),
              ),
            )
            .toList()
          ..sort(
            (first, second) => first.label.toLowerCase().compareTo(
                  second.label.toLowerCase(),
                ),
          );
        loadedOptions[collection] = options;
      }

      if (!mounted) return;
      setState(() {
        _referenceOptions = loadedOptions;
        _loadingReferences = false;
        _syncDerivedFields();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingReferences = false;
      });
    }
  }

  bool _usesTextController(_AdminFieldSpec spec) {
    return spec.type == _AdminFieldType.text ||
        spec.type == _AdminFieldType.multiline ||
        spec.type == _AdminFieldType.email ||
        spec.type == _AdminFieldType.integer ||
        spec.readOnly;
  }

  dynamic _coerceInitialValue(_AdminFieldSpec spec, dynamic rawValue) {
    switch (spec.type) {
      case _AdminFieldType.boolean:
        return rawValue is bool ? rawValue : false;
      case _AdminFieldType.date:
        if (rawValue is Timestamp) return rawValue.toDate();
        if (rawValue is DateTime) return rawValue;
        if (rawValue is String && rawValue.isNotEmpty) {
          return DateTime.tryParse(rawValue);
        }
        return null;
      case _AdminFieldType.multiReference:
        if (spec.fieldName == 'habits' && rawValue is List) {
          return rawValue
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
        if (rawValue is List) {
          return rawValue.map((item) => item.toString()).toList();
        }
        return <String>[];
      case _AdminFieldType.reference:
      case _AdminFieldType.dropdown:
        return rawValue?.toString().trim();
      case _AdminFieldType.integer:
        return rawValue?.toString() ?? '';
      case _AdminFieldType.text:
      case _AdminFieldType.multiline:
      case _AdminFieldType.email:
        return rawValue?.toString() ?? '';
    }
  }

  String _textValueForSpec(_AdminFieldSpec spec, dynamic value) {
    if (spec.type == _AdminFieldType.integer) {
      return value?.toString() ?? '';
    }
    return value?.toString() ?? '';
  }

  _ReferenceOption? _findReferenceOption(String collection, String? id) {
    if (id == null || id.isEmpty) return null;
    for (final option in _referenceOptions[collection] ?? const <_ReferenceOption>[]) {
      if (option.id == id) return option;
    }
    return null;
  }

  List<_ReferenceOption> _allReferenceOptions(String collection) {
    return _referenceOptions[collection] ?? const <_ReferenceOption>[];
  }

  _ReferenceOption? _selectedChallengeOption() {
    return _findReferenceOption(
      'Challenges',
      (_fieldValues['challengeId'] as String?)?.trim(),
    );
  }

  List<_ReferenceOption> _buildChallengeHabitOptions() {
    final challengeOption = _selectedChallengeOption();
    if (challengeOption == null) {
      return const <_ReferenceOption>[];
    }

    return (challengeOption.data['habits'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .map((habit) {
          final title = habit['title']?.toString().trim() ?? '';
          final emoji = habit['emoji']?.toString().trim() ?? '';
          final label = emoji.isEmpty ? title : '$emoji $title';
          return _ReferenceOption(
            id: habit['habitId']?.toString() ?? '',
            label: label.isEmpty ? (habit['habitId']?.toString() ?? '') : label,
            data: habit,
          );
        })
        .where((option) => option.id.isNotEmpty)
        .toList()
      ..sort(
        (first, second) => first.label.toLowerCase().compareTo(
              second.label.toLowerCase(),
            ),
      );
  }

  List<_ReferenceOption> _availableReferenceOptionsForField(
    String fieldName,
    _AdminFieldSpec spec,
  ) {
    final collection = spec.referenceCollection;
    if (collection == null) {
      return const <_ReferenceOption>[];
    }

    if (widget.config.collection == 'HabitLogs' && fieldName == 'habitId') {
      final selectedUserId = (_fieldValues['userId'] as String?)?.trim() ?? '';
      if (selectedUserId.isEmpty) {
        return const <_ReferenceOption>[];
      }
      return _allReferenceOptions(collection)
          .where(
            (option) => option.data['userId']?.toString().trim() == selectedUserId,
          )
          .toList();
    }

    if (widget.config.collection == 'ChallengeCompletions') {
      if (fieldName == 'userId') {
        final challengeOption = _selectedChallengeOption();
        if (challengeOption == null) {
          return const <_ReferenceOption>[];
        }
        final participantIds = (challengeOption.data['participantIds']
                    as List<dynamic>? ??
                const <dynamic>[])
            .map((item) => item.toString())
            .toSet();
        return _allReferenceOptions('Users')
            .where((option) => participantIds.contains(option.id))
            .toList();
      }

      if (fieldName == 'habitId') {
        return _buildChallengeHabitOptions();
      }
    }

    if (widget.config.collection == 'ChallengeInvites' &&
        fieldName == 'receiverId') {
      final challengeOption = _selectedChallengeOption();
      if (challengeOption == null) {
        return const <_ReferenceOption>[];
      }

      final senderId = (_fieldValues['senderId'] as String?)?.trim() ?? '';
      final excludedIds = <String>{
        senderId,
        ...(challengeOption.data['participantIds'] as List<dynamic>? ??
                const <dynamic>[])
            .map((item) => item.toString()),
        ...(challengeOption.data['pendingInviteUserIds'] as List<dynamic>? ??
                const <dynamic>[])
            .map((item) => item.toString()),
      }..remove('');

      return _allReferenceOptions('Users')
          .where((option) => !excludedIds.contains(option.id))
          .toList();
    }

    if (widget.config.collection == 'FriendRequests' && fieldName == 'receiverId') {
      final senderId = (_fieldValues['senderId'] as String?)?.trim() ?? '';
      return _allReferenceOptions(collection)
          .where((option) => option.id != senderId)
          .toList();
    }

    return _allReferenceOptions(collection);
  }

  String? _referenceBlockedReason(String fieldName) {
    if (widget.config.collection == 'HabitLogs' && fieldName == 'habitId') {
      final selectedUserId = (_fieldValues['userId'] as String?)?.trim() ?? '';
      if (selectedUserId.isEmpty) {
        return 'Select a user first to load only that user\'s habits.';
      }
    }

    if (widget.config.collection == 'ChallengeCompletions') {
      final challengeId = (_fieldValues['challengeId'] as String?)?.trim() ?? '';
      final userId = (_fieldValues['userId'] as String?)?.trim() ?? '';
      if (fieldName == 'userId' && challengeId.isEmpty) {
        return 'Select a challenge first to load its participants.';
      }
      if (fieldName == 'habitId') {
        if (challengeId.isEmpty) {
          return 'Select a challenge first to load its habits.';
        }
        if (userId.isEmpty) {
          return 'Select a user first, then choose one of the challenge habits.';
        }
      }
    }

    if (widget.config.collection == 'ChallengeInvites' &&
        fieldName == 'receiverId') {
      final challengeId = (_fieldValues['challengeId'] as String?)?.trim() ?? '';
      final senderId = (_fieldValues['senderId'] as String?)?.trim() ?? '';
      if (challengeId.isEmpty) {
        return 'Select a challenge first to load eligible receivers.';
      }
      if (senderId.isEmpty) {
        return 'Select a sender first to load eligible receivers.';
      }
    }

    return null;
  }

  void _syncDependentReferenceSelections() {
    for (final entry in _fieldSpecs.entries) {
      final fieldName = entry.key;
      final spec = entry.value;
      if (spec.type != _AdminFieldType.reference &&
          spec.type != _AdminFieldType.multiReference) {
        continue;
      }

      final validIds = _availableReferenceOptionsForField(fieldName, spec)
          .map((option) => option.id)
          .toSet();

      if (spec.type == _AdminFieldType.reference) {
        final currentValue = (_fieldValues[fieldName] as String?)?.trim() ?? '';
        if (currentValue.isNotEmpty && !validIds.contains(currentValue)) {
          _fieldValues[fieldName] = '';
        }
        continue;
      }

      if (spec.referenceCollection == null) continue;
      final currentValues = List<String>.from(
        _fieldValues[fieldName] as List<dynamic>? ?? const <dynamic>[],
      );
      final filteredValues = currentValues
          .where((value) => validIds.contains(value))
          .toList();
      if (filteredValues.length != currentValues.length) {
        _fieldValues[fieldName] = filteredValues;
      }
    }
  }

  void _syncDerivedFields() {
    if (widget.config.collection == 'Challenges') {
      final authorOption = _findReferenceOption(
        'Users',
        _fieldValues['authorId'] as String?,
      );
      _setReadOnlyField(
        'authorName',
        authorOption?.data['name']?.toString() ?? '',
      );
    } else if (widget.config.collection == 'ChallengeInvites') {
      final senderOption = _findReferenceOption(
        'Users',
        _fieldValues['senderId'] as String?,
      );
      final challengeOption = _findReferenceOption(
        'Challenges',
        _fieldValues['challengeId'] as String?,
      );
      _setReadOnlyField(
        'senderName',
        senderOption?.data['name']?.toString() ?? '',
      );
      _setReadOnlyField(
        'challengeTitle',
        challengeOption?.data['title']?.toString() ?? '',
      );
    } else if (widget.config.collection == 'FriendRequests') {
      final senderOption = _findReferenceOption(
        'Users',
        _fieldValues['senderId'] as String?,
      );
      _setReadOnlyField(
        'senderName',
        senderOption?.data['name']?.toString() ?? '',
      );
    }

    if (widget.config.collection == 'Users') {
      final email = (_controllers['email']?.text ?? '').trim().toLowerCase();
      if (isAdminEmail(email)) {
        _fieldValues['role'] = kAdminRole;
        _fieldValues['friends'] = <String>[];
      } else if ((_fieldValues['role'] as String?) == kAdminRole) {
        _fieldValues['role'] = 'user';
      }
    }

    _syncDependentReferenceSelections();
  }

  void _setReadOnlyField(String fieldName, String value) {
    _fieldValues[fieldName] = value;
    final controller = _controllers[fieldName];
    if (controller != null && controller.text != value) {
      controller.text = value;
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    try {
      var targetId = widget.documentId ??
          FirebaseFirestore.instance.collection(widget.config.collection).doc().id;

      final payload = Map<String, dynamic>.from(
        widget.initialData ?? const <String, dynamic>{},
      );
      for (final fieldName in _fieldNames) {
        payload[fieldName] = _serializeFieldValue(fieldName);
      }

      if (widget.config.collection == 'Users' && !_isEdit) {
        targetId = await _createAuthUser(
          email: (payload['email'] as String? ?? '').trim(),
          password: (_controllers['password']?.text ?? '').trim(),
          name: (payload['name'] as String? ?? '').trim(),
        );
      }

      final normalized = _normalizePayload(
        config: widget.config,
        documentId: targetId,
        data: payload,
      );

      await widget.onSave(targetId, normalized);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<String> _createAuthUser({
    required String email,
    required String password,
    required String name,
  }) async {
    final secondaryApp = await Firebase.initializeApp(
      name: 'admin-create-user-${DateTime.now().microsecondsSinceEpoch}',
      options: Firebase.app().options,
    );

    try {
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final credential = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw Exception('Missing created user.');
      }
      if (name.trim().isNotEmpty) {
        await user.updateDisplayName(name.trim());
      }
      return user.uid;
    } finally {
      await secondaryApp.delete();
    }
  }

  dynamic _serializeFieldValue(String fieldName) {
    final spec = _fieldSpecs[fieldName]!;
    switch (spec.type) {
      case _AdminFieldType.text:
      case _AdminFieldType.multiline:
      case _AdminFieldType.email:
        return _controllers[fieldName]!.text.trim();
      case _AdminFieldType.integer:
        return int.parse(_controllers[fieldName]!.text.trim());
      case _AdminFieldType.boolean:
        return _fieldValues[fieldName] as bool? ?? false;
      case _AdminFieldType.date:
        final selectedDate = _fieldValues[fieldName] as DateTime?;
        return selectedDate == null ? null : Timestamp.fromDate(selectedDate);
      case _AdminFieldType.dropdown:
        return (_fieldValues[fieldName] as String? ?? '').trim();
      case _AdminFieldType.reference:
        return (_fieldValues[fieldName] as String? ?? '').trim();
      case _AdminFieldType.multiReference:
        if (widget.config.collection == 'Challenges' && fieldName == 'habits') {
          return (_fieldValues[fieldName] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
        final selectedIds = List<String>.from(
          _fieldValues[fieldName] as List<dynamic>? ?? const <dynamic>[],
        );
        return selectedIds;
    }
  }

  Future<void> _pickDate(String fieldName) async {
    final currentValue = _fieldValues[fieldName] as DateTime? ?? DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: currentValue,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (pickedDate == null || !mounted) return;
    setState(() {
      _fieldValues[fieldName] = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        currentValue.hour,
        currentValue.minute,
      );
    });
  }

  Future<void> _pickMultipleReferences(
    String fieldName,
    _AdminFieldSpec spec,
  ) async {
    final collection = spec.referenceCollection;
    if (collection == null) return;

    final currentSelection = List<String>.from(
      _fieldValues[fieldName] as List<dynamic>? ?? const <dynamic>[],
    );
    final options = _referenceOptions[collection] ?? const <_ReferenceOption>[];

    final result = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) {
        final selectedIds = currentSelection.toSet();
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text('Select ${spec.label.toLowerCase()}'),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: options
                        .map(
                          (option) => CheckboxListTile(
                            value: selectedIds.contains(option.id),
                            title: Text(option.label),
                            onChanged: (checked) {
                              setDialogState(() {
                                if (checked ?? false) {
                                  selectedIds.add(option.id);
                                } else {
                                  selectedIds.remove(option.id);
                                }
                              });
                            },
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(currentSelection),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(
                    selectedIds.toList()..sort(),
                  ),
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == null || !mounted) return;
    setState(() {
      _fieldValues[fieldName] = result;
      _syncDerivedFields();
    });
  }

  Future<Map<String, dynamic>?> _showChallengeHabitEditor({
    Map<String, dynamic>? initialHabit,
  }) async {
    final titleController = TextEditingController(
      text: initialHabit?['title']?.toString() ?? '',
    );
    final emojiController = TextEditingController(
      text: initialHabit?['emoji']?.toString() ?? '',
    );
    var selectedColorValue = switch (initialHabit?['colorValue']) {
      int value => value,
      num value => value.toInt(),
      String value => int.tryParse(value) ?? _challengeHabitColorPresets.first,
      _ => _challengeHabitColorPresets.first,
    };
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text(
                initialHabit == null ? 'Add challenge habit' : 'Edit challenge habit',
              ),
              content: SizedBox(
                width: 420,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: titleController,
                          autofocus: true,
                          decoration: const InputDecoration(
                            labelText: 'Habit title',
                          ),
                          validator: (value) {
                            final trimmed = (value ?? '').trim();
                            if (trimmed.isEmpty) {
                              return 'Habit title is required.';
                            }
                            if (trimmed.length > InputLimits.shortLabel) {
                              return 'Maximum length is ${InputLimits.shortLabel} characters.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: emojiController,
                          maxLength: 8,
                          decoration: const InputDecoration(
                            labelText: 'Emoji',
                            helperText: 'Optional.',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Color',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: _challengeHabitColorPresets.map((colorValue) {
                            final isSelected = selectedColorValue == colorValue;
                            return GestureDetector(
                              onTap: () {
                                setDialogState(() {
                                  selectedColorValue = colorValue;
                                });
                              },
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: Color(colorValue),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.transparent,
                                    width: 3,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (!(formKey.currentState?.validate() ?? false)) {
                      return;
                    }
                    Navigator.of(dialogContext).pop(<String, dynamic>{
                      'habitId': initialHabit?['habitId']?.toString().trim().isNotEmpty == true
                          ? initialHabit!['habitId'].toString()
                          : FirebaseFirestore.instance.collection('Challenges').doc().id,
                      'title': titleController.text.trim(),
                      'colorValue': selectedColorValue,
                      'emoji': emojiController.text.trim(),
                    });
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();
    emojiController.dispose();
    return result;
  }

  String _displayDate(DateTime? value) {
    if (value == null) return '';
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  String? _validateTextField(String fieldName, _AdminFieldSpec spec) {
    final value = _controllers[fieldName]?.text.trim() ?? '';
    if (spec.required && value.isEmpty) {
      return 'This field is required.';
    }
    if (value.isEmpty) return null;
    if (spec.maxLength != null && value.length > spec.maxLength!) {
      return 'Maximum length is ${spec.maxLength} characters.';
    }
    if (spec.type == _AdminFieldType.email &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
      return 'Enter a valid email address.';
    }
    if (spec.type == _AdminFieldType.integer &&
        int.tryParse(value) == null) {
      return 'Enter a valid whole number.';
    }
    return null;
  }

  String? _validateSelectionField(String fieldName, _AdminFieldSpec spec) {
    final value = _fieldValues[fieldName];
    if (!spec.required) return null;

    switch (spec.type) {
      case _AdminFieldType.boolean:
        return null;
      case _AdminFieldType.date:
        return value == null ? 'Please choose a date.' : null;
      case _AdminFieldType.reference:
      case _AdminFieldType.dropdown:
        return (value as String?) == null || (value as String).isEmpty
            ? spec.type == _AdminFieldType.reference
                ? _referenceBlockedReason(fieldName) ?? 'Please choose a value.'
                : 'Please choose a value.'
            : null;
      case _AdminFieldType.multiReference:
        if (widget.config.collection == 'Challenges' && fieldName == 'habits') {
          final listValue = (value as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .toList();
          return listValue.isEmpty ? 'Select at least one item.' : null;
        }
        final listValue = List<String>.from(
          value as List<dynamic>? ?? const <dynamic>[],
        );
        return listValue.isEmpty ? 'Select at least one item.' : null;
      case _AdminFieldType.text:
      case _AdminFieldType.multiline:
      case _AdminFieldType.email:
      case _AdminFieldType.integer:
        return null;
    }
  }

  Widget _buildField(String fieldName) {
    final spec = _fieldSpecs[fieldName]!;
    switch (spec.type) {
      case _AdminFieldType.text:
      case _AdminFieldType.multiline:
      case _AdminFieldType.email:
      case _AdminFieldType.integer:
        return TextFormField(
          controller: _controllers[fieldName],
          readOnly: spec.readOnly,
          obscureText: spec.obscureText,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          keyboardType: switch (spec.type) {
            _AdminFieldType.email => TextInputType.emailAddress,
            _AdminFieldType.integer => TextInputType.number,
            _ => TextInputType.text,
          },
          minLines: spec.type == _AdminFieldType.multiline ? 3 : 1,
          maxLines: spec.type == _AdminFieldType.multiline ? 5 : 1,
          maxLength: spec.maxLength,
          decoration: InputDecoration(
            labelText: spec.label,
            helperText: spec.helperText,
          ),
          validator: (_) => _validateTextField(fieldName, spec),
          onChanged: (_) {
            if (fieldName == 'email') {
              setState(_syncDerivedFields);
            }
          },
        );
      case _AdminFieldType.boolean:
        return DropdownButtonFormField<bool>(
          initialValue: _fieldValues[fieldName] as bool?,
          isExpanded: true,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          decoration: InputDecoration(
            labelText: spec.label,
            helperText: spec.helperText,
          ),
          items: const [
            DropdownMenuItem<bool>(
              value: true,
              child: _DropdownLabel(text: 'True'),
            ),
            DropdownMenuItem<bool>(
              value: false,
              child: _DropdownLabel(text: 'False'),
            ),
          ],
          selectedItemBuilder: (context) => const [
            _DropdownLabel(text: 'True'),
            _DropdownLabel(text: 'False'),
          ],
          onChanged: (value) {
            setState(() {
              _fieldValues[fieldName] = value;
            });
          },
          validator: (_) => _validateSelectionField(fieldName, spec),
        );
      case _AdminFieldType.date:
        return FormField<DateTime?>(
          initialValue: _fieldValues[fieldName] as DateTime?,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (_) => _validateSelectionField(fieldName, spec),
          builder: (fieldState) {
            return InkWell(
              onTap: _saving ? null : () async {
                await _pickDate(fieldName);
                fieldState.didChange(_fieldValues[fieldName] as DateTime?);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: spec.label,
                  helperText: spec.helperText,
                  errorText: fieldState.errorText,
                  suffixIcon: const Icon(Icons.calendar_today),
                ),
                child: Text(
                  _displayDate(_fieldValues[fieldName] as DateTime?),
                ),
              ),
            );
          },
        );
      case _AdminFieldType.dropdown:
        final currentValue = (_fieldValues[fieldName] as String?)?.trim();
        final options = spec.options ?? const <String>[];
        return DropdownButtonFormField<String>(
          initialValue: options.contains(currentValue) ? currentValue : null,
          isExpanded: true,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          decoration: InputDecoration(
            labelText: spec.label,
            helperText: spec.helperText,
          ),
          items: options
              .map(
                (option) => DropdownMenuItem<String>(
                  value: option,
                  child: _DropdownLabel(text: option),
                ),
              )
              .toList(),
          selectedItemBuilder: (context) => options
              .map((option) => const _DropdownLabel(text: ''))
              .toList()
            ..setAll(
              0,
              options.map((option) => _DropdownLabel(text: option)),
            ),
          onChanged: (value) {
            setState(() {
              _fieldValues[fieldName] = value ?? '';
              _syncDerivedFields();
            });
          },
          validator: (_) => _validateSelectionField(fieldName, spec),
        );
      case _AdminFieldType.reference:
        final options = _availableReferenceOptionsForField(fieldName, spec);
        final currentValue = (_fieldValues[fieldName] as String?)?.trim();
        final blockedReason = _referenceBlockedReason(fieldName);
        return DropdownButtonFormField<String>(
          initialValue: options.any((option) => option.id == currentValue)
              ? currentValue
              : null,
          isExpanded: true,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          decoration: InputDecoration(
            labelText: spec.label,
            helperText: blockedReason ?? spec.helperText,
          ),
          items: options
              .map(
                (option) => DropdownMenuItem<String>(
                  value: option.id,
                  child: _DropdownLabel(text: option.label),
                ),
              )
              .toList(),
          selectedItemBuilder: (context) => options
              .map((option) => _DropdownLabel(text: option.label))
              .toList(),
          onChanged: blockedReason != null
              ? null
              : (value) {
                  setState(() {
                    _fieldValues[fieldName] = value ?? '';
                    _syncDerivedFields();
                  });
                },
          validator: (_) => _validateSelectionField(fieldName, spec),
        );
      case _AdminFieldType.multiReference:
        if (widget.config.collection == 'Challenges' && fieldName == 'habits') {
          final habits = (_fieldValues[fieldName] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();

          return FormField<List<Map<String, dynamic>>>(
            initialValue: habits,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (_) => _validateSelectionField(fieldName, spec),
            builder: (fieldState) {
              return InputDecorator(
                decoration: InputDecoration(
                  labelText: spec.label,
                  helperText: spec.helperText,
                  errorText: fieldState.errorText,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (habits.isEmpty)
                      const Text('No challenge habits added yet.')
                    else
                      Column(
                        children: habits.map((habit) {
                          final title = habit['title']?.toString().trim() ?? '';
                          final emoji = habit['emoji']?.toString().trim() ?? '';
                          final colorValue = switch (habit['colorValue']) {
                            int value => value,
                            num value => value.toInt(),
                            String value =>
                              int.tryParse(value) ?? _challengeHabitColorPresets.first,
                            _ => _challengeHabitColorPresets.first,
                          };

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Color(colorValue).withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      emoji.isEmpty ? title : '$emoji $title',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Edit habit',
                                    onPressed: _saving
                                        ? null
                                        : () async {
                                            final updatedHabit =
                                                await _showChallengeHabitEditor(
                                              initialHabit: habit,
                                            );
                                            if (updatedHabit == null || !mounted) return;
                                            setState(() {
                                              final currentHabits = (_fieldValues[fieldName]
                                                          as List<dynamic>? ??
                                                      const <dynamic>[])
                                                  .whereType<Map>()
                                                  .map(
                                                    (item) => Map<String, dynamic>.from(item),
                                                  )
                                                  .toList();
                                              final index = currentHabits.indexWhere(
                                                (item) =>
                                                    item['habitId']?.toString() ==
                                                    habit['habitId']?.toString(),
                                              );
                                              if (index != -1) {
                                                currentHabits[index] = updatedHabit;
                                                _fieldValues[fieldName] = currentHabits;
                                              }
                                            });
                                            fieldState.didChange(
                                              (_fieldValues[fieldName] as List<dynamic>? ??
                                                      const <dynamic>[])
                                                  .whereType<Map>()
                                                  .map(
                                                    (item) => Map<String, dynamic>.from(item),
                                                  )
                                                  .toList(),
                                            );
                                          },
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete habit',
                                    onPressed: _saving
                                        ? null
                                        : () {
                                            setState(() {
                                              final currentHabits = (_fieldValues[fieldName]
                                                          as List<dynamic>? ??
                                                      const <dynamic>[])
                                                  .whereType<Map>()
                                                  .map(
                                                    (item) => Map<String, dynamic>.from(item),
                                                  )
                                                  .toList()
                                                ..removeWhere(
                                                  (item) =>
                                                      item['habitId']?.toString() ==
                                                      habit['habitId']?.toString(),
                                                );
                                              _fieldValues[fieldName] = currentHabits;
                                            });
                                            fieldState.didChange(
                                              (_fieldValues[fieldName] as List<dynamic>? ??
                                                      const <dynamic>[])
                                                  .whereType<Map>()
                                                  .map(
                                                    (item) => Map<String, dynamic>.from(item),
                                                  )
                                                  .toList(),
                                            );
                                          },
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _saving
                          ? null
                          : () async {
                              final newHabit = await _showChallengeHabitEditor();
                              if (newHabit == null || !mounted) return;
                              setState(() {
                                final currentHabits = (_fieldValues[fieldName]
                                            as List<dynamic>? ??
                                        const <dynamic>[])
                                    .whereType<Map>()
                                    .map((item) => Map<String, dynamic>.from(item))
                                    .toList()
                                  ..add(newHabit);
                                _fieldValues[fieldName] = currentHabits;
                              });
                              fieldState.didChange(
                                (_fieldValues[fieldName] as List<dynamic>? ??
                                        const <dynamic>[])
                                    .whereType<Map>()
                                    .map((item) => Map<String, dynamic>.from(item))
                                    .toList(),
                              );
                            },
                      icon: const Icon(Icons.add),
                      label: const Text('Add habit'),
                    ),
                  ],
                ),
              );
            },
          );
        }
        final collection = spec.referenceCollection!;
        final options = _referenceOptions[collection] ?? const <_ReferenceOption>[];
        final selectedIds = List<String>.from(
          _fieldValues[fieldName] as List<dynamic>? ?? const <dynamic>[],
        );
        final selectedLabels = selectedIds
            .map(
              (id) => options
                  .where((option) => option.id == id)
                  .map((option) => option.label)
                  .firstOrNull,
            )
            .whereType<String>()
            .toList();

        return FormField<List<String>>(
          initialValue: selectedIds,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (_) => _validateSelectionField(fieldName, spec),
          builder: (fieldState) {
            return InputDecorator(
              decoration: InputDecoration(
                labelText: spec.label,
                helperText: spec.helperText,
                errorText: fieldState.errorText,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (selectedLabels.isEmpty)
                    const Text('No items selected.')
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: selectedLabels
                          .map((label) => Chip(label: Text(label)))
                          .toList(),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () async {
                            await _pickMultipleReferences(fieldName, spec);
                            fieldState.didChange(
                              List<String>.from(
                                _fieldValues[fieldName] as List<dynamic>? ??
                                    const <dynamic>[],
                              ),
                            );
                          },
                    icon: const Icon(Icons.list_alt),
                    label: const Text('Select items'),
                  ),
                ],
              ),
            );
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _isEdit ? 'Edit ${widget.config.title}' : 'Add ${widget.config.title}',
      ),
      content: SizedBox(
        width: 760,
        child: _loadingReferences
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        initialValue: widget.documentId ?? 'Auto-generated on save',
                        enabled: false,
                        decoration: const InputDecoration(
                          labelText: 'Document ID',
                          helperText: 'This value is generated and cannot be edited.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._fieldNames.map(
                        (fieldName) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _buildField(fieldName),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : _isEdit ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}

class _AdminCollectionConfig {
  final String title;
  final String collection;
  final String idField;
  final List<String> previewFields;
  final Map<String, dynamic> template;

  const _AdminCollectionConfig({
    required this.title,
    required this.collection,
    required this.idField,
    required this.previewFields,
    required this.template,
  });
}

enum _AdminFieldType {
  text,
  multiline,
  email,
  integer,
  boolean,
  date,
  dropdown,
  reference,
  multiReference,
}

class _AdminFieldSpec {
  final String fieldName;
  final String label;
  final _AdminFieldType type;
  final bool required;
  final bool readOnly;
  final String? helperText;
  final String? referenceCollection;
  final List<String>? options;
  final int? maxLength;
  final bool obscureText;

  const _AdminFieldSpec({
    required this.fieldName,
    required this.label,
    required this.type,
    required this.required,
    this.readOnly = false,
    this.helperText,
    this.referenceCollection,
    this.options,
    this.maxLength,
    this.obscureText = false,
  });
}

class _ReferenceOption {
  final String id;
  final String label;
  final Map<String, dynamic> data;

  const _ReferenceOption({
    required this.id,
    required this.label,
    required this.data,
  });
}

class _DropdownLabel extends StatelessWidget {
  final String text;

  const _DropdownLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

String _previewValue(dynamic value) {
  if (value is Timestamp) {
    return value.toDate().toIso8601String();
  }
  if (value is List) {
    return value.join(', ');
  }
  if (value is Map) {
    return value.toString();
  }
  if (value == null) return '-';
  return value.toString();
}

String? _previewReferenceCollectionForField(String fieldName) {
  switch (fieldName) {
    case 'userId':
    case 'authorId':
    case 'senderId':
    case 'receiverId':
    case 'targetUserId':
    case 'friends':
    case 'participantIds':
    case 'pendingInviteUserIds':
      return 'Users';
    case 'habitId':
    case 'habits':
      return 'Habits';
    case 'challengeId':
      return 'Challenges';
  }
  return null;
}

Map<String, dynamic> _normalizePayload({
  required _AdminCollectionConfig config,
  required String documentId,
  required Map<String, dynamic> data,
}) {
  final normalized = Map<String, dynamic>.from(data);
  if (documentId.isNotEmpty) {
    normalized[config.idField] = documentId;
  }

  if (config.collection == 'Users') {
    final normalizedEmail =
        (normalized['email'] as String? ?? '').trim().toLowerCase();
    normalized['email'] = normalizedEmail;
    normalized.remove('password');
    if (isAdminEmail(normalizedEmail)) {
      normalized['role'] = kAdminRole;
      normalized['friends'] = <String>[];
    } else if ((normalized['role'] as String? ?? '').trim().toLowerCase() ==
        kAdminRole) {
      normalized['role'] = 'user';
    }
  }

  return normalized;
}

Map<String, dynamic> _prepareFormData(
  _AdminCollectionConfig config,
  Map<String, dynamic>? initialData,
) {
  final merged = Map<String, dynamic>.from(config.template);
  if (initialData != null) {
    merged.addAll(initialData);
  }
  if (config.collection == 'Users' && initialData == null) {
    merged['password'] = '';
  }
  return merged;
}

_AdminFieldSpec _fieldSpecFor({
  required _AdminCollectionConfig config,
  required String fieldName,
  required dynamic rawValue,
}) {
  switch (fieldName) {
    case 'email':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: 'Email',
        type: _AdminFieldType.email,
        required: true,
        maxLength: InputLimits.email,
      );
    case 'name':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: 'Name',
        type: _AdminFieldType.text,
        required: true,
        maxLength: InputLimits.personName,
      );
    case 'password':
      return const _AdminFieldSpec(
        fieldName: 'password',
        label: 'Password',
        type: _AdminFieldType.text,
        required: true,
        obscureText: true,
        maxLength: InputLimits.password,
        helperText: 'Password is required when creating a new user.',
      );
    case 'title':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: 'Title',
        type: _AdminFieldType.text,
        required: true,
        maxLength: InputLimits.shortLabel,
      );
    case 'description':
    case 'body':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: _humanizeFieldName(fieldName),
        type: _AdminFieldType.multiline,
        required: false,
        maxLength: InputLimits.description,
      );
    case 'role':
      return const _AdminFieldSpec(
        fieldName: 'role',
        label: 'Role',
        type: _AdminFieldType.dropdown,
        required: true,
        options: <String>['user', 'guest', 'admin'],
        helperText: 'Admin role is assigned automatically for admin@gmail.com.',
      );
    case 'status':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: 'Status',
        type: _AdminFieldType.dropdown,
        required: true,
        options: _statusOptionsForCollection(config.collection),
      );
    case 'completed':
    case 'read':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: _humanizeFieldName(fieldName),
        type: _AdminFieldType.boolean,
        required: true,
      );
    case 'colorValue':
      return const _AdminFieldSpec(
        fieldName: 'colorValue',
        label: 'Color value',
        type: _AdminFieldType.integer,
        required: true,
        helperText: 'Use a numeric ARGB color value.',
      );
    case 'userId':
    case 'authorId':
    case 'senderId':
    case 'receiverId':
    case 'targetUserId':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: _humanizeFieldName(fieldName),
        type: _AdminFieldType.reference,
        required: true,
        referenceCollection: 'Users',
        helperText: _helperTextForUserReference(
          collection: config.collection,
          fieldName: fieldName,
        ),
      );
    case 'friends':
    case 'participantIds':
    case 'pendingInviteUserIds':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: _humanizeFieldName(fieldName),
        type: _AdminFieldType.multiReference,
        required: false,
        referenceCollection: 'Users',
        helperText: 'Select existing users from the list.',
      );
    case 'habitId':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: 'Habit',
        type: _AdminFieldType.reference,
        required: true,
        referenceCollection: 'Habits',
        helperText: switch (config.collection) {
          'HabitLogs' => 'Select one of the selected user\'s habits.',
          'ChallengeCompletions' => 'Select a habit from the selected challenge.',
          _ => 'Select an existing habit.',
        },
      );
    case 'habits':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: 'Challenge habits',
        type: _AdminFieldType.multiReference,
        required: true,
        helperText: 'Create new habits that belong only to this challenge.',
      );
    case 'challengeId':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: 'Challenge',
        type: _AdminFieldType.reference,
        required: true,
        referenceCollection: 'Challenges',
        helperText: 'Select an existing challenge.',
      );
    case 'authorName':
    case 'senderName':
    case 'challengeTitle':
      return _AdminFieldSpec(
        fieldName: fieldName,
        label: _humanizeFieldName(fieldName),
        type: _AdminFieldType.text,
        required: true,
        readOnly: true,
        helperText: 'Filled automatically based on the selected record.',
        maxLength: InputLimits.shortLabel,
      );
  }

  final lowerFieldName = fieldName.toLowerCase();
  if (lowerFieldName.contains('date') || fieldName == 'updatedAt') {
    return _AdminFieldSpec(
      fieldName: fieldName,
      label: _humanizeFieldName(fieldName),
      type: _AdminFieldType.date,
      required: true,
      helperText: 'Pick a date from the calendar.',
    );
  }
  if (rawValue is bool) {
    return _AdminFieldSpec(
      fieldName: fieldName,
      label: _humanizeFieldName(fieldName),
      type: _AdminFieldType.boolean,
      required: true,
    );
  }
  if (rawValue is num) {
    return _AdminFieldSpec(
      fieldName: fieldName,
      label: _humanizeFieldName(fieldName),
      type: _AdminFieldType.integer,
      required: true,
    );
  }
  return _AdminFieldSpec(
    fieldName: fieldName,
    label: _humanizeFieldName(fieldName),
    type: lowerFieldName.contains('description') || lowerFieldName.contains('body')
        ? _AdminFieldType.multiline
        : _AdminFieldType.text,
    required: !_isOptionalTextField(fieldName),
    maxLength: _maxLengthForField(fieldName),
  );
}

String _humanizeFieldName(String fieldName) {
  final withSpaces = fieldName.replaceAllMapped(
    RegExp(r'([a-z])([A-Z])'),
    (match) => '${match.group(1)} ${match.group(2)}',
  );
  return withSpaces[0].toUpperCase() + withSpaces.substring(1);
}

bool _isSystemManagedField(String fieldName) {
  final lowerFieldName = fieldName.toLowerCase();
  return lowerFieldName == 'createdat' ||
      lowerFieldName == 'updatedat' ||
      lowerFieldName == 'timestamp' ||
      lowerFieldName.endsWith('timestamp');
}

bool _isOptionalTextField(String fieldName) {
  return fieldName == 'description' ||
      fieldName == 'body' ||
      fieldName == 'emoji' ||
      fieldName == 'type';
}

int? _maxLengthForField(String fieldName) {
  switch (fieldName) {
    case 'name':
    case 'title':
    case 'authorName':
    case 'senderName':
    case 'challengeTitle':
      return 40;
    case 'email':
      return 254;
    case 'description':
    case 'body':
      return 240;
    case 'emoji':
      return 8;
    case 'type':
    case 'status':
      return 32;
  }
  return null;
}

String _helperTextForUserReference({
  required String collection,
  required String fieldName,
}) {
  if (collection == 'ChallengeCompletions' && fieldName == 'userId') {
    return 'Select one of the selected challenge participants.';
  }
  if (collection == 'ChallengeInvites' && fieldName == 'receiverId') {
    return 'Select a user who can still be invited to this challenge.';
  }
  if (collection == 'FriendRequests' && fieldName == 'receiverId') {
    return 'Select a receiver different from the sender.';
  }
  return 'Select an existing user.';
}

List<String> _statusOptionsForCollection(String collection) {
  switch (collection) {
    case 'Challenges':
      return const <String>['upcoming', 'active', 'completed'];
    case 'ChallengeInvites':
    case 'FriendRequests':
      return const <String>['pending', 'accepted', 'declined'];
  }
  return const <String>['pending', 'active', 'completed'];
}

String _referenceLabelForDocument({
  required String collection,
  required String documentId,
  required Map<String, dynamic> data,
}) {
  switch (collection) {
    case 'Users':
      final name = data['name']?.toString().trim() ?? '';
      final email = data['email']?.toString().trim() ?? '';
      if (name.isNotEmpty && email.isNotEmpty) {
        return '$name ($email)';
      }
      return name.isNotEmpty ? name : (email.isNotEmpty ? email : documentId);
    case 'Habits':
      return data['title']?.toString().trim().isNotEmpty == true
          ? data['title'].toString()
          : documentId;
    case 'Challenges':
      final title = data['title']?.toString().trim() ?? '';
      final authorName = data['authorName']?.toString().trim() ?? '';
      if (title.isNotEmpty && authorName.isNotEmpty) {
        return '$title ($authorName)';
      }
      return title.isNotEmpty ? title : documentId;
  }
  return documentId;
}
