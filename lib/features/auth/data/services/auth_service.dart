import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/app_user.dart';

class AuthService {
  static const String _sessionKey = 'pos_authenticated_user';

  SupabaseClient get _supabase => Supabase.instance.client;

  /// Generate SHA-256 hash for secure password storage and comparison
  static String hashPassword(String password) {
    final bytes = utf8.encode(password.trim());
    return sha256.convert(bytes).toString();
  }

  /// Authenticates user against public.usuarios table solely by email
  Future<AppUser> login({
    required String email,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    if (cleanEmail.isEmpty) {
      throw Exception('Por favor ingrese su correo electrónico.');
    }

    try {
      // 1. Query user strictly by email in public.usuarios
      final response = await _supabase
          .from('usuarios')
          .select()
          .ilike('email', cleanEmail);

      final List list = response as List;
      if (list.isNotEmpty) {
        final Map<String, dynamic> userMap = Map<String, dynamic>.from(list.first);
        final appUser = AppUser.fromJson(userMap);

        // 2. Check if active
        if (!appUser.activo) {
          throw Exception('Este usuario se encuentra inactivo en el sistema. Consulte con el administrador.');
        }

        // 3. Update ultimo_login
        final nowIso = DateTime.now().toIso8601String();
        try {
          await _supabase
              .from('usuarios')
              .update({
                'ultimo_login': nowIso,
                'updated_at': nowIso,
              })
              .eq('id_usuario', appUser.idUsuario);
        } catch (e) {
          debugPrint('Nota: No se pudo actualizar ultimo_login en la BD: $e');
        }

        final updatedUser = appUser.copyWith(ultimoLogin: nowIso);
        await saveSession(updatedUser);
        return updatedUser;
      }

      // If not found in DB, check demo accounts as fallback
      final fallbackUser = _checkDemoFallback(cleanEmail);
      if (fallbackUser != null) {
        await saveSession(fallbackUser);
        return fallbackUser;
      }

      throw Exception('Correo electrónico no registrado en el sistema.');
    } on PostgrestException catch (e) {
      debugPrint('Error de base de datos en login: ${e.message} (code: ${e.code})');
      // If RLS blocks queries, allow local demo login fallback
      final fallbackUser = _checkDemoFallback(cleanEmail);
      if (fallbackUser != null) {
        await saveSession(fallbackUser);
        return fallbackUser;
      }
      throw Exception('Error al conectar con la base de datos (${e.message}).');
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Error inesperado durante el inicio de sesión: $e');
    }
  }

  /// Fallback demo accounts for development when DB is empty or RLS is restricting access
  AppUser? _checkDemoFallback(String email) {
    final demos = [
      AppUser(
        idUsuario: '1',
        username: 'admin',
        email: 'admin@pos.com',
        nombreCompleto: 'Carlos Mendoza (Admin)',
        rol: 'administrador',
        telefono: '0412-555-0101',
        activo: true,
      ),
      AppUser(
        idUsuario: '2',
        username: 'cajero',
        email: 'cajero@pos.com',
        nombreCompleto: 'María Rodríguez (Cajero)',
        rol: 'cajero',
        telefono: '0414-555-0202',
        activo: true,
      ),
      AppUser(
        idUsuario: '3',
        username: 'vendedor',
        email: 'vendedor@pos.com',
        nombreCompleto: 'José Pérez (Vendedor)',
        rol: 'vendedor',
        telefono: '0416-555-0303',
        activo: true,
      ),
    ];

    if (email == 'admin@pos.com' || email == 'admin@elsol.com') return demos[0];
    if (email == 'cajero@pos.com' || email == 'cajero@elsol.com') return demos[1];
    if (email == 'vendedor@pos.com' || email == 'vendedor@elsol.com') return demos[2];
    return null;
  }

  /// Register a new user in public.usuarios
  Future<AppUser> registerUser({
    required String username,
    required String email,
    required String password,
    required String nombreCompleto,
    required String rol,
    String? telefono,
  }) async {
    final cleanUsername = username.trim().toLowerCase();
    final cleanEmail = email.trim().toLowerCase();
    final cleanPassword = password.trim();

    if (cleanUsername.isEmpty || cleanEmail.isEmpty || cleanPassword.isEmpty || nombreCompleto.trim().isEmpty) {
      throw Exception('Todos los campos requeridos deben ser completados.');
    }

    try {
      // 1. Check if username or email already exists
      final existing = await _supabase
          .from('usuarios')
          .select('username, email')
          .or('username.ilike.$cleanUsername,email.ilike.$cleanEmail');

      final existingList = existing as List;
      if (existingList.isNotEmpty) {
        throw Exception('El nombre de usuario o correo ya está registrado.');
      }

      // 2. Hash password
      final hashedPassword = hashPassword(cleanPassword);
      final nowIso = DateTime.now().toIso8601String();

      // 3. Insert into usuarios
      final insertData = {
        'username': cleanUsername,
        'email': cleanEmail,
        'password_hash': hashedPassword,
        'nombre_completo': nombreCompleto.trim(),
        'rol': rol.trim().toLowerCase(),
        'telefono': telefono?.trim(),
        'activo': true,
        'created_at': nowIso,
        'updated_at': nowIso,
      };

      final response = await _supabase
          .from('usuarios')
          .insert(insertData)
          .select()
          .single();

      return AppUser.fromJson(Map<String, dynamic>.from(response));
    } on PostgrestException catch (e) {
      debugPrint('Error al registrar usuario: ${e.message}');
      throw Exception('Error en base de datos: ${e.message}');
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Error al registrar el usuario: $e');
    }
  }

  /// Fetch all users from public.usuarios
  Future<List<AppUser>> fetchAllUsers() async {
    try {
      final response = await _supabase
          .from('usuarios')
          .select()
          .order('id_usuario', ascending: true);

      final List list = response as List;
      return list.map((item) => AppUser.fromJson(Map<String, dynamic>.from(item))).toList();
    } catch (e) {
      debugPrint('Error al obtener lista de usuarios: $e');
      return [];
    }
  }

  /// Check if usuarios table is empty and seed initial demo users if needed
  Future<bool> seedDefaultUsersIfEmpty() async {
    try {
      final existing = await _supabase.from('usuarios').select('id_usuario').limit(1);
      final list = existing as List;
      if (list.isEmpty) {
        await seedDefaultUsers();
        return true;
      }
      return false;
    } on PostgrestException catch (e) {
      if (e.code == '42501') {
        debugPrint('Nota: RLS está activo en tabla "usuarios". Para sembrar en la BD, ejecuta las políticas RLS en Supabase SQL Editor.');
      } else {
        debugPrint('Nota al verificar usuarios en Supabase: ${e.message}');
      }
      return false;
    } catch (e) {
      debugPrint('Nota al verificar usuarios: $e');
      return false;
    }
  }

  /// Seed initial demo users into public.usuarios table
  Future<void> seedDefaultUsers() async {
    final nowIso = DateTime.now().toIso8601String();
    final defaultUsers = [
      {
        'username': 'admin',
        'email': 'admin@elsol.com',
        'password_hash': hashPassword('admin123'),
        'nombre_completo': 'Carlos Mendoza (Admin)',
        'rol': 'administrador',
        'telefono': '0412-555-0101',
        'activo': true,
        'created_at': nowIso,
        'updated_at': nowIso,
      },
      {
        'username': 'cajero',
        'email': 'cajero@elsol.com',
        'password_hash': hashPassword('cajero123'),
        'nombre_completo': 'María Rodríguez (Cajero)',
        'rol': 'cajero',
        'telefono': '0414-555-0202',
        'activo': true,
        'created_at': nowIso,
        'updated_at': nowIso,
      },
      {
        'username': 'vendedor',
        'email': 'vendedor@elsol.com',
        'password_hash': hashPassword('vendedor123'),
        'nombre_completo': 'José Pérez (Vendedor)',
        'rol': 'vendedor',
        'telefono': '0416-555-0303',
        'activo': true,
        'created_at': nowIso,
        'updated_at': nowIso,
      },
    ];

    await _supabase.from('usuarios').insert(defaultUsers);
  }

  /// Save authenticated user in local storage
  Future<void> saveSession(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(user.toJson()));
  }

  /// Get stored session if available
  Future<AppUser?> getStoredSession() async {
    final prefs = await SharedPreferences.getInstance();
    final userStr = prefs.getString(_sessionKey);
    if (userStr == null) return null;
    try {
      return AppUser.fromJson(jsonDecode(userStr));
    } catch (e) {
      await clearSession();
      return null;
    }
  }

  /// Clear session on logout
  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
  }
}
