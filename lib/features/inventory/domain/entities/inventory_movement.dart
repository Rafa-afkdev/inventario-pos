enum MovementType {
  entradaEmpaque,
  retiroMerma,
  retiroVencimiento,
  retiroUsoInterno,
  retiroPerdida,
  venta,
  creditoCliente,
  abonoCliente,
  pagoProveedor,
  anulacionVenta
}

extension MovementTypeHelper on MovementType {
  String get nameString {
    switch (this) {
      case MovementType.entradaEmpaque:
        return 'ENTRADA_EMPAQUE';
      case MovementType.retiroMerma:
        return 'RETIRO_MERMA';
      case MovementType.retiroVencimiento:
        return 'RETIRO_VENCIMIENTO';
      case MovementType.retiroUsoInterno:
        return 'RETIRO_USO_INTERNO';
      case MovementType.retiroPerdida:
        return 'RETIRO_PERDIDA';
      case MovementType.venta:
        return 'VENTA';
      case MovementType.creditoCliente:
        return 'CREDITO_CLIENTE';
      case MovementType.abonoCliente:
        return 'ABONO_CLIENTE';
      case MovementType.pagoProveedor:
        return 'PAGO_PROVEEDOR';
      case MovementType.anulacionVenta:
        return 'ANULACION_VENTA';
    }
  }

  String get displayName {
    switch (this) {
      case MovementType.entradaEmpaque:
        return 'Entrada por Empaque';
      case MovementType.retiroMerma:
        return 'Retiro por Merma';
      case MovementType.retiroVencimiento:
        return 'Retiro por Vencimiento';
      case MovementType.retiroUsoInterno:
        return 'Retiro por Uso Interno';
      case MovementType.retiroPerdida:
        return 'Retiro por Pérdida';
      case MovementType.venta:
        return 'Venta';
      case MovementType.creditoCliente:
        return 'Venta a Crédito (CxC)';
      case MovementType.abonoCliente:
        return 'Abono de Cliente (CxC)';
      case MovementType.pagoProveedor:
        return 'Pago a Proveedor (CxP)';
      case MovementType.anulacionVenta:
        return 'Anulación de Venta';
    }
  }
}

class InventoryMovement {
  final String id;
  final String productId;
  final String productName;
  final MovementType type;
  final int quantityUnits;
  final String reason;
  final String userId;
  final String userName;
  final String timestamp;

  // Detailed audit metrics
  final int? packageCount;
  final int? unitsPerPackage;
  final double? packageCostUSD;
  final double? unitCostUSD;
  final double? unitPriceUSD;
  final double? totalCostUSD;
  final int? previousStock;
  final int? newStock;

  InventoryMovement({
    required this.id,
    required this.productId,
    required this.productName,
    required this.type,
    required this.quantityUnits,
    required this.reason,
    required this.userId,
    required this.userName,
    required this.timestamp,
    this.packageCount,
    this.unitsPerPackage,
    this.packageCostUSD,
    this.unitCostUSD,
    this.unitPriceUSD,
    this.totalCostUSD,
    this.previousStock,
    this.newStock,
  });

  factory InventoryMovement.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String;
    MovementType movType;
    switch (typeStr) {
      case 'ENTRADA_EMPAQUE':
        movType = MovementType.entradaEmpaque;
        break;
      case 'RETIRO_MERMA':
        movType = MovementType.retiroMerma;
        break;
      case 'RETIRO_VENCIMIENTO':
        movType = MovementType.retiroVencimiento;
        break;
      case 'RETIRO_USO_INTERNO':
        movType = MovementType.retiroUsoInterno;
        break;
      case 'RETIRO_PERDIDA':
        movType = MovementType.retiroPerdida;
        break;
      case 'VENTA':
        movType = MovementType.venta;
        break;
      case 'CREDITO_CLIENTE':
        movType = MovementType.creditoCliente;
        break;
      case 'ABONO_CLIENTE':
        movType = MovementType.abonoCliente;
        break;
      case 'PAGO_PROVEEDOR':
        movType = MovementType.pagoProveedor;
        break;
      case 'ANULACION_VENTA':
        movType = MovementType.anulacionVenta;
        break;
      default:
        movType = MovementType.retiroMerma;
    }

