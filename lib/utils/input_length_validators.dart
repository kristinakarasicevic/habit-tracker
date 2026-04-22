class InputLimits {
  static const int shortLabel = 40;
  static const int description = 240;
  static const int personName = 40;
  static const int email = 254;
  static const int password = 64;
}

String? validateRequiredMaxLength(
  String? value, {
  required String fieldName,
  required int maxLength,
  bool trim = true,
}) {
  final text = trim ? (value ?? '').trim() : (value ?? '');
  if (text.isEmpty) {
    return '$fieldName is required';
  }
  if (text.length > maxLength) {
    return '$fieldName must be $maxLength characters or fewer';
  }
  return null;
}

String? validateOptionalMaxLength(
  String? value, {
  required String fieldName,
  required int maxLength,
  bool trim = true,
}) {
  final text = trim ? (value ?? '').trim() : (value ?? '');
  if (text.isEmpty) {
    return null;
  }
  if (text.length > maxLength) {
    return '$fieldName must be $maxLength characters or fewer';
  }
  return null;
}
