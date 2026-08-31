enum PaymentMethodType {
  efectivoUSD,
  usdt,
  efectivoVES,
  pagoMovil,
  puntoVenta,
  biopago,
  credito
}

extension PaymentMethodTypeHelper on PaymentMethodType {
  String get nameString {
    switch (this) {
      case PaymentMethodType.efectivoUSD:
        return 'EFECTIVO_USD';
      case PaymentMethodType.usdt:
        return 'USDT';
      case PaymentMethodType.efectivoVES:
        return 'EFECTIVO_VES';
      case PaymentMethodType.pagoMovil:
        return 'PAGO_MOVIL';
      case PaymentMethodType.puntoVenta:
        return 'PUNTO_VENTA';
      case PaymentMethodType.biopago:
        return 'BIOPAGO';
      case PaymentMethodType.credito:
        return 'CREDITO';
    }
  }

  String get displayName {
    switch (this) {
      case PaymentMethodType.efectivoUSD:
        return 'Efectivo USD (\$)';
      case PaymentMethodType.usdt:
        return 'USDT / Crypto (Binance P2P)';
      case PaymentMethodType.efectivoVES:
        return 'Efectivo VES (Bs)';
      case PaymentMethodType.pagoMovil:
        return 'Pago Móvil (Bs)';
      case PaymentMethodType.puntoVenta:
        return 'Punto de Venta (Bs)';
      case PaymentMethodType.biopago:
        return 'BioPago (Bs)';
      case PaymentMethodType.credito:
        return 'Crédito / Por Cobrar (CxC)';
    }
  }

  bool get isUSD => this == PaymentMethodType.efectivoUSD || this == PaymentMethodType.credito;
  bool get isUSDT => this == PaymentMethodType.usdt;
  bool get isVES => !isUSD && !isUSDT;

  bool get isInUSD => isUSD;
}

class PaymentLine {
  final String id;
  final PaymentMethodType method;
  final double amountUSD;
  final double amountVES;
  final double? amountUSDT;
  final String? bankName;
  final String? referenceNumber;

  PaymentLine({
    required this.id,
    required this.method,
    required this.amountUSD,
    required this.amountVES,
    this.amountUSDT,
    this.bankName,
    this.referenceNumber,
  });

  factory PaymentLine.fromJson(Map<String, dynamic> json) {
    final methodStr = json['method'] as String;
    PaymentMethodType payMethod;
    switch (methodStr) {
      case 'EFECTIVO_USD':
        payMethod = PaymentMethodType.efectivoUSD;
        break;
      case 'USDT':
        payMethod = PaymentMethodType.usdt;
        break;
      case 'EFECTIVO_VES':
        payMethod = PaymentMethodType.efectivoVES;
        break;
      case 'PAGO_MOVIL':
        payMethod = PaymentMethodType.pagoMovil;
        break;
      case 'PUNTO_VENTA':
        payMethod = PaymentMethodType.puntoVenta;
        break;
      case 'BIOPAGO':
        payMethod = PaymentMethodType.biopago;
        break;
      case 'CREDITO':
        payMethod = PaymentMethodType.credito;
        break;
      default:
        payMethod = PaymentMethodType.efectivoUSD;
    }

    return PaymentLine(
      id: json['id'] as String,
      method: payMethod,
      amountUSD: (json['amountUSD'] as num).toDouble(),
      amountVES: (json['amountVES'] as num).toDouble(),
      amountUSDT: json['amountUSDT'] != null ? (json['amountUSDT'] as num).toDouble() : null,
      bankName: json['bankName'] as String?,
      referenceNumber: json['referenceNumber'] as String?,
    );
  }

  factory PaymentLine.fromSupabaseJson(Map<String, dynamic> json, {double defaultRate = 1.0}) {
    final methodStr = (json['metodo_pago'] ?? '').toString().toUpperCase().replaceAll(' ', '_');
    PaymentMethodType payMethod;
    if (methodStr.contains('USDT') || methodStr.contains('CRYPTO')) {
      payMethod = PaymentMethodType.usdt;
    } else if (methodStr.contains('PAGO_MOVIL') || methodStr.contains('PAGOMOVIL')) {
      payMethod = PaymentMethodType.pagoMovil;
    } else if (methodStr.contains('PUNTO') || methodStr.contains('TARJETA') || methodStr.contains('DEBITO')) {
      payMethod = PaymentMethodType.puntoVenta;
    } else if (methodStr.contains('BIOPAGO')) {
      payMethod = PaymentMethodType.biopago;
    } else if (methodStr.contains('VES') || methodStr.contains('BOLIVAR')) {
      payMethod = PaymentMethodType.efectivoVES;
    } else if (methodStr.contains('CREDITO')) {
      payMethod = PaymentMethodType.credito;
    } else {
      payMethod = PaymentMethodType.efectivoUSD;
    }

    final amountUSD = (json['monto_equivalente_usd'] as num?)?.toDouble() ?? 0.0;
    final originalAmount = (json['monto_moneda_original'] as num?)?.toDouble() ?? amountUSD;
    final rate = (json['tasa_aplicada'] as num?)?.toDouble() ?? defaultRate;

    double amountVES;
    double? amountUSDT;

    if (payMethod.isUSDT) {
      amountUSDT = originalAmount;
      amountVES = amountUSDT * rate;
    } else if (payMethod.isUSD) {
      amountVES = amountUSD * rate;
    } else {
      amountVES = originalAmount;
    }

    return PaymentLine(
      id: (json['id_pago'] ?? 'pay-${DateTime.now().millisecondsSinceEpoch}').toString(),
      method: payMethod,
      amountUSD: amountUSD,
      amountVES: amountVES,
      amountUSDT: amountUSDT,
      referenceNumber: json['referencia']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'method': method.nameString,
      'amountUSD': amountUSD,
      'amountVES': amountVES,
      if (amountUSDT != null) 'amountUSDT': amountUSDT,
      'bankName': bankName,
      'referenceNumber': referenceNumber,
    };
  }

  Map<String, dynamic> toSupabaseJson({
    required dynamic idVenta,
    required double exchangeRate,
    double? usdtRate,
  }) {
    final activeUsdtRate = (usdtRate != null && usdtRate > 0) ? usdtRate : (exchangeRate * 1.18);
    double originalAmount;
    double appliedRate;

    if (method.isUSDT) {
      originalAmount = amountUSDT ?? (activeUsdtRate > 0 ? amountVES / activeUsdtRate : amountUSD);
      appliedRate = activeUsdtRate;
    } else if (method.isUSD) {
      originalAmount = amountUSD;
      appliedRate = exchangeRate;
    } else {
      originalAmount = amountVES;
      appliedRate = exchangeRate;
    }

    return {
      'id_venta': idVenta,
      'metodo_pago': method.nameString.toLowerCase(),
      'monto_moneda_original': originalAmount,
      'monto_equivalente_usd': amountUSD,
      'tasa_aplicada': appliedRate,
      if (referenceNumber != null && referenceNumber!.isNotEmpty) 'referencia': referenceNumber,
    };
  }
}