    return InventoryMovement(
      id: json['id'] as String,
      productId: json['productId'] as String,
      productName: json['productName'] as String,
      type: movType,
      quantityUnits: (json['quantityUnits'] as num).toInt(),
      reason: json['reason'] as String,
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      timestamp: json['timestamp'] as String,
      packageCount: json['packageCount'] != null ? (json['packageCount'] as num).toInt() : null,
      unitsPerPackage: json['unitsPerPackage'] != null ? (json['unitsPerPackage'] as num).toInt() : null,
      packageCostUSD: json['packageCostUSD'] != null ? (json['packageCostUSD'] as num).toDouble() : null,
      unitCostUSD: json['unitCostUSD'] != null ? (json['unitCostUSD'] as num).toDouble() : null,
      unitPriceUSD: json['unitPriceUSD'] != null ? (json['unitPriceUSD'] as num).toDouble() : null,
      totalCostUSD: json['totalCostUSD'] != null ? (json['totalCostUSD'] as num).toDouble() : null,
      previousStock: json['previousStock'] != null ? (json['previousStock'] as num).toInt() : null,
      newStock: json['newStock'] != null ? (json['newStock'] as num).toInt() : null,
    );
  }

  factory InventoryMovement.fromSupabaseJson(Map<String, dynamic> json, {String prodName = 'Producto'}) {
    final typeStr = (json['tipo_movimiento'] ?? '').toString().toUpperCase().replaceAll(' ', '_');
    MovementType movType;
    if (typeStr.contains('ANULACION') || typeStr.contains('DEVOLUCION')) {
      movType = MovementType.anulacionVenta;
    } else if (typeStr.contains('VENTA') || typeStr.contains('SALIDA')) {
      movType = MovementType.venta;
    } else if (typeStr.contains('ENTRADA') || typeStr.contains('COMPRA') || typeStr.contains('EMPAQUE')) {
      movType = MovementType.entradaEmpaque;
    } else if (typeStr.contains('VENCIMIENTO')) {
      movType = MovementType.retiroVencimiento;
    } else if (typeStr.contains('USO_INTERNO')) {
      movType = MovementType.retiroUsoInterno;
    } else if (typeStr.contains('PERDIDA')) {
      movType = MovementType.retiroPerdida;
    } else {
      movType = MovementType.retiroMerma;
    }

    return InventoryMovement(
      id: (json['id_movimiento'] ?? 'mov-${DateTime.now().millisecondsSinceEpoch}').toString(),
      productId: (json['id_producto'] ?? '').toString(),
      productName: prodName,
      type: movType,
      quantityUnits: (json['cantidad'] as num?)?.toInt() ?? 1,
      reason: (json['motivo'] ?? 'Movimiento de Inventario').toString(),
      userId: json['id_usuario']?.toString() ?? '1',
      userName: 'Sistema',
      timestamp: json['created_at']?.toString() ?? DateTime.now().toIso8601String(),
      previousStock: (json['stock_anterior'] as num?)?.toInt(),
      newStock: (json['stock_nuevo'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'productId': productId,
      'productName': productName,
      'type': type.nameString,
      'quantityUnits': quantityUnits,
      'reason': reason,
      'userId': userId,
      'userName': userName,
      'timestamp': timestamp,
      if (packageCount != null) 'packageCount': packageCount,
      if (unitsPerPackage != null) 'unitsPerPackage': unitsPerPackage,
      if (packageCostUSD != null) 'packageCostUSD': packageCostUSD,
      if (unitCostUSD != null) 'unitCostUSD': unitCostUSD,
      if (unitPriceUSD != null) 'unitPriceUSD': unitPriceUSD,
      if (totalCostUSD != null) 'totalCostUSD': totalCostUSD,
      if (previousStock != null) 'previousStock': previousStock,
      if (newStock != null) 'newStock': newStock,
    };
  }
}
