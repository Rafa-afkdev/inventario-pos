import 'payment_line.dart';

class SaleItem {
  final String productId;
  final String productName;
  final int quantity;
  final double unitPriceUSD;
  final double vatPercentage;
  final double subtotalUSD;

  SaleItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPriceUSD,
    required this.vatPercentage,
    required this.subtotalUSD,
  });

  factory SaleItem.fromJson(Map<String, dynamic> json) {
    return SaleItem(
      productId: json['productId'] as String,
      productName: json['productName'] as String,
      quantity: (json['quantity'] as num).toInt(),
      unitPriceUSD: (json['unitPriceUSD'] as num).toDouble(),
      vatPercentage: (json['vatPercentage'] as num).toDouble(),
      subtotalUSD: (json['subtotalUSD'] as num).toDouble(),
    );
  }

  factory SaleItem.fromSupabaseJson(Map<String, dynamic> json, {double exchangeRate = 1.0}) {
    final prodMap = json['productos'] != null ? Map<String, dynamic>.from(json['productos']) : null;
    final prodName = (prodMap?['nombre'] ?? json['productName'] ?? 'Producto').toString();
    final unitUSD = (json['precio_unitario_usd'] as num?)?.toDouble() ?? 
                    ((json['precio_unitario_bs'] as num?)?.toDouble() ?? 0.0) / (exchangeRate > 0 ? exchangeRate : 1.0);
    final subUSD = (json['subtotal_usd'] as num?)?.toDouble() ?? 
                   ((json['total_usd'] as num?)?.toDouble() ?? (unitUSD * ((json['cantidad'] as num?)?.toInt() ?? 1)));

    return SaleItem(
      productId: (json['id_producto'] ?? json['productId'] ?? '').toString(),
      productName: prodName,
      quantity: (json['cantidad'] ?? json['quantity'] as num?)?.toInt() ?? 1,
      unitPriceUSD: unitUSD,
      vatPercentage: 16.0,
      subtotalUSD: subUSD,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      'productName': productName,
      'quantity': quantity,
      'unitPriceUSD': unitPriceUSD,
      'vatPercentage': vatPercentage,
      'subtotalUSD': subtotalUSD,
    };
  }

  Map<String, dynamic> toSupabaseJson({required dynamic idVenta, required double exchangeRate}) {
    final intProdId = int.tryParse(productId);
    final unitBS = unitPriceUSD * exchangeRate;
    final subBS = subtotalUSD * exchangeRate;

    return {
      'id_venta': idVenta,
      'id_producto': intProdId ?? 1,
      'cantidad': quantity,
      'precio_unitario_usd': unitPriceUSD,
      'precio_unitario_bs': unitBS,
      'subtotal_usd': subtotalUSD,
      'subtotal_bs': subBS,
      'descuento_usd': 0.0,
      'descuento_bs': 0.0,
      'total_usd': subtotalUSD,
      'total_bs': subBS,
      'porcentaje_descuento': 0.0,
    };
  }
}

class Sale {
  final String id;
  final String invoiceNumber;
  final List<SaleItem> items;
  final double totalUSD;
  final double totalVES;
  final double exchangeRate;
  final List<PaymentLine> payments;
  final double changeUSD;
  final double changeVES;
  final String cashierId;
  final String cashierName;
  final String createdAt;
  final bool isVoided;
  final String? voidedAt;
  final String? voidedBy;
  final String? voidReason;

  // Customer & Credit fields
  final String? customerId;
  final String? customerName;
  final String? customerRif;
  final bool isCredit;
  final String? creditDueDate;
  final double pendingCreditUSD;

  Sale({
    required this.id,
    required this.invoiceNumber,
    required this.items,
    required this.totalUSD,
    required this.totalVES,
    required this.exchangeRate,
    required this.payments,
    required this.changeUSD,
    required this.changeVES,
    required this.cashierId,
    required this.cashierName,
    required this.createdAt,
    required this.isVoided,
    this.voidedAt,
    this.voidedBy,
    this.voidReason,
    this.customerId,
    this.customerName,
    this.customerRif,
    this.isCredit = false,
    this.creditDueDate,
    this.pendingCreditUSD = 0.0,
  });

