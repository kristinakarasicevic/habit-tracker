class HabitModel {
  static const int defaultColorValue = 0xFFFFD9E8;

  final String habitId;
  final String title;
  final String description;
  final int colorValue;
  final String emoji;

  const HabitModel({
    required this.habitId,
    required this.title,
    required this.description,
    required this.colorValue,
    required this.emoji,
  });

  static String normalizeEmoji(String? value) {
    return value?.trim() ?? '';
  }

  factory HabitModel.fromMap(Map<String, dynamic> map) {
    final rawColorValue = map['colorValue'];

    return HabitModel(
      habitId: map['habitId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      colorValue: switch (rawColorValue) {
        int value => value,
        num value => value.toInt(),
        String value => int.tryParse(value) ?? defaultColorValue,
        _ => defaultColorValue,
      },
      emoji: normalizeEmoji(map['emoji'] as String?),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'habitId': habitId,
      'title': title,
      'description': description,
      'colorValue': colorValue,
      'emoji': normalizeEmoji(emoji),
    };
  }
}
