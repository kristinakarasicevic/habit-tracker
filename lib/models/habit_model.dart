class HabitModel {
  final String habitId;
  final String title;
  final String description;
  final int goalDays;

  const HabitModel({
    required this.habitId,
    required this.title,
    required this.description,
    required this.goalDays,
  });

  factory HabitModel.fromMap(Map<String, dynamic> map) {
    return HabitModel(
      habitId: map['habitId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      goalDays: (map['goalDays'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'habitId': habitId,
      'title': title,
      'description': description,
      'goalDays': goalDays,
    };
  }
}
