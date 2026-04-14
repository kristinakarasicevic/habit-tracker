//korisnik
class UserModel {
  final String uid;
  final String name;
  final String email;
  final String role; //gost, ulogovani korisnik, admin
  final List<String> friends;

  const UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    required this.friends,
  });

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] as String? ?? '',
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      role: map['role'] as String? ?? '',
      friends: (map['friends'] as List<dynamic>? ?? <dynamic>[])
          .map((friend) => friend.toString())
          .toList(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'role': role,
      'friends': friends,
    };
  }
}
