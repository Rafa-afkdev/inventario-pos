import 'dart:math';

class Calculations {
  // 1. Costo Unitario ($) = Costo del Empaque / Unidades por Empaque
  static double calculateUnitCostUSD(double packageCostUSD, int unitsPerPackage) {
    if (unitsPerPackage <= 0) return 0.0;
    return packageCostUSD / unitsPerPackage;
  }

  // 2. Stock Total en Unidades = Empaques * Unidades por Empaque
  static int calculateTotalStock(int packageCount, int unitsPerPackage) {
    return max(0, packageCount) * max(1, unitsPerPackage);
  }

  // 3. Precio Sin IVA = Precio Venta / (1 + %IVA / 100)
  static double calculatePriceWithoutVAT(double unitPriceUSD, double vatPercentage) {
    final vatFactor = 1.0 + (vatPercentage / 100.0);
    return unitPriceUSD / vatFactor;
  }

  // 4. Ganancia Neta por Unidad = Precio Sin IVA - Costo Unitario
  static double calculateNetProfitUSD(double unitPriceUSD, double vatPercentage, double unitCostUSD) {
    final priceNoVat = calculatePriceWithoutVAT(unitPriceUSD, vatPercentage);
    return priceNoVat - unitCostUSD;
  }

  // 5. Porcentaje de Rentabilidad Neta = (Ganancia Neta / Costo Unitario) * 100
  static double calculateNetProfitabilityPercent(double unitPriceUSD, double vatPercentage, double unitCostUSD) {
    if (unitCostUSD <= 0) return 0.0;
    final netProfit = calculateNetProfitUSD(unitPriceUSD, vatPercentage, unitCostUSD);
    return (netProfit / unitCostUSD) * 100.0;
  }

  // 6. USD to VES conversion
  static double usdToVes(double amountUSD, double rate) {
    return amountUSD * rate;
  }

  // 7. VES to USD conversion
  static double vesToUsd(double amountVES, double rate) {
    if (rate <= 0) return 0.0;
    return amountVES / rate;
  }
}
