import '../../../pos_billing/domain/entities/user_profile.dart';

class AppUser {
  final dynamic idUsuario;
  final String username;
  final String email;
  final String? passwordHash;
  final String nombreCompleto;
  final String rol;
  final String? telefono;
  final bool activo;
  final String? ultimoLogin;
  final String? createdAt;
  final String? updatedAt;

  AppUser({
    required this.idUsuario,
    required this.username,
    required this.email,
    this.passwordHash,
    required this.nombreCompleto,
    required this.rol,
    this.telefono,
    this.activo = true,
    this.ultimoLogin,
    this.createdAt,
    this.updatedAt,
  });

  bool get isAdmin =>
      rol.toLowerCase() == 'administrador' || rol.toLowerCase() == 'admin';

  bool get isCashier =>
      rol.toLowerCase() == 'cajero' ||
      rol.toLowerCase() == 'vendedor' ||
      rol.toLowerCase() == 'cajera';

  String get roleDisplay {
    if (isAdmin) return 'Administrador';
    if (rol.toLowerCase() == 'cajero' || rol.toLowerCase() == 'cajera') {
      return 'Cajero(a)';
    }
    if (rol.toLowerCase() == 'vendedor' || rol.toLowerCase() == 'vendedora') {
      return 'Vendedor(a)';
    }
    return rol;
  }

  UserProfile toUserProfile() {
    return UserProfile(
      id: idUsuario.toString(),
      name: nombreCompleto,
      email: email,
      role: isAdmin ? UserRole.administrador : UserRole.cajero,
    );
  }

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      idUsuario: json['id_usuario'] ?? json['id'] ?? '0',
      username: (json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      passwordHash: json['password_hash']?.toString(),
      nombreCompleto: (json['nombre_completo'] ?? json['name'] ?? '').toString(),
      rol: (json['rol'] ?? json['role'] ?? 'vendedor').toString(),
      telefono: json['telefono']?.toString(),
      activo: json['activo'] is bool ? json['activo'] as bool : true,
      ultimoLogin: json['ultimo_login']?.toString(),
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson({bool includePassword = false}) {
    final map = <String, dynamic>{
      'id_usuario': idUsuario,
      'username': username,
      'email': email,
      'nombre_completo': nombreCompleto,
      'rol': rol,
      'telefono': telefono,
      'activo': activo,
      'ultimo_login': ultimoLogin,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
    if (includePassword && passwordHash != null) {
      map['password_hash'] = passwordHash;
    }
    return map;
  }

  AppUser copyWith({
    dynamic idUsuario,
    String? username,
    String? email,
    String? passwordHash,
    String? nombreCompleto,
    String? rol,
    String? telefono,
    bool? activo,
    String? ultimoLogin,
    String? createdAt,
    String? updatedAt,
  }) {
    return AppUser(
      idUsuario: idUsuario ?? this.idUsuario,
      username: username ?? this.username,
      email: email ?? this.email,
      passwordHash: passwordHash ?? this.passwordHash,
      nombreCompleto: nombreCompleto ?? this.nombreCompleto,
      rol: rol ?? this.rol,
      telefono: telefono ?? this.telefono,
      activo: activo ?? this.activo,
      ultimoLogin: ultimoLogin ?? this.ultimoLogin,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
