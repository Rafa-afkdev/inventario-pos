class PurchaseItem {
  final String productId;
  final String productName;
  final int packageCount;
  final int unitsPerPackage;
  final int totalUnits;
  final double packageCostUSD;
  final double unitCostUSD;
  final double unitPriceUSD;
  final double subtotalUSD;

  PurchaseItem({
    required this.productId,
    required this.productName,
    required this.packageCount,
    required this.unitsPerPackage,
    required this.totalUnits,
    required this.packageCostUSD,
    required this.unitCostUSD,
    required this.unitPriceUSD,
    required this.subtotalUSD,
  });

  factory PurchaseItem.fromJson(Map<String, dynamic> json) {
    return PurchaseItem(
      productId: (json['productId'] ?? json['id_producto'] ?? '').toString(),
      productName: (json['productName'] ?? '').toString(),
      packageCount: (json['packageCount'] as num?)?.toInt() ?? 1,
      unitsPerPackage: (json['unitsPerPackage'] as num?)?.toInt() ?? 1,
      totalUnits: (json['totalUnits'] ?? json['cantidad'] as num?)?.toInt() ?? 1,
      packageCostUSD: (json['packageCostUSD'] as num?)?.toDouble() ?? 0.0,
      unitCostUSD: (json['unitCostUSD'] ?? json['precio_unitario_usd'] as num?)?.toDouble() ?? 0.0,
      unitPriceUSD: (json['unitPriceUSD'] as num?)?.toDouble() ?? 0.0,
      subtotalUSD: (json['subtotalUSD'] ?? json['subtotal_usd'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      'productName': productName,
      'packageCount': packageCount,
      'unitsPerPackage': unitsPerPackage,
      'totalUnits': totalUnits,
      'packageCostUSD': packageCostUSD,
      'unitCostUSD': unitCostUSD,
      'unitPriceUSD': unitPriceUSD,
      'subtotalUSD': subtotalUSD,
    };
  }
}

class PurchaseInvoice {
  final String id;
  final String invoiceNumber;
  final String? controlNumber;
  final String supplierId;
  final String supplierName;
  final String supplierRif;
  final List<PurchaseItem> items;
  final double subtotalUSD;
  final double totalUSD;
  final double totalVES;
  final double exchangeRate;
  final bool isCredit;
  final String? dueDate;
  final double paidAmountUSD;
  final double pendingAmountUSD;
  final String status; // 'recibida', 'pagada', 'pendiente_pago'
  final String? notes;
  final String registeredBy;
  final String createdAt;

  PurchaseInvoice({
    required this.id,
    required this.invoiceNumber,
    this.controlNumber,
    required this.supplierId,
    required this.supplierName,
    required this.supplierRif,
    required this.items,
    required this.subtotalUSD,
    required this.totalUSD,
    required this.totalVES,
    required this.exchangeRate,
    this.isCredit = false,
    this.dueDate,
    this.paidAmountUSD = 0.0,
    required this.pendingAmountUSD,
    this.status = 'recibida',
    this.notes,
    required this.registeredBy,
    required this.createdAt,
  });

  bool get isOverdue {
    if (!isCredit || pendingAmountUSD <= 0.01 || dueDate == null) return false;
    try {
      final due = DateTime.parse(dueDate!);
      return DateTime.now().isAfter(due);
    } catch (_) {
      return false;
    }
  }

  PurchaseInvoice copyWith({
    String? id,
    String? invoiceNumber,
    String? controlNumber,
    String? supplierId,
    String? supplierName,
    String? supplierRif,
    List<PurchaseItem>? items,
    double? subtotalUSD,
    double? totalUSD,
    double? totalVES,
    double? exchangeRate,
    bool? isCredit,
    String? dueDate,
    double? paidAmountUSD,
    double? pendingAmountUSD,
    String? status,
    String? notes,
    String? registeredBy,
    String? createdAt,
  }) {
    return PurchaseInvoice(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      controlNumber: controlNumber ?? this.controlNumber,
      supplierId: supplierId ?? this.supplierId,
      supplierName: supplierName ?? this.supplierName,
      supplierRif: supplierRif ?? this.supplierRif,
      items: items ?? this.items,
      subtotalUSD: subtotalUSD ?? this.subtotalUSD,
      totalUSD: totalUSD ?? this.totalUSD,
      totalVES: totalVES ?? this.totalVES,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      isCredit: isCredit ?? this.isCredit,
      dueDate: dueDate ?? this.dueDate,
      paidAmountUSD: paidAmountUSD ?? this.paidAmountUSD,
      pendingAmountUSD: pendingAmountUSD ?? this.pendingAmountUSD,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      registeredBy: registeredBy ?? this.registeredBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory PurchaseInvoice.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List? ?? [];
    return PurchaseInvoice(
      id: (json['id_compra'] ?? json['id'] ?? '').toString(),
      invoiceNumber: (json['numero_factura'] ?? json['invoiceNumber'] ?? '').toString(),
      controlNumber: json['numero_control'] ?? json['controlNumber'],
      supplierId: (json['id_proveedor'] ?? json['supplierId'] ?? '').toString(),
      supplierName: (json['supplierName'] ?? '').toString(),
      supplierRif: (json['supplierRif'] ?? '').toString(),
      items: rawItems.map((it) => PurchaseItem.fromJson(Map<String, dynamic>.from(it))).toList(),
      subtotalUSD: (json['subtotal_usd'] ?? json['subtotalUSD'] as num?)?.toDouble() ?? 0.0,
      totalUSD: (json['total_usd'] ?? json['totalUSD'] as num?)?.toDouble() ?? 0.0,
      totalVES: (json['total_bs'] ?? json['totalVES'] as num?)?.toDouble() ?? 0.0,
      exchangeRate: (json['tasa_cambio'] ?? json['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      isCredit: json['isCredit'] ?? (json['estado'] == 'pendiente_pago'),
      dueDate: json['dueDate'],
      paidAmountUSD: (json['paidAmountUSD'] as num?)?.toDouble() ?? 0.0,
      pendingAmountUSD: (json['pendingAmountUSD'] as num?)?.toDouble() ??
          ((json['total_usd'] ?? json['totalUSD'] as num?)?.toDouble() ?? 0.0),
      status: (json['estado'] ?? json['status'] ?? 'recibida').toString(),
      notes: json['notas'] ?? json['notes'],
      registeredBy: (json['registeredBy'] ?? '').toString(),
      createdAt: (json['created_at'] ?? json['createdAt'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'invoiceNumber': invoiceNumber,
      'controlNumber': controlNumber,
      'supplierId': supplierId,
      'supplierName': supplierName,
      'supplierRif': supplierRif,
      'items': items.map((i) => i.toJson()).toList(),
      'subtotalUSD': subtotalUSD,
      'totalUSD': totalUSD,
      'totalVES': totalVES,
      'exchangeRate': exchangeRate,
      'isCredit': isCredit,
      'dueDate': dueDate,
      'paidAmountUSD': paidAmountUSD,
      'pendingAmountUSD': pendingAmountUSD,
      'status': status,
      'notes': notes,
      'registeredBy': registeredBy,
      'createdAt': createdAt,
    };
  }

  Map<String, dynamic> toSupabaseJson() {
    return {
      'numero_factura': invoiceNumber,
      'numero_control': controlNumber,
      'id_proveedor': supplierId,
      'subtotal_usd': subtotalUSD,
      'subtotal_bs': totalVES,
      'total_usd': totalUSD,
      'total_bs': totalVES,
      'tasa_cambio': exchangeRate,
      'estado': isCredit && pendingAmountUSD > 0.01 ? 'pendiente_pago' : 'recibida',
      'notas': notes,
      'created_at': createdAt,
    };
  }
}
