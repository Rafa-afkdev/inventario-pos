class SupplierPayment {
  final String id;
  final String purchaseId;
  final String supplierId;
  final String supplierName;
  final String invoiceNumber;
  final double amountUSD;
  final double amountVES;
  final double exchangeRate;
  final String paymentMethod;
  final String? referenceNumber;
  final String? notes;
  final String registeredBy;
  final String createdAt;

  SupplierPayment({
    required this.id,
    required this.purchaseId,
    required this.supplierId,
    required this.supplierName,
    required this.invoiceNumber,
    required this.amountUSD,
    required this.amountVES,
    required this.exchangeRate,
    required this.paymentMethod,
    this.referenceNumber,
    this.notes,
    required this.registeredBy,
    required this.createdAt,
  });

  factory SupplierPayment.fromJson(Map<String, dynamic> json) {
    return SupplierPayment(
      id: (json['id'] ?? '').toString(),
      purchaseId: (json['purchaseId'] ?? '').toString(),
      supplierId: (json['supplierId'] ?? '').toString(),
      supplierName: (json['supplierName'] ?? '').toString(),
      invoiceNumber: (json['invoiceNumber'] ?? '').toString(),
      amountUSD: (json['amountUSD'] as num?)?.toDouble() ?? 0.0,
      amountVES: (json['amountVES'] as num?)?.toDouble() ?? 0.0,
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      paymentMethod: (json['paymentMethod'] ?? 'Efectivo USD').toString(),
      referenceNumber: json['referenceNumber'],
      notes: json['notes'],
      registeredBy: (json['registeredBy'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'purchaseId': purchaseId,
      'supplierId': supplierId,
      'supplierName': supplierName,
      'invoiceNumber': invoiceNumber,
      'amountUSD': amountUSD,
      'amountVES': amountVES,
      'exchangeRate': exchangeRate,
      'paymentMethod': paymentMethod,
      'referenceNumber': referenceNumber,
      'notes': notes,
      'registeredBy': registeredBy,
      'createdAt': createdAt,
    };
  }
}
