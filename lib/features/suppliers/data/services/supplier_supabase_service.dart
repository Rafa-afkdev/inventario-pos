import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/supplier.dart';

class SupplierSupabaseService {
  SupabaseClient get _supabase => Supabase.instance.client;

  /// Fetch all suppliers from public.proveedores
  Future<List<Supplier>> fetchSuppliers() async {
    try {
      final response = await _supabase
          .from('proveedores')
          .select()
          .order('nombre', ascending: true);

      final List list = response as List;
      return list.map((item) => Supplier.fromJson(Map<String, dynamic>.from(item))).toList();
    } catch (e) {
      debugPrint('Nota al consultar proveedores en Supabase: $e');
      return [];
    }
  }

  /// Save or update supplier in public.proveedores
  Future<Supplier?> saveSupplier(Supplier supplier) async {
    try {
      final data = supplier.toSupabaseJson();

      final res = await _supabase
          .from('proveedores')
          .upsert(data, onConflict: 'id_proveedor')
          .select()
          .single();

      return Supplier.fromJson(Map<String, dynamic>.from(res));
    } catch (e) {
      debugPrint('Nota al guardar proveedor en Supabase: $e');
      return null;
    }
  }

  /// Delete supplier from public.proveedores
  Future<bool> deleteSupplier({required String id, required String rif}) async {
    try {
      await _supabase.from('proveedores').delete().eq('id_proveedor', id);
      return true;
    } catch (e) {
      debugPrint('Nota al eliminar proveedor en Supabase: $e');
      return false;
    }
  }
}
