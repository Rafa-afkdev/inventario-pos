import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/sale.dart';

class SaleSupabaseService {
  SupabaseClient get _supabase => Supabase.instance.client;

  /// Fetch all sales with items, payments, and customer info from Supabase
  Future<List<Sale>> fetchSales() async {
    try {
      final response = await _supabase
          .from('ventas')
          .select('*, clientes(id_cliente, nombre, cedula_rif), detalle_ventas(*, productos(id_producto, nombre)), pagos_ventas(*)')
          .order('id_venta', ascending: false);

      final List list = response as List;
      return list.map((item) => Sale.fromSupabaseJson(Map<String, dynamic>.from(item))).toList();
    } catch (e) {
      debugPrint('Nota al consultar ventas en Supabase: $e');
      return [];
    }
  }

  /// Save full sale (header in 'ventas', items in 'detalle_ventas', payments in 'pagos_ventas')
  Future<Sale?> saveSale(Sale sale) async {
    try {
      // 1. Insert header into 'ventas'
      final saleData = sale.toSupabaseJson();
      final res = await _supabase
          .from('ventas')
          .insert(saleData)
          .select('id_venta')
          .single();

      final idVenta = res['id_venta'];
      if (idVenta == null) return null;

      // 2. Insert items into 'detalle_ventas'
      if (sale.items.isNotEmpty) {
        final itemsData = sale.items.map((it) {
          return it.toSupabaseJson(
            idVenta: idVenta,
            exchangeRate: sale.exchangeRate,
          );
        }).toList();

        await _supabase.from('detalle_ventas').insert(itemsData);
      }

      // 3. Insert payments into 'pagos_ventas'
      if (sale.payments.isNotEmpty) {
        final paymentsData = sale.payments.map((p) {
          return p.toSupabaseJson(
            idVenta: idVenta,
            exchangeRate: sale.exchangeRate,
          );
        }).toList();

        await _supabase.from('pagos_ventas').insert(paymentsData);
      }

      return sale.copyWith(id: idVenta.toString());
    } catch (e) {
      debugPrint('Nota al registrar venta completa en Supabase: $e');
      return null;
    }
  }

  /// Update sale to voided status in Supabase
  Future<bool> voidSaleInSupabase({required String saleId, required String voidReason}) async {
    try {
      final intId = int.tryParse(saleId);
      if (intId != null && intId > 0) {
        await _supabase
            .from('ventas')
            .update({
              'estado': 'anulada',
              'notas': voidReason,
            })
            .eq('id_venta', intId);
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Nota al anular venta en Supabase: $e');
      return false;
    }
  }
}
