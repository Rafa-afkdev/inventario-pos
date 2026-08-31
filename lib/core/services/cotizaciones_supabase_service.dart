import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class CotizacionRecord {
  final int? id;
  final double precioBCV;
  final double? precioBCVAnterior;
  final double? precioUSDT;
  final double? precioUSDTAnterior;
  final String fecha;
  final String hora;
  final String? usuarioRegistro;
  final String? createdAt;

  CotizacionRecord({
    this.id,
    required this.precioBCV,
    this.precioBCVAnterior,
    this.precioUSDT,
    this.precioUSDTAnterior,
    required this.fecha,
    required this.hora,
    this.usuarioRegistro,
    this.createdAt,
  });

  factory CotizacionRecord.fromJson(Map<String, dynamic> json) {
    return CotizacionRecord(
      id: (json['id_cotizacion'] as num?)?.toInt(),
      precioBCV: (json['precio'] as num?)?.toDouble() ?? 0.0,
      precioBCVAnterior: (json['precio_anterior'] as num?)?.toDouble(),
      precioUSDT: (json['precio_usdt'] as num?)?.toDouble(),
      precioUSDTAnterior: (json['precio_usdt_anterior'] as num?)?.toDouble(),
      fecha: json['fecha']?.toString() ?? '',
      hora: json['hora']?.toString() ?? '',
      usuarioRegistro: json['usuario_registro']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }
}

class CotizacionesSupabaseService {
  SupabaseClient get _supabase => Supabase.instance.client;

  /// Fetch the latest quotation record from public.cotizaciones
  Future<CotizacionRecord?> fetchLatestCotizacion() async {
    try {
      final response = await _supabase
          .from('cotizaciones')
          .select()
          .order('id_cotizacion', ascending: false)
          .limit(1);

      final List list = response as List;
      if (list.isNotEmpty) {
        return CotizacionRecord.fromJson(Map<String, dynamic>.from(list.first));
      }
    } catch (e) {
      debugPrint('Nota al consultar última cotización en Supabase: $e');
    }
    return null;
  }

  /// Register a new quotation rate in public.cotizaciones upon login
  Future<CotizacionRecord?> registerCotizacionOnLogin({
    required double bcvRate,
    required double usdtRate,
    String? userId,
  }) async {
    try {
      final latest = await fetchLatestCotizacion();
      final now = DateTime.now();
      final fechaStr = DateFormat('yyyy-MM-dd').format(now);
      final horaStr = DateFormat('HH:mm:ss').format(now);

      final Map<String, dynamic> data = {
        'precio': bcvRate,
        'precio_anterior': latest?.precioBCV ?? bcvRate,
        'precio_usdt': usdtRate,
        'precio_usdt_anterior': latest?.precioUSDT ?? usdtRate,
        'fecha': fechaStr,
        'hora': horaStr,
      };

      final isUuid = userId != null && RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(userId);
      if (isUuid) {
        data['usuario_registro'] = userId;
      }

      final response = await _supabase
          .from('cotizaciones')
          .insert(data)
          .select()
          .single();

      debugPrint('✅ Cotización registrada en Supabase: BCV=$bcvRate, USDT=$usdtRate');
      return CotizacionRecord.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      debugPrint('Nota al registrar cotización en Supabase: $e');
      return null;
    }
  }
}