  factory Sale.fromJson(Map<String, dynamic> json) {
    final itemsList = (json['items'] as List)
        .map((item) => SaleItem.fromJson(item as Map<String, dynamic>))
        .toList();
    final paymentsList = (json['payments'] as List)
        .map((item) => PaymentLine.fromJson(item as Map<String, dynamic>))
        .toList();

    return Sale(
      id: json['id'] as String,
      invoiceNumber: json['invoiceNumber'] as String,
      items: itemsList,
      totalUSD: (json['totalUSD'] as num).toDouble(),
      totalVES: (json['totalVES'] as num).toDouble(),
      exchangeRate: (json['exchangeRate'] as num).toDouble(),
      payments: paymentsList,
      changeUSD: (json['changeUSD'] as num).toDouble(),
      changeVES: (json['changeVES'] as num).toDouble(),
      cashierId: json['cashierId'] as String,
      cashierName: json['cashierName'] as String,
      createdAt: json['createdAt'] as String,
      isVoided: json['isVoided'] as bool? ?? false,
      voidedAt: json['voidedAt'] as String?,
      voidedBy: json['voidedBy'] as String?,
      voidReason: json['voidReason'] as String?,
      customerId: json['customerId'] as String?,
      customerName: json['customerName'] as String?,
      customerRif: json['customerRif'] as String?,
      isCredit: json['isCredit'] as bool? ?? false,
      creditDueDate: json['creditDueDate'] as String?,
      pendingCreditUSD: (json['pendingCreditUSD'] as num?)?.toDouble() ?? 0.0,
    );
  }

  factory Sale.fromSupabaseJson(Map<String, dynamic> json) {
    final clientMap = json['clientes'] != null ? Map<String, dynamic>.from(json['clientes']) : null;
    final rawDetails = json['detalle_ventas'] as List? ?? [];
    final rawPayments = json['pagos_ventas'] as List? ?? [];
    final rate = (json['tasa_cambio'] as num?)?.toDouble() ?? 1.0;

    final itemsList = rawDetails
        .map((item) => SaleItem.fromSupabaseJson(Map<String, dynamic>.from(item), exchangeRate: rate))
        .toList();
    final paymentsList = rawPayments
        .map((payment) => PaymentLine.fromSupabaseJson(Map<String, dynamic>.from(payment), defaultRate: rate))
        .toList();

    final isVoid = json['estado'] == 'anulada';

    return Sale(
      id: (json['id_venta'] ?? '').toString(),
      invoiceNumber: (json['numero_factura'] ?? 'FACT-${json['id_venta']}').toString(),
      items: itemsList,
      totalUSD: (json['total_usd'] as num?)?.toDouble() ?? 0.0,
      totalVES: (json['total_bs'] as num?)?.toDouble() ?? 0.0,
      exchangeRate: rate,
      payments: paymentsList,
      changeUSD: 0.0,
      changeVES: 0.0,
      cashierId: json['id_vendedor']?.toString() ?? '1',
      cashierName: 'Cajero',
      createdAt: json['fecha_venta']?.toString() ?? DateTime.now().toIso8601String(),
      isVoided: isVoid,
      voidReason: isVoid ? json['notas']?.toString() : null,
      customerId: (json['id_cliente'] != null && json['id_cliente'].toString().isNotEmpty)
          ? json['id_cliente'].toString()
          : null,
      customerName: clientMap?['nombre']?.toString(),
      customerRif: clientMap?['cedula_rif']?.toString(),
      isCredit: json['es_credito'] as bool? ?? false,
      creditDueDate: json['fecha_limite_credito']?.toString(),
      pendingCreditUSD: (json['es_credito'] == true) ? ((json['total_usd'] as num?)?.toDouble() ?? 0.0) : 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'invoiceNumber': invoiceNumber,
      'items': items.map((item) => item.toJson()).toList(),
      'totalUSD': totalUSD,
      'totalVES': totalVES,
      'exchangeRate': exchangeRate,
      'payments': payments.map((item) => item.toJson()).toList(),
      'changeUSD': changeUSD,
      'changeVES': changeVES,
      'cashierId': cashierId,
      'cashierName': cashierName,
      'createdAt': createdAt,
      'isVoided': isVoided,
      'voidedAt': voidedAt,
      'voidedBy': voidedBy,
      'voidReason': voidReason,
      if (customerId != null) 'customerId': customerId,
      if (customerName != null) 'customerName': customerName,
      if (customerRif != null) 'customerRif': customerRif,
      'isCredit': isCredit,
      if (creditDueDate != null) 'creditDueDate': creditDueDate,
      'pendingCreditUSD': pendingCreditUSD,
    };
  }

