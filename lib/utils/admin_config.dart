const String kAdminEmail = 'admin@gmail.com';
const String kAdminRole = 'admin';

bool isAdminEmail(String? email) {
  return (email ?? '').trim().toLowerCase() == kAdminEmail;
}

bool isAdminUserData(Map<String, dynamic>? data) {
  final normalizedData = data ?? const <String, dynamic>{};
  final role = (normalizedData['role'] as String? ?? '').trim().toLowerCase();
  final email = (normalizedData['email'] as String? ?? '').trim().toLowerCase();
  return role == kAdminRole || email == kAdminEmail;
}
