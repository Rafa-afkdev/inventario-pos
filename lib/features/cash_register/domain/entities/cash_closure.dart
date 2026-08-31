class CashClosure {
  final String id;
  final int shiftNumber;
  final String openedAt;
  final String closedAt;
  final String cashierId;
  final String cashierName;
  
  // Opening cash
  final double initialCashUSD;
  final double initialCashVES;

  // Sales totals
  final int salesCount;
  final double totalSalesUSD;
  final double totalSalesVES;

  // Breakdown by payment method
  final double salesEfectivoUSD;
  final double salesEfectivoVES;
  final double salesPagoMovilVES;
  final double salesPuntoVentaVES;
  final double salesBioPagoVES;
  final double salesCreditUSD;

  // Abonos & Supplier Payments in Cash
  final double customerAbonosCashUSD;
  final double customerAbonosCashVES;
  final double supplierPaymentsCashUSD;
  final double supplierPaymentsCashVES;

  // Expected in drawer
  final double expectedCashUSD;
  final double expectedCashVES;

  // Actual physical counted cash
  final double actualCashUSD;
  final double actualCashVES;

  // Differences (actual - expected)
  final double differenceUSD;
  final double differenceVES;

  final String? notes;
  final String status; // 'cerrada'

  CashClosure({
    required this.id,
    required this.shiftNumber,
    required this.openedAt,
    required this.closedAt,
    required this.cashierId,
    required this.cashierName,
    required this.initialCashUSD,
    required this.initialCashVES,
    required this.salesCount,
    required this.totalSalesUSD,
    required this.totalSalesVES,
    required this.salesEfectivoUSD,
    required this.salesEfectivoVES,
    required this.salesPagoMovilVES,
    required this.salesPuntoVentaVES,
    required this.salesBioPagoVES,
    required this.salesCreditUSD,
    this.customerAbonosCashUSD = 0.0,
    this.customerAbonosCashVES = 0.0,
    this.supplierPaymentsCashUSD = 0.0,
    this.supplierPaymentsCashVES = 0.0,
    required this.expectedCashUSD,
    required this.expectedCashVES,
    required this.actualCashUSD,
    required this.actualCashVES,
    required this.differenceUSD,
    required this.differenceVES,
    this.notes,
    this.status = 'cerrada',
  });

  bool get isBalanced => differenceUSD.abs() < 0.01 && differenceVES.abs() < 0.01;
  bool get hasSurplus => differenceUSD > 0.01 || differenceVES > 0.01;
  bool get hasShortage => differenceUSD < -0.01 || differenceVES < -0.01;

  factory CashClosure.fromJson(Map<String, dynamic> json) {
    return CashClosure(
      id: (json['id'] ?? '').toString(),
      shiftNumber: (json['shiftNumber'] as num?)?.toInt() ?? 1,
      openedAt: (json['openedAt'] ?? DateTime.now().toIso8601String()).toString(),
      closedAt: (json['closedAt'] ?? DateTime.now().toIso8601String()).toString(),
      cashierId: (json['cashierId'] ?? '').toString(),
      cashierName: (json['cashierName'] ?? '').toString(),
      initialCashUSD: (json['initialCashUSD'] as num?)?.toDouble() ?? 0.0,
      initialCashVES: (json['initialCashVES'] as num?)?.toDouble() ?? 0.0,
      salesCount: (json['salesCount'] as num?)?.toInt() ?? 0,
      totalSalesUSD: (json['totalSalesUSD'] as num?)?.toDouble() ?? 0.0,
      totalSalesVES: (json['totalSalesVES'] as num?)?.toDouble() ?? 0.0,
      salesEfectivoUSD: (json['salesEfectivoUSD'] as num?)?.toDouble() ?? 0.0,
      salesEfectivoVES: (json['salesEfectivoVES'] as num?)?.toDouble() ?? 0.0,
      salesPagoMovilVES: (json['salesPagoMovilVES'] as num?)?.toDouble() ?? 0.0,
      salesPuntoVentaVES: (json['salesPuntoVentaVES'] as num?)?.toDouble() ?? 0.0,
      salesBioPagoVES: (json['salesBioPagoVES'] as num?)?.toDouble() ?? 0.0,
      salesCreditUSD: (json['salesCreditUSD'] as num?)?.toDouble() ?? 0.0,
      customerAbonosCashUSD: (json['customerAbonosCashUSD'] as num?)?.toDouble() ?? 0.0,
      customerAbonosCashVES: (json['customerAbonosCashVES'] as num?)?.toDouble() ?? 0.0,
      supplierPaymentsCashUSD: (json['supplierPaymentsCashUSD'] as num?)?.toDouble() ?? 0.0,
      supplierPaymentsCashVES: (json['supplierPaymentsCashVES'] as num?)?.toDouble() ?? 0.0,
      expectedCashUSD: (json['expectedCashUSD'] as num?)?.toDouble() ?? 0.0,
      expectedCashVES: (json['expectedCashVES'] as num?)?.toDouble() ?? 0.0,
      actualCashUSD: (json['actualCashUSD'] as num?)?.toDouble() ?? 0.0,
      actualCashVES: (json['actualCashVES'] as num?)?.toDouble() ?? 0.0,
      differenceUSD: (json['differenceUSD'] as num?)?.toDouble() ?? 0.0,
      differenceVES: (json['differenceVES'] as num?)?.toDouble() ?? 0.0,
      notes: json['notes'],
      status: (json['status'] ?? 'cerrada').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'shiftNumber': shiftNumber,
      'openedAt': openedAt,
      'closedAt': closedAt,
      'cashierId': cashierId,
      'cashierName': cashierName,
      'initialCashUSD': initialCashUSD,
      'initialCashVES': initialCashVES,
      'salesCount': salesCount,
      'totalSalesUSD': totalSalesUSD,
      'totalSalesVES': totalSalesVES,
      'salesEfectivoUSD': salesEfectivoUSD,
      'salesEfectivoVES': salesEfectivoVES,
      'salesPagoMovilVES': salesPagoMovilVES,
      'salesPuntoVentaVES': salesPuntoVentaVES,
      'salesBioPagoVES': salesBioPagoVES,
      'salesCreditUSD': salesCreditUSD,
      'customerAbonosCashUSD': customerAbonosCashUSD,
      'customerAbonosCashVES': customerAbonosCashVES,
      'supplierPaymentsCashUSD': supplierPaymentsCashUSD,
      'supplierPaymentsCashVES': supplierPaymentsCashVES,
      'expectedCashUSD': expectedCashUSD,
      'expectedCashVES': expectedCashVES,
      'actualCashUSD': actualCashUSD,
      'actualCashVES': actualCashVES,
      'differenceUSD': differenceUSD,
      'differenceVES': differenceVES,
      'notes': notes,
      'status': status,
    };
  }
}
