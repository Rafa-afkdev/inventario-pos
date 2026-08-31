class CustomerPayment {
  final String id;
  final String customerId;
  final String customerName;
  final String? saleInvoiceNumber;
  final double amountUSD;
  final double amountVES;
  final double exchangeRate;
  final String paymentMethod;
  final String? referenceNumber;
  final String? notes;
  final String cashierName;
  final String createdAt;

  CustomerPayment({
    required this.id,
    required this.customerId,
    required this.customerName,
    this.saleInvoiceNumber,
    required this.amountUSD,
    required this.amountVES,
    required this.exchangeRate,
    required this.paymentMethod,
    this.referenceNumber,
    this.notes,
    required this.cashierName,
    required this.createdAt,
  });

  factory CustomerPayment.fromJson(Map<String, dynamic> json) {
    return CustomerPayment(
      id: (json['id'] ?? '').toString(),
      customerId: (json['customerId'] ?? json['id_cliente'] ?? '').toString(),
      customerName: (json['customerName'] ?? '').toString(),
      saleInvoiceNumber: json['saleInvoiceNumber'],
      amountUSD: (json['amountUSD'] as num?)?.toDouble() ?? 0.0,
      amountVES: (json['amountVES'] as num?)?.toDouble() ?? 0.0,
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      paymentMethod: (json['paymentMethod'] ?? 'Efectivo USD').toString(),
      referenceNumber: json['referenceNumber'],
      notes: json['notes'],
      cashierName: (json['cashierName'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }

  factory CustomerPayment.fromSupabaseJson(Map<String, dynamic> json, {String? customerName}) {
    return CustomerPayment(
      id: (json['id_pago'] ?? json['id'] ?? '').toString(),
      customerId: (json['id_cliente'] ?? json['customerId'] ?? '').toString(),
      customerName: customerName ?? (json['clientes']?['nombre'] ?? json['customerName'] ?? 'Cliente').toString(),
      saleInvoiceNumber: json['numero_factura'] ?? json['id_venta']?.toString() ?? json['saleInvoiceNumber'],
      amountUSD: (json['monto_usd'] as num?)?.toDouble() ?? (json['amountUSD'] as num?)?.toDouble() ?? 0.0,
      amountVES: (json['monto_bs'] as num?)?.toDouble() ?? (json['amountVES'] as num?)?.toDouble() ?? 0.0,
      exchangeRate: (json['tasa_cambio'] as num?)?.toDouble() ?? (json['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      paymentMethod: (json['metodo_pago'] ?? json['paymentMethod'] ?? 'Efectivo USD').toString(),
      referenceNumber: json['referencia'] ?? json['referenceNumber'],
      notes: json['notas'],
      cashierName: (json['cajero'] ?? json['cashierName'] ?? 'Cajero').toString(),
      createdAt: (json['created_at'] ?? json['createdAt'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customerId': customerId,
      'customerName': customerName,
      'saleInvoiceNumber': saleInvoiceNumber,
      'amountUSD': amountUSD,
      'amountVES': amountVES,
      'exchangeRate': exchangeRate,
      'paymentMethod': paymentMethod,
      'referenceNumber': referenceNumber,
      'notes': notes,
      'cashierName': cashierName,
      'createdAt': createdAt,
    };
  }

  Map<String, dynamic> toSupabaseJson() {
    final intCustId = int.tryParse(customerId);
    final intSaleId = int.tryParse(saleInvoiceNumber?.replaceAll(RegExp(r'[^0-9]'), '') ?? '');
    return {
      'id_cliente': intCustId ?? 1,
      if (intSaleId != null && intSaleId > 0) 'id_venta': intSaleId,
      if (saleInvoiceNumber != null && saleInvoiceNumber!.isNotEmpty) 'numero_factura': saleInvoiceNumber,
      'monto_usd': amountUSD,
      'monto_bs': amountVES,
      'tasa_cambio': exchangeRate,
      'metodo_pago': paymentMethod,
      if (referenceNumber != null && referenceNumber!.isNotEmpty) 'referencia': referenceNumber,
      if (notes != null && notes!.isNotEmpty) 'notas': notes,
      'cajero': cashierName,
      'created_at': createdAt,
    };
  }
}
