import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/category.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/inventory_movement.dart';

class InventorySupabaseService {
  SupabaseClient get _supabase => Supabase.instance.client;

  // ==========================================
  // CATEGORÍAS
  // ==========================================

  /// Fetch categories from public.categorias in Supabase
  Future<List<Category>> fetchCategories() async {
    try {
      final response = await _supabase
          .from('categorias')
          .select()
          .order('id_categoria', ascending: true);

      final List list = response as List;
      return list.map((item) => Category.fromJson(Map<String, dynamic>.from(item))).toList();
    } catch (e) {
      debugPrint('Nota al consultar categorías en Supabase: $e');
      return [];
    }
  }

  /// Insert or update category in public.categorias
  Future<Category?> saveCategory(Category category) async {
    try {
      final data = category.toSupabaseJson();
      final response = await _supabase
          .from('categorias')
          .insert(data)
          .select()
          .single();

      return Category.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      debugPrint('Nota al guardar categoría en Supabase: $e');
      return null;
    }
  }

  /// Delete category from public.categorias in Supabase
  Future<bool> deleteCategory({required String id, required String name}) async {
    try {
      final intId = int.tryParse(id);
      if (intId != null && intId > 0) {
        await _supabase.from('categorias').delete().eq('id_categoria', intId);
      } else {
        await _supabase.from('categorias').delete().eq('nombre', name);
      }
      return true;
    } catch (e) {
      debugPrint('Nota al eliminar categoría en Supabase: $e');
      return false;
    }
  }

  /// Seed initial categories if table is empty
  Future<void> seedInitialCategoriesIfEmpty(List<Category> defaults) async {
    try {
      final existing = await _supabase.from('categorias').select('id_categoria').limit(1);
      final list = existing as List;
      if (list.isEmpty) {
        final insertList = defaults.map((c) => {
          'nombre': c.name,
          'descripcion': c.description ?? '',
          'activo': c.active,
        }).toList();
        await _supabase.from('categorias').insert(insertList);
      }
    } catch (e) {
      debugPrint('Nota al sembrar categorías en Supabase: $e');
    }
  }

  // ==========================================
  // PRODUCTOS
  // ==========================================

  /// Fetch products from public.productos in Supabase
  Future<List<Product>> fetchProducts() async {
    try {
      final response = await _supabase
          .from('productos')
          .select('*, categorias(nombre)')
          .order('id_producto', ascending: true);

      final List list = response as List;
      return list.map((item) {
        final map = Map<String, dynamic>.from(item);
        final catName = map['categorias'] != null && map['categorias']['nombre'] != null
            ? map['categorias']['nombre'].toString()
            : 'General';

        return Product(
          id: (map['id_producto'] ?? map['id'] ?? '').toString(),
          code: (map['codigo_barra'] ?? map['sku'] ?? '').toString(),
          name: (map['nombre'] ?? '').toString(),
          category: catName,
          packageCount: 1,
          unitsPerPackage: 1,
          packageCostUSD: (map['precio_costo_usd'] as num?)?.toDouble() ?? 0.0,
          totalUnitsStock: (map['stock'] as num?)?.toInt() ?? 0,
          unitPriceUSD: (map['precio_venta_usd'] as num?)?.toDouble() ?? 0.0,
          vatPercentage: 16.0,
          minStockAlert: (map['stock_minimo'] as num?)?.toInt() ?? 2,
          createdAt: map['created_at']?.toString() ?? DateTime.now().toIso8601String(),
          updatedAt: map['updated_at']?.toString() ?? DateTime.now().toIso8601String(),
        );
      }).toList();
    } catch (e) {
      debugPrint('Nota al consultar productos en Supabase: $e');
      return [];
    }
  }

  /// Save or update product in public.productos in Supabase
  Future<bool> saveProduct({
    required Product product,
    int? idCategoria,
    bool isEdit = false,
  }) async {
    try {
      final intId = int.tryParse(product.id);
      final productData = {
        'nombre': product.name,
        'sku': product.code.isNotEmpty ? product.code : null,
        'codigo_barra': product.code.isNotEmpty ? product.code : null,
        'stock': product.totalUnitsStock,
        'stock_minimo': product.minStockAlert,
        'precio_costo_usd': product.unitCostUSD,
        'precio_venta_usd': product.unitPriceUSD,
        'precio_venta_bs': product.priceWithoutVAT,
        'activo': true,
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (idCategoria != null && idCategoria > 0) {
        productData['id_categoria'] = idCategoria;
      }

      if (isEdit && intId != null && intId > 0) {
        await _supabase
            .from('productos')
            .update(productData)
            .eq('id_producto', intId);
      } else {
        productData['created_at'] = DateTime.now().toIso8601String();
        await _supabase
            .from('productos')
            .insert(productData);
      }
      return true;
    } catch (e) {
      debugPrint('Nota al sincronizar producto con Supabase: $e');
      return false;
    }
  }

  // ==========================================
  // MOVIMIENTOS DE INVENTARIO
  // ==========================================

  /// Fetch all inventory movements from public.movimientos_inventario
  Future<List<InventoryMovement>> fetchMovements() async {
    try {
      final response = await _supabase
          .from('movimientos_inventario')
          .select('*, productos(nombre)')
          .order('id_movimiento', ascending: false);

      final List list = response as List;
      return list.map((item) {
        final map = Map<String, dynamic>.from(item);
        final prodName = map['productos'] != null && map['productos']['nombre'] != null
            ? map['productos']['nombre'].toString()
            : 'Producto';

        return InventoryMovement.fromSupabaseJson(map, prodName: prodName);
      }).toList();
    } catch (e) {
      debugPrint('Nota al consultar movimientos en Supabase: $e');
      return [];
    }
  }

  /// Save inventory movement into public.movimientos_inventario
  Future<bool> saveMovement(InventoryMovement mov) async {
    try {
      final intProdId = int.tryParse(mov.productId);
      if (intProdId == null || intProdId <= 0) return false;

      final data = {
        'id_producto': intProdId,
        'tipo_movimiento': mov.type.nameString.toLowerCase(),
        'cantidad': mov.quantityUnits,
        'stock_anterior': mov.previousStock ?? 0,
        'stock_nuevo': mov.newStock ?? 0,
        'motivo': mov.reason,
        'created_at': mov.timestamp,
      };

      await _supabase.from('movimientos_inventario').insert(data);
      return true;
    } catch (e) {
      debugPrint('Nota al registrar movimiento en Supabase: $e');
      return false;
    }
  }
}
