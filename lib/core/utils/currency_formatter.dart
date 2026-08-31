import 'package:intl/intl.dart';

class CurrencyFormatter {
  static final NumberFormat _usdFormat = NumberFormat.currency(
    locale: 'en_US',
    symbol: '\$',
    decimalDigits: 2,
  );


  static String formatUSD(double amount) {
    return _usdFormat.format(amount);
  }

  static String formatVES(double amount) {
    try {
      // In Dart/intl, es_VE uses comma for decimal and period for thousands.
      // But some systems don't have es_VE locale fully loaded in web/flutter.
      // Let's create a robust backup formatting.
      final formatter = NumberFormat('#,##0.00', 'es_VE');
      return 'Bs. ${formatter.format(amount)}';
    } catch (e) {
      // Fallback
      final formatter = NumberFormat('#,##0.00', 'en_US');
      return 'Bs. ${formatter.format(amount)}';
    }
  }
}
