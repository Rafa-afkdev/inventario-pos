import 'dart:convert';
import 'package:http/http.dart' as http;

class ExchangeRateService {
  /// Obtiene la tasa oficial del BCV desde dolarapi.com
  static Future<double> fetchBCVRate() async {
    final url = Uri.parse('https://ve.dolarapi.com/v1/dolares/oficial');
    final response = await http.get(url).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Error del servidor (código ${response.statusCode})');
    }

    final data = jsonDecode(response.body);
    final promedioVal = data['promedio'];
    if (promedioVal == null) {
      throw Exception('No se encontró el campo "promedio" en la respuesta.');
    }

    return double.parse(promedioVal.toString());
  }

  /// Obtiene la tasa promedio de USDT en VES desde Binance P2P
  static Future<double> fetchUSDTBinanceRate() async {
    final url = Uri.parse('https://p2p.binance.com/bapi/c2c/v2/friendly/c2c/adv/search');

    final headers = {
      'Accept': '*/*',
      'Content-Type': 'application/json',
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    };

    final payload = {
      'asset': 'USDT',
      'fiat': 'VES',
      'merchantCheck': false,
      'page': 1,
      'payTypes': [],
      'publisherType': null,
      'rows': 5,
      'tradeType': 'BUY',
    };

    final response = await http.post(
      url,
      headers: headers,
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Binance P2P respondió con código ${response.statusCode}');
    }

    final data = jsonDecode(response.body);
    final anuncios = data['data'] as List<dynamic>?;
    if (anuncios == null || anuncios.isEmpty) {
      throw Exception('No se encontraron ofertas activas en Binance P2P.');
    }

    final List<double> precios = [];
    for (final ad in anuncios) {
      final priceVal = ad['adv']?['price'];
      if (priceVal != null) {
        final price = double.tryParse(priceVal.toString());
        if (price != null) {
          precios.add(price);
        }
      }
    }

    if (precios.isEmpty) {
      throw Exception('No se pudieron extraer precios de los anuncios de Binance P2P.');
    }

    final promedio = precios.reduce((a, b) => a + b) / precios.length;
    return promedio;
  }

  /// Obtiene la tasa paralelo/USDT desde dolarapi.com
  static Future<double> fetchParallelUSDTRate() async {
    final url = Uri.parse('https://ve.dolarapi.com/v1/dolares/paralelo');
    final response = await http.get(url).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Error del servidor (código ${response.statusCode})');
    }

    final data = jsonDecode(response.body);
    final promedioVal = data['promedio'];
    if (promedioVal == null) {
      throw Exception('No se encontró el campo "promedio" en la respuesta.');
    }

    return double.parse(promedioVal.toString());
  }

  /// Obtiene la tasa USDT combinando Binance P2P con fallback a DolarApi Paralelo
  static Future<double> fetchUSDTBestAvailableRate() async {
    try {
      return await fetchUSDTBinanceRate();
    } catch (_) {
      return await fetchParallelUSDTRate();
    }
  }
}
