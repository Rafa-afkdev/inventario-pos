import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/customer.dart';
import '../../domain/entities/customer_payment.dart';

class CustomerSupabaseService {
  SupabaseClient get _supabase => Supabase.instance.client;

  /// Fetch all customers from public.clientes
  Future<List<Customer>> fetchCustomers() async {
    try {
      final response = await _supabase
          .from('clientes')
          .select()
          .order('nombre', ascending: true);

      final List list = response as List;
      return list.map((item) => Customer.fromJson(Map<String, dynamic>.from(item))).toList();
    } catch (e) {
      debugPrint('Nota al consultar clientes en Supabase: $e');
      return [];
    }
  }

  /// Save or update customer in public.clientes
  Future<Customer?> saveCustomer(Customer customer) async {
    try {
      final intId = int.tryParse(customer.id);
      final data = customer.toSupabaseJson();

      if (intId != null && intId > 0) {
        final res = await _supabase
            .from('clientes')
            .update(data)
            .eq('id_cliente', intId)
            .select()
            .single();
        return Customer.fromJson(Map<String, dynamic>.from(res));
      } else {
        data.remove('id_cliente');
        final res = await _supabase
            .from('clientes')
            .insert(data)
            .select()
            .single();
        return Customer.fromJson(Map<String, dynamic>.from(res));
      }
    } catch (e) {
      debugPrint('Nota al guardar cliente en Supabase: $e');
      return null;
    }
  }

  /// Delete customer from public.clientes
  Future<bool> deleteCustomer({required String id, required String cedulaRif}) async {
    try {
      final intId = int.tryParse(id);
      if (intId != null && intId > 0) {
        await _supabase.from('clientes').delete().eq('id_cliente', intId);
      } else {
        await _supabase.from('clientes').delete().eq('cedula_rif', cedulaRif);
      }
      return true;
    } catch (e) {
      debugPrint('Nota al eliminar cliente en Supabase: $e');
      return false;
    }
  }

  /// Fetch all customer payments from public.pagos_clientes
  Future<List<CustomerPayment>> fetchCustomerPayments() async {
    try {
      final response = await _supabase
          .from('pagos_clientes')
          .select('*, clientes(nombre)')
          .order('id_pago', ascending: false);

      final List list = response as List;
      return list.map((item) => CustomerPayment.fromSupabaseJson(Map<String, dynamic>.from(item))).toList();
    } catch (e) {
      debugPrint('Nota al consultar abonos de clientes en Supabase: $e');
      return [];
    }
  }

  /// Save customer payment in public.pagos_clientes
  Future<CustomerPayment?> saveCustomerPayment(CustomerPayment payment) async {
    try {
      final data = payment.toSupabaseJson();
      final res = await _supabase
          .from('pagos_clientes')
          .insert(data)
          .select('*, clientes(nombre)')
          .single();
      return CustomerPayment.fromSupabaseJson(Map<String, dynamic>.from(res));
    } catch (e) {
      debugPrint('Nota al guardar abono de cliente en Supabase: $e');
      return null;
    }
  }
}
