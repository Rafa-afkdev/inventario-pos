import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_inventario_flutter/features/auth/domain/entities/app_user.dart';
import 'package:pos_inventario_flutter/features/auth/data/services/auth_service.dart';
import 'package:pos_inventario_flutter/features/auth/presentation/screens/login_screen.dart';
import 'package:pos_inventario_flutter/core/config/app_theme.dart';
import 'package:pos_inventario_flutter/features/inventory/domain/entities/category.dart';
import 'package:pos_inventario_flutter/features/customers/domain/entities/customer.dart';
import 'package:pos_inventario_flutter/features/suppliers/domain/entities/supplier.dart';
import 'package:pos_inventario_flutter/features/purchases/domain/entities/purchase_invoice.dart';
import 'package:pos_inventario_flutter/features/cash_register/domain/entities/cash_closure.dart';
import 'package:pos_inventario_flutter/main.dart';

void main() {
  group('Auth Unit Tests', () {
    test('AppUser fromJson and toUserProfile conversion', () {
      final json = {
        'id_usuario': 10,
        'username': 'carlosm',
        'email': 'carlos@elsol.com',
        'password_hash': 'abcdef123456',
        'nombre_completo': 'Carlos Mendoza',
        'rol': 'administrador',
        'telefono': '0412-555-0101',
        'activo': true,
        'ultimo_login': '2026-08-16T12:00:00Z',
      };

      final user = AppUser.fromJson(json);
      expect(user.idUsuario, 10);
      expect(user.username, 'carlosm');
      expect(user.isAdmin, isTrue);
      expect(user.roleDisplay, 'Administrador');

      final profile = user.toUserProfile();
      expect(profile.id, '10');
      expect(profile.name, 'Carlos Mendoza');
      expect(profile.email, 'carlos@elsol.com');
    });

    test('AuthService hashPassword computes consistent SHA-256', () {
      final hash1 = AuthService.hashPassword('admin123');
      final hash2 = AuthService.hashPassword('admin123');
      final hashDiff = AuthService.hashPassword('otherpass');

      expect(hash1, equals(hash2));
      expect(hash1, isNot(equals(hashDiff)));
      expect(hash1.length, equals(64)); // SHA-256 hex string length
    });

    test('Category fromJson, toJson and toSupabaseJson conversion', () {
      final json = {
        'id_categoria': 5,
        'nombre': 'Lácteos',
        'descripcion': 'Quesos, leche y yogures',
        'activo': true,
      };

      final cat = Category.fromJson(json);
      expect(cat.id, '5');
      expect(cat.name, 'Lácteos');
      expect(cat.description, 'Quesos, leche y yogures');
      expect(cat.active, isTrue);

      final supabaseJson = cat.toSupabaseJson();
      expect(supabaseJson['nombre'], 'Lácteos');
      expect(supabaseJson['id_categoria'], 5);
    });

    test('Customer entity and credit calculations', () {
      final cust = Customer(
        id: '1',
        cedulaRif: 'V-12345678',
        name: 'Maria Perez',
        creditLimitUSD: 200.0,
        currentDebtUSD: 50.0,
        createdAt: '2026-08-20T10:00:00Z',
      );

      expect(cust.hasDebt, isTrue);
      expect(cust.availableCreditUSD, 150.0);

      final json = cust.toJson();
      expect(json['cedulaRif'], 'V-12345678');
      expect(json['creditLimitUSD'], 200.0);

      final fromJson = Customer.fromJson(json);
      expect(fromJson.name, 'Maria Perez');
      expect(fromJson.currentDebtUSD, 50.0);
    });

    test('Supplier and PurchaseInvoice entity calculations', () {
      final supp = Supplier(
        id: 'prov-1',
        rif: 'J-12345678-9',
        name: 'Distribuidora Polar C.A.',
        createdAt: '2026-08-20T10:00:00Z',
      );

      expect(supp.rif, 'J-12345678-9');

      final purchase = PurchaseInvoice(
        id: 'comp-1',
        invoiceNumber: 'FC-001',
        supplierId: supp.id,
        supplierName: supp.name,
        supplierRif: supp.rif,
        items: [
          PurchaseItem(
            productId: 'prod-1',
            productName: 'Harina PAN',
            packageCount: 10,
            unitsPerPackage: 20,
            totalUnits: 200,
            packageCostUSD: 20.0,
            unitCostUSD: 1.0,
            unitPriceUSD: 1.4,
            subtotalUSD: 200.0,
          ),
        ],
        subtotalUSD: 200.0,
        totalUSD: 200.0,
        totalVES: 14300.0,
        exchangeRate: 71.50,
        isCredit: true,
        dueDate: '2026-09-05T10:00:00Z',
        paidAmountUSD: 50.0,
        pendingAmountUSD: 150.0,
        registeredBy: 'Admin',
        createdAt: '2026-08-20T10:00:00Z',
      );

      expect(purchase.totalUSD, 200.0);
      expect(purchase.pendingAmountUSD, 150.0);
      expect(purchase.isCredit, isTrue);
    });

    test('CashClosure entity and difference calculations', () {
      final closure = CashClosure(
        id: 'cierre-1',
        shiftNumber: 1,
        openedAt: '2026-08-21T08:00:00Z',
        closedAt: '2026-08-21T18:00:00Z',
        cashierId: '1',
        cashierName: 'Admin',
        initialCashUSD: 50.0,
        initialCashVES: 1000.0,
        salesCount: 15,
        totalSalesUSD: 236.81,
        totalSalesVES: 175561.45,
        salesEfectivoUSD: 21.0,
        salesEfectivoVES: 165115.88,
        salesPagoMovilVES: 1637.90,
        salesPuntoVentaVES: 0.0,
        salesBioPagoVES: 0.0,
        salesCreditUSD: 2.01,
        expectedCashUSD: 71.0,
        expectedCashVES: 166115.88,
        actualCashUSD: 71.0,
        actualCashVES: 166115.88,
        differenceUSD: 0.0,
        differenceVES: 0.0,
      );

      expect(closure.isBalanced, isTrue);
      expect(closure.hasShortage, isFalse);
      expect(closure.hasSurplus, isFalse);

      final json = closure.toJson();
      final fromJson = CashClosure.fromJson(json);
      expect(fromJson.shiftNumber, 1);
      expect(fromJson.salesCount, 15);
      expect(fromJson.totalSalesUSD, 236.81);
    });
  });

  group('Login Screen Widget Tests', () {
    testWidgets('LoginScreen renders fields and buttons', (WidgetTester tester) async {
      final state = AppState();

      await tester.pumpWidget(
        AppStateProvider(
          state: state,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const LoginScreen(),
          ),
        ),
      );

      // Verify UI elements
      expect(find.text('SOL POS'), findsOneWidget);
      expect(find.text('Iniciar Sesión'), findsWidgets);
      expect(find.text('Correo Electrónico'), findsOneWidget);
      expect(find.text('Contraseña'), findsNothing);
      expect(find.text('Acceso Rápido Demo'), findsNothing);
      expect(find.text('Crear Usuario'), findsOneWidget);
    });

    testWidgets('LoginScreen validates empty fields on submit', (WidgetTester tester) async {
      final state = AppState();

      await tester.pumpWidget(
        AppStateProvider(
          state: state,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const LoginScreen(),
          ),
        ),
      );

      // Find the ElevatedButton for Iniciar Sesión and tap it
      final loginBtn = find.byType(ElevatedButton);
      expect(loginBtn, findsOneWidget);
      await tester.tap(loginBtn);
      await tester.pumpAndSettle();

      // Expect validation error
      expect(find.text('Por favor ingrese su correo electrónico'), findsOneWidget);
    });
  });
}
