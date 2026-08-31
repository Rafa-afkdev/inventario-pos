import '../../../../core/utils/calculations.dart';

class Product {
  final String id;
  final String code; // Barcode / SKU
  final String name;
  final String category;

  // Package metrics
  final int packageCount;
  final int unitsPerPackage;
  final double packageCostUSD;

  // Calculated unit metrics & stock state
  final int totalUnitsStock;
  
  // Pricing & Tax
  final double unitPriceUSD; // Retail price with VAT included
  final double vatPercentage; // e.g. 16.0
  final int minStockAlert;

  final String createdAt;
  final String updatedAt;

  Product({
    required this.id,
    required this.code,
    required this.name,
    required this.category,
    required this.packageCount,
    required this.unitsPerPackage,
    required this.packageCostUSD,
    required this.totalUnitsStock,
    required this.unitPriceUSD,
    required this.vatPercentage,
    required this.minStockAlert,
    required this.createdAt,
    required this.updatedAt,
  });

  // Business logic getters mapped from Calculations utility
  double get unitCostUSD => Calculations.calculateUnitCostUSD(packageCostUSD, unitsPerPackage);
  double get priceWithoutVAT => Calculations.calculatePriceWithoutVAT(unitPriceUSD, vatPercentage);
  double get netProfitUSD => Calculations.calculateNetProfitUSD(unitPriceUSD, vatPercentage, unitCostUSD);
  double get netProfitabilityPercent => Calculations.calculateNetProfitabilityPercent(unitPriceUSD, vatPercentage, unitCostUSD);

  double priceInVES(double exchangeRate) => Calculations.usdToVes(unitPriceUSD, exchangeRate);
  double unitCostInVES(double exchangeRate) => Calculations.usdToVes(unitCostUSD, exchangeRate);
  double priceInUSDT({required double exchangeRateVES, required double exchangeRateUSDT}) {
    if (exchangeRateUSDT <= 0) return unitPriceUSD;
    final priceVES = priceInVES(exchangeRateVES);
    return priceVES / exchangeRateUSDT;
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as String,
      code: json['code'] as String,
      name: json['name'] as String,
      category: json['category'] as String,
      packageCount: (json['packageCount'] as num).toInt(),
      unitsPerPackage: (json['unitsPerPackage'] as num).toInt(),
      packageCostUSD: (json['packageCostUSD'] as num).toDouble(),
      totalUnitsStock: (json['totalUnitsStock'] as num).toInt(),
      unitPriceUSD: (json['unitPriceUSD'] as num).toDouble(),
      vatPercentage: (json['vatPercentage'] as num).toDouble(),
      minStockAlert: json['minStockAlert'] != null ? (json['minStockAlert'] as num).toInt() : 10,
      createdAt: json['createdAt'] as String,
      updatedAt: json['updatedAt'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'name': name,
      'category': category,
      'packageCount': packageCount,
      'unitsPerPackage': unitsPerPackage,
      'packageCostUSD': packageCostUSD,
      'totalUnitsStock': totalUnitsStock,
      'unitPriceUSD': unitPriceUSD,
      'vatPercentage': vatPercentage,
      'minStockAlert': minStockAlert,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  Product copyWith({
    String? code,
    String? name,
    String? category,
    int? packageCount,
    int? unitsPerPackage,
    double? packageCostUSD,
    int? totalUnitsStock,
    double? unitPriceUSD,
    double? vatPercentage,
    int? minStockAlert,
    String? updatedAt,
  }) {
    return Product(
      id: id,
      code: code ?? this.code,
      name: name ?? this.name,
      category: category ?? this.category,
      packageCount: packageCount ?? this.packageCount,
      unitsPerPackage: unitsPerPackage ?? this.unitsPerPackage,
      packageCostUSD: packageCostUSD ?? this.packageCostUSD,
      totalUnitsStock: totalUnitsStock ?? this.totalUnitsStock,
      unitPriceUSD: unitPriceUSD ?? this.unitPriceUSD,
      vatPercentage: vatPercentage ?? this.vatPercentage,
      minStockAlert: minStockAlert ?? this.minStockAlert,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