  Map<String, dynamic> toSupabaseJson({int? idCaja}) {
    final intId = int.tryParse(id);
    final intClientId = customerId != null ? int.tryParse(customerId!) : null;

    final map = <String, dynamic>{
      'numero_factura': invoiceNumber,
      if (idCaja != null && idCaja > 0) 'id_caja': idCaja,
      if (intClientId != null && intClientId > 0) 'id_cliente': intClientId,
      'subtotal_usd': totalUSD,
      'subtotal_bs': totalVES,
      'descuento_usd': 0.0,
      'descuento_bs': 0.0,
      'total_usd': totalUSD,
      'total_bs': totalVES,
      'total_usdt': payments.any((p) => p.amountUSDT != null)
          ? payments.fold<double>(0.0, (acc, p) => acc + (p.amountUSDT ?? 0.0))
          : null,
      'tasa_cambio': exchangeRate,
      'tasa_usdt': exchangeRate * 1.18,
      'estado': isVoided ? 'anulada' : 'completada',
      'es_credito': isCredit,
      if (creditDueDate != null) 'fecha_limite_credito': creditDueDate,
      'fecha_venta': createdAt,
      if (voidReason != null) 'notas': voidReason,
    };

    if (intId != null && intId > 0) {
      map['id_venta'] = intId;
    }

    return map;
  }

  Sale copyWith({
    String? id,
    String? invoiceNumber,
    List<SaleItem>? items,
    double? totalUSD,
    double? totalVES,
    double? exchangeRate,
    List<PaymentLine>? payments,
    double? changeUSD,
    double? changeVES,
    String? cashierId,
    String? cashierName,
    String? createdAt,
    bool? isVoided,
    String? voidedAt,
    String? voidedBy,
    String? voidReason,
    String? customerId,
    String? customerName,
    String? customerRif,
    bool? isCredit,
    String? creditDueDate,
    double? pendingCreditUSD,
  }) {
    return Sale(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      items: items ?? this.items,
      totalUSD: totalUSD ?? this.totalUSD,
      totalVES: totalVES ?? this.totalVES,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      payments: payments ?? this.payments,
      changeUSD: changeUSD ?? this.changeUSD,
      changeVES: changeVES ?? this.changeVES,
      cashierId: cashierId ?? this.cashierId,
      cashierName: cashierName ?? this.cashierName,
      createdAt: createdAt ?? this.createdAt,
      isVoided: isVoided ?? this.isVoided,
      voidedAt: voidedAt ?? this.voidedAt,
      voidedBy: voidedBy ?? this.voidedBy,
      voidReason: voidReason ?? this.voidReason,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerRif: customerRif ?? this.customerRif,
      isCredit: isCredit ?? this.isCredit,
      creditDueDate: creditDueDate ?? this.creditDueDate,
      pendingCreditUSD: pendingCreditUSD ?? this.pendingCreditUSD,
    );
  }
}
