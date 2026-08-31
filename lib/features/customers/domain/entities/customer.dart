class Customer {
  final String id;
  final String cedulaRif;
  final String name;
  final String? phone;
  final String? email;
  final String? address;
  final double creditLimitUSD;
  final double currentDebtUSD;
  final bool active;
  final String createdAt;

  Customer({
    required this.id,
    required this.cedulaRif,
    required this.name,
    this.phone,
    this.email,
    this.address,
    this.creditLimitUSD = 0.0,
    this.currentDebtUSD = 0.0,
    this.active = true,
    required this.createdAt,
  });

  double get availableCreditUSD => (creditLimitUSD - currentDebtUSD).clamp(0, double.infinity);

  bool get hasDebt => currentDebtUSD > 0.01;

  Customer copyWith({
    String? id,
    String? cedulaRif,
    String? name,
    String? phone,
    String? email,
    String? address,
    double? creditLimitUSD,
    double? currentDebtUSD,
    bool? active,
    String? createdAt,
  }) {
    return Customer(
      id: id ?? this.id,
      cedulaRif: cedulaRif ?? this.cedulaRif,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      creditLimitUSD: creditLimitUSD ?? this.creditLimitUSD,
      currentDebtUSD: currentDebtUSD ?? this.currentDebtUSD,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory Customer.fromJson(Map<String, dynamic> json) {
    final rawDebt = json['saldo_pendiente_usd'] ?? json['currentDebtUSD'];
    final parsedDebt = (rawDebt is num)
        ? rawDebt.toDouble()
        : (double.tryParse(rawDebt?.toString() ?? '') ?? 0.0);

    final rawLimit = json['limite_credito_usd'] ?? json['creditLimitUSD'];
    final parsedLimit = (rawLimit is num)
        ? rawLimit.toDouble()
        : (double.tryParse(rawLimit?.toString() ?? '') ?? 0.0);

    return Customer(
      id: (json['id_cliente'] ?? json['id'] ?? '').toString(),
      cedulaRif: (json['cedula_rif'] ?? json['cedulaRif'] ?? '').toString(),
      name: (json['nombre'] ?? json['name'] ?? '').toString(),
      phone: json['telefono'] ?? json['phone'],
      email: json['correo'] ?? json['email'],
      address: json['direccion'] ?? json['address'],
      creditLimitUSD: parsedLimit,
      currentDebtUSD: parsedDebt,
      active: json['activo'] ?? json['active'] ?? true,
      createdAt: (json['created_at'] ?? json['createdAt'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'cedulaRif': cedulaRif,
      'name': name,
      'phone': phone,
      'email': email,
      'address': address,
      'creditLimitUSD': creditLimitUSD,
      'currentDebtUSD': currentDebtUSD,
      'active': active,
      'createdAt': createdAt,
    };
  }

  Map<String, dynamic> toSupabaseJson() {
    final intId = int.tryParse(id);
    final map = <String, dynamic>{
      'cedula_rif': cedulaRif,
      'nombre': name,
      'telefono': phone,
      'correo': email,
      'direccion': address,
      'limite_credito_usd': creditLimitUSD,
      'saldo_pendiente_usd': currentDebtUSD,
      'activo': active,
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (intId != null && intId > 0) {
      map['id_cliente'] = intId;
    }
    return map;
  }
}
