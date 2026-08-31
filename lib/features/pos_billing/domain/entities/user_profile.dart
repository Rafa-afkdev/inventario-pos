enum UserRole { administrador, cajero }

class UserProfile {
  final String id;
  final String name;
  final String email;
  final UserRole role;

  UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      role: json['role'] == 'administrador' ? UserRole.administrador : UserRole.cajero,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role == UserRole.administrador ? 'administrador' : 'cajero',
    };
  }
}
