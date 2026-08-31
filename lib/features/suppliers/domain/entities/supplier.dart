class Supplier {
  final String id;
  final String rif;
  final String name;
  final String? contactPerson;
  final String? phone;
  final String? email;
  final String? address;
  final bool active;
  final String createdAt;

  Supplier({
    required this.id,
    required this.rif,
    required this.name,
    this.contactPerson,
    this.phone,
    this.email,
    this.address,
    this.active = true,
    required this.createdAt,
  });

  Supplier copyWith({
    String? id,
    String? rif,
    String? name,
    String? contactPerson,
    String? phone,
    String? email,
    String? address,
    bool? active,
    String? createdAt,
  }) {
    return Supplier(
      id: id ?? this.id,
      rif: rif ?? this.rif,
      name: name ?? this.name,
      contactPerson: contactPerson ?? this.contactPerson,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory Supplier.fromJson(Map<String, dynamic> json) {
    return Supplier(
      id: (json['id_proveedor'] ?? json['id'] ?? '').toString(),
      rif: (json['rif'] ?? '').toString(),
      name: (json['nombre'] ?? json['name'] ?? '').toString(),
      contactPerson: json['contacto_representante'] ?? json['contactPerson'],
      phone: json['telefono'] ?? json['phone'],
      email: json['correo'] ?? json['email'],
      address: json['direccion'] ?? json['address'],
      active: json['activo'] ?? json['active'] ?? true,
      createdAt: (json['created_at'] ?? json['createdAt'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'rif': rif,
      'name': name,
      'contactPerson': contactPerson,
      'phone': phone,
      'email': email,
      'address': address,
      'active': active,
      'createdAt': createdAt,
    };
  }

  Map<String, dynamic> toSupabaseJson() {
    return {
      'id_proveedor': id,
      'rif': rif,
      'nombre': name,
      'contacto_representante': contactPerson,
      'telefono': phone,
      'correo': email,
      'direccion': address,
      'activo': active,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }
}
