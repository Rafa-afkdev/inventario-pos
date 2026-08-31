import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/purchase_invoice.dart';

class PurchaseSupabaseService {
  SupabaseClient get _supabase => Supabase.instance.client;

  /// Fetch all purchases from public.compras
  Future<List<PurchaseInvoice>> fetchPurchases() async {
    try {
      final response = await _supabase
          .from('compras')
          .select('*, proveedores(nombre, rif), detalle_compras(*, productos(nombre))')
          .order('id_compra', ascending: false);

      final List list = response as List;
      return list.map((item) {
        final map = Map<String, dynamic>.from(item);
        final provMap = map['proveedores'] != null ? Map<String, dynamic>.from(map['proveedores']) : {};
        final rawDetails = map['detalle_compras'] as List? ?? [];

        final items = rawDetails.map((d) {
          final dMap = Map<String, dynamic>.from(d);
          final prodName = dMap['productos'] != null ? dMap['productos']['nombre'] ?? 'Producto' : 'Producto';
          return PurchaseItem(
            productId: (dMap['id_producto'] ?? '').toString(),
            productName: prodName.toString(),
            packageCount: 1,
            unitsPerPackage: 1,
            totalUnits: (dMap['cantidad'] as num?)?.toInt() ?? 1,
            packageCostUSD: (dMap['precio_unitario_usd'] as num?)?.toDouble() ?? 0.0,
            unitCostUSD: (dMap['precio_unitario_usd'] as num?)?.toDouble() ?? 0.0,
            unitPriceUSD: (dMap['precio_unitario_usd'] as num?)?.toDouble() ?? 0.0,
            subtotalUSD: (dMap['subtotal_usd'] as num?)?.toDouble() ?? 0.0,
          );
        }).toList();

        return PurchaseInvoice(
          id: (map['id_compra'] ?? '').toString(),
          invoiceNumber: (map['numero_factura'] ?? '').toString(),
          controlNumber: map['numero_control']?.toString(),
          supplierId: (map['id_proveedor'] ?? '').toString(),
          supplierName: (provMap['nombre'] ?? 'Proveedor').toString(),
          supplierRif: (provMap['rif'] ?? '').toString(),
          items: items,
          subtotalUSD: (map['subtotal_usd'] as num?)?.toDouble() ?? 0.0,
          totalUSD: (map['total_usd'] as num?)?.toDouble() ?? 0.0,
          totalVES: (map['total_bs'] as num?)?.toDouble() ?? 0.0,
          exchangeRate: (map['tasa_cambio'] as num?)?.toDouble() ?? 1.0,
          isCredit: map['estado'] == 'pendiente_pago',
          paidAmountUSD: 0.0,
          pendingAmountUSD: (map['total_usd'] as num?)?.toDouble() ?? 0.0,
          status: (map['estado'] ?? 'recibida').toString(),
          notes: map['notas']?.toString(),
          registeredBy: 'Sistema',
          createdAt: map['created_at']?.toString() ?? DateTime.now().toIso8601String(),
        );
      }).toList();
    } catch (e) {
      debugPrint('Nota al consultar compras en Supabase: $e');
      return [];
    }
  }

  /// Save purchase invoice and details in Supabase
  Future<bool> savePurchase(PurchaseInvoice invoice) async {
    try {
      final purchaseData = invoice.toSupabaseJson();
      final res = await _supabase
          .from('compras')
          .insert(purchaseData)
          .select('id_compra')
          .single();

      final idCompra = res['id_compra'];

      if (idCompra != null && invoice.items.isNotEmpty) {
        final details = invoice.items.map((it) {
          final intProdId = int.tryParse(it.productId);
          return {
            'id_compra': idCompra,
            'id_producto': intProdId ?? 1,
            'cantidad': it.totalUnits,
            'precio_unitario_usd': it.unitCostUSD,
            'precio_unitario_bs': it.unitCostUSD * invoice.exchangeRate,
            'subtotal_usd': it.subtotalUSD,
            'subtotal_bs': it.subtotalUSD * invoice.exchangeRate,
          };
        }).toList();

        await _supabase.from('detalle_compras').insert(details);
      }

      return true;
    } catch (e) {
      debugPrint('Nota al registrar compra en Supabase: $e');
      return false;
    }
  }
}
