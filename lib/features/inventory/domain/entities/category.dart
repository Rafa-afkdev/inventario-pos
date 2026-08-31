class Category {
  final String id;
  final String name;
  final String? description;
  final bool active;
  final String? createdAt;

  Category({
    required this.id,
    required this.name,
    this.description,
    this.active = true,
    this.createdAt,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: (json['id_categoria'] ?? json['id'] ?? '').toString(),
      name: (json['nombre'] ?? json['name'] ?? '').toString(),
      description: json['descripcion']?.toString() ?? json['description']?.toString(),
      active: json['activo'] is bool ? json['activo'] as bool : true,
      createdAt: json['created_at']?.toString() ?? json['createdAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'active': active,
      'createdAt': createdAt,
    };
  }

  Map<String, dynamic> toSupabaseJson() {
    final map = <String, dynamic>{
      'nombre': name,
      'descripcion': description,
      'activo': active,
    };
    final intId = int.tryParse(id);
    if (intId != null && intId > 0) {
      map['id_categoria'] = intId;
    }
    return map;
  }

  Category copyWith({
    String? id,
    String? name,
    String? description,
    bool? active,
    String? createdAt,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
