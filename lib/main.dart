import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_theme.dart';
import 'core/config/initial_data.dart';
import 'core/utils/exchange_rate_service.dart';
import 'features/auth/domain/entities/app_user.dart';
import 'features/auth/data/services/auth_service.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/customers/domain/entities/customer.dart';
import 'features/customers/domain/entities/customer_payment.dart';
import 'features/customers/data/services/customer_supabase_service.dart';
import 'features/suppliers/domain/entities/supplier.dart';
import 'features/suppliers/data/services/supplier_supabase_service.dart';
import 'features/purchases/domain/entities/purchase_invoice.dart';
import 'features/purchases/domain/entities/supplier_payment.dart';
import 'features/purchases/data/services/purchase_supabase_service.dart';
import 'features/inventory/domain/entities/category.dart';
import 'features/inventory/domain/entities/inventory_movement.dart';
import 'features/inventory/domain/entities/product.dart';
import 'features/inventory/data/services/inventory_supabase_service.dart';
import 'features/pos_billing/domain/entities/store_config.dart';
import 'features/pos_billing/domain/entities/user_profile.dart';
import 'features/pos_billing/domain/entities/sale.dart';
import 'features/pos_billing/domain/entities/payment_line.dart';
import 'features/pos_billing/data/services/sale_supabase_service.dart';
import 'features/pos_billing/presentation/screens/dashboard_screen.dart';
import 'features/cash_register/domain/entities/cash_closure.dart';
import 'core/services/cotizaciones_supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Supabase.initialize(
    url: 'https://ftyfsugenbifidyghkqx.supabase.co',
    publishableKey: 'sb_publishable_cABrs4OKt8lwOPQprYuIKg_SslU3-Yj',
  );

  final state = AppState();
  await state.loadFromStorage();
  runApp(
    AppStateProvider(
      state: state,
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    return MaterialApp(
      title: 'POS & Inventario Multimoneda',
      theme: AppTheme.darkTheme,
      debugShowCheckedModeBanner: false,
      home: state.isAuthenticated ? const DashboardScreen() : const LoginScreen(),
    );
  }
}

// Global App State managing persistence and data mutations
class AppState extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final InventorySupabaseService _inventoryService = InventorySupabaseService();
  final CustomerSupabaseService _customerService = CustomerSupabaseService();
  final SupplierSupabaseService _supplierService = SupplierSupabaseService();
  final PurchaseSupabaseService _purchaseService = PurchaseSupabaseService();
  final CotizacionesSupabaseService _cotizacionesService = CotizacionesSupabaseService();
  final SaleSupabaseService _saleService = SaleSupabaseService();

  late StoreConfig _config;
  late List<Category> _categories = [];
  late List<Product> _products = [];
  late List<InventoryMovement> _movements = [];
  late List<Sale> _sales = [];
  late List<Customer> _customers = [];
  late List<CustomerPayment> _customerPayments = [];
  late List<Supplier> _suppliers = [];
  late List<PurchaseInvoice> _purchases = [];
  late List<SupplierPayment> _supplierPayments = [];
  late List<CashClosure> _cashClosures = [];
  late List<UserProfile> _allUsers = [];
  late UserProfile _currentUser;
  bool _isAuthenticated = false;
  AppUser? _authenticatedUser;

  StoreConfig get config => _config;
  List<Category> get categories => _categories;
  List<Product> get products => _products;
  List<InventoryMovement> get movements => _movements;
  List<Sale> get sales => _sales;
  List<Customer> get customers => _customers;
  List<CustomerPayment> get customerPayments => _customerPayments;
  List<Supplier> get suppliers => _suppliers;
  List<PurchaseInvoice> get purchases => _purchases;
  List<SupplierPayment> get supplierPayments => _supplierPayments;
  List<CashClosure> get cashClosures => _cashClosures;
  List<UserProfile> get allUsers => _allUsers;
  UserProfile get currentUser => _currentUser;
  bool get isAuthenticated => _isAuthenticated;
  AppUser? get authenticatedUser => _authenticatedUser;

  // Initialize and load from SharedPreferences
  Future<void> loadFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    
    // 1. Config
    final configStr = prefs.getString('pos_config');
    if (configStr != null) {
      final loaded = StoreConfig.fromJson(jsonDecode(configStr));
      if (loaded.storeName.contains('Bodega & Abasto El Sol') || loaded.rif == 'J-30982716-4') {
        _config = loaded.copyWith(
          storeName: 'SOL POS',
          rif: 'J-00000000-0',
          address: 'Dirección Comercial Principal',
        );
        await prefs.setString('pos_config', jsonEncode(_config.toJson()));
      } else {
        _config = loaded;
      }
    } else {
      _config = initialConfig;
    }

    // 2. Auth Session & Users
    final storedUser = await _authService.getStoredSession();
    if (storedUser != null) {
      _authenticatedUser = storedUser;
      _currentUser = storedUser.toUserProfile();
      _isAuthenticated = true;
    } else {
      _isAuthenticated = false;
      _currentUser = UserProfile(id: '1', name: 'Admin', email: 'admin@pos.com', role: UserRole.administrador);
    }

    // Initialize all collections empty and wipe stale local mock cache
    _categories = [];
    _products = [];
    _movements = [];
    _sales = [];
    _customers = [];
    _customerPayments = [];
    _suppliers = [];
    _purchases = [];
    _supplierPayments = [];
    _cashClosures = [];
    _allUsers = [];

    await prefs.remove('pos_customer_payments');
    await prefs.remove('pos_customers');
    await prefs.remove('pos_products');
    await prefs.remove('pos_categories');
    await prefs.remove('pos_movements');
    await prefs.remove('pos_sales');
    await prefs.remove('pos_suppliers');
    await prefs.remove('pos_purchases');

    notifyListeners();
    _fetchBCVRateInBackground();
    _initDatabaseUsersInBackground();
    _initDatabaseInventoryInBackground();
    _initDatabaseCustomersAndSuppliersInBackground();
    _initDatabaseSalesInBackground();
  }

  Future<void> _initDatabaseUsersInBackground() async {
    try {
      final users = await _authService.fetchAllUsers();
      if (users.isNotEmpty) {
        _allUsers = users.map((u) => u.toUserProfile()).toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Nota: Consulta de usuarios en Supabase: $e');
    }
  }

  Future<void> _initDatabaseInventoryInBackground() async {
    try {
      final onlineCats = await _inventoryService.fetchCategories();
      _categories = onlineCats;
      await _saveCategories();

      final onlineProds = await _inventoryService.fetchProducts();
      _products = onlineProds;
      await _saveProducts();

      final onlineMovs = await _inventoryService.fetchMovements();
      _movements = onlineMovs;
      await _saveMovements();

      notifyListeners();
    } catch (e) {
      debugPrint('Nota al sincronizar inventario con Supabase: $e');
    }
  }

  Future<void> _initDatabaseCustomersAndSuppliersInBackground() async {
    try {
      // Sync Customers
      final onlineCustomers = await _customerService.fetchCustomers();
      _customers = onlineCustomers;
      await _saveCustomers();

      // Sync Customer Payments
      final onlinePayments = await _customerService.fetchCustomerPayments();
      _customerPayments = onlinePayments;
      await _saveCustomerPayments();

      // Sync Suppliers
      final onlineSuppliers = await _supplierService.fetchSuppliers();
      _suppliers = onlineSuppliers;
      await _saveSuppliers();

      // Sync Purchases
      final onlinePurchases = await _purchaseService.fetchPurchases();
      _purchases = onlinePurchases;
      await _savePurchases();

      _reconcileCustomerDebts();
      notifyListeners();
    } catch (e) {
      debugPrint('Nota al sincronizar clientes/proveedores con Supabase: $e');
    }
  }

  Future<void> _initDatabaseSalesInBackground() async {
    try {
      final onlineSales = await _saleService.fetchSales();
      _sales = onlineSales;
      _sales.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      await _saveSales();
      _reconcileCustomerDebts();
      notifyListeners();
    } catch (e) {
      debugPrint('Nota al sincronizar ventas con Supabase: $e');
    }
  }

  // ==========================================
  // REFRESH DATA ACTIONS (Consultar en vivo)
  // ==========================================
  bool _isRefreshing = false;
  bool get isRefreshing => _isRefreshing;

  Future<void> refreshAllData() async {
    _isRefreshing = true;
    notifyListeners();
    try {
      await Future.wait([
        _initDatabaseInventoryInBackground(),
        _initDatabaseCustomersAndSuppliersInBackground(),
        _initDatabaseSalesInBackground(),
        _fetchBCVRateInBackground(),
      ]);
    } catch (e) {
      debugPrint('Nota al refrescar datos globales: $e');
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> refreshInventory() async {
    _isRefreshing = true;
    notifyListeners();
    try {
      await _initDatabaseInventoryInBackground();
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> refreshCustomers() async {
    _isRefreshing = true;
    notifyListeners();
    try {
      await _initDatabaseCustomersAndSuppliersInBackground();
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> refreshSales() async {
    _isRefreshing = true;
    notifyListeners();
    try {
      await _initDatabaseSalesInBackground();
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  void _reconcileCustomerDebts() {
    bool changed = false;
    for (int i = 0; i < _customers.length; i++) {
      final c = _customers[i];
      // Find all active credit sales for this customer
      final custSales = _sales.where((s) {
        if (s.isVoided || !s.isCredit) return false;
        final matchId = s.customerId != null && s.customerId!.isNotEmpty && s.customerId == c.id;
        final matchRif = s.customerRif != null && s.customerRif!.isNotEmpty && s.customerRif!.toLowerCase() == c.cedulaRif.toLowerCase();
        return matchId || matchRif;
      }).toList();

      final totalCreditFromSales = custSales.fold<double>(0.0, (sum, s) {
        final credLines = s.payments.where((p) => p.method == PaymentMethodType.credito).toList();
        if (credLines.isNotEmpty) {
          return sum + credLines.fold(0.0, (acc, p) => acc + p.amountUSD);
        }
        return sum + (s.pendingCreditUSD > 0 ? s.pendingCreditUSD : s.totalUSD);
      });

      // Find all payments / abonos registered for this customer
      final custPayments = _customerPayments.where((p) => p.customerId == c.id).toList();
      final totalPaid = custPayments.fold<double>(0.0, (sum, p) => sum + p.amountUSD);

      final realDebt = (totalCreditFromSales - totalPaid).clamp(0.0, double.infinity);

      if (totalCreditFromSales > 0 && (c.currentDebtUSD - realDebt).abs() > 0.005) {
        _customers[i] = c.copyWith(currentDebtUSD: realDebt);
        _customerService.saveCustomer(_customers[i]);
        changed = true;
      }
    }
    if (changed) {
      _saveCustomers();
    }
  }

  Future<void> _fetchBCVRateInBackground() async {
    try {
      if (_authenticatedUser != null) {
        await registerExchangeRatesOnLogin(_authenticatedUser!);
      } else {
        final bcv = await ExchangeRateService.fetchBCVRate();
        double usdt = 0.0;
        try {
          usdt = await ExchangeRateService.fetchUSDTBestAvailableRate();
        } catch (_) {
          usdt = bcv * 1.15;
        }
        await _cotizacionesService.registerCotizacionOnLogin(
          bcvRate: bcv,
          usdtRate: usdt,
        );
        _config = _config.copyWith(
          exchangeRateVES: bcv,
          exchangeRateUSDT: usdt > 0 ? usdt : (bcv * 1.18),
        );
        await _saveConfig();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error al obtener y registrar las cotizaciones de inicio: $e');
    }
  }

  Future<void> _saveCategories() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_categories', jsonEncode(_categories.map((c) => c.toJson()).toList()));
  }

  Future<void> _saveProducts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_products', jsonEncode(_products.map((p) => p.toJson()).toList()));
  }

  Future<void> _saveMovements() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_movements', jsonEncode(_movements.map((m) => m.toJson()).toList()));
  }

  Future<void> _saveSales() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_sales', jsonEncode(_sales.map((s) => s.toJson()).toList()));
  }

  Future<void> _saveCustomers() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_customers', jsonEncode(_customers.map((c) => c.toJson()).toList()));
  }

  Future<void> _saveCustomerPayments() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_customer_payments', jsonEncode(_customerPayments.map((p) => p.toJson()).toList()));
  }

  Future<void> _saveSuppliers() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_suppliers', jsonEncode(_suppliers.map((s) => s.toJson()).toList()));
  }

  Future<void> _savePurchases() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_purchases', jsonEncode(_purchases.map((p) => p.toJson()).toList()));
  }

  Future<void> _saveSupplierPayments() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_supplier_payments', jsonEncode(_supplierPayments.map((p) => p.toJson()).toList()));
  }

  Future<void> _saveConfig() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_config', jsonEncode(_config.toJson()));
  }

  // Action: Save or Update Category (both local and Supabase)
  Future<void> saveCategory(Category category) async {
    final index = _categories.indexWhere(
      (c) => c.name.toLowerCase() == category.name.toLowerCase() || (c.id.isNotEmpty && c.id == category.id),
    );
    if (index != -1) {
      _categories[index] = category;
    } else {
      _categories.add(category);
    }
    await _saveCategories();
    notifyListeners();

    // Sync in background to Supabase
    try {
      final savedOnline = await _inventoryService.saveCategory(category);
      if (savedOnline != null) {
        final idx = _categories.indexWhere((c) => c.name.toLowerCase() == category.name.toLowerCase());
        if (idx != -1) {
          _categories[idx] = savedOnline;
          await _saveCategories();
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Nota al sincronizar categoría en Supabase: $e');
    }
  }

  // Action: Delete Category (both local and Supabase)
  Future<void> deleteCategory(Category category) async {
    final targetCatName = category.name.trim().toLowerCase();

    // 1. Remove category from category list
    _categories.removeWhere(
      (c) => (c.id.isNotEmpty && c.id == category.id) || c.name.trim().toLowerCase() == targetCatName,
    );
    await _saveCategories();

    // 2. Reassign all products belonging to this category to 'Sin Categoría'
    bool updatedAnyProduct = false;
    for (int i = 0; i < _products.length; i++) {
      if (_products[i].category.trim().toLowerCase() == targetCatName) {
        _products[i] = _products[i].copyWith(category: 'Sin Categoría', updatedAt: DateTime.now().toIso8601String());
        updatedAnyProduct = true;
        // Sync each updated product with Supabase (will set id_categoria = null)
        _syncProductToSupabase(_products[i], isEdit: true);
      }
    }

    if (updatedAnyProduct) {
      await _saveProducts();
    }

    notifyListeners();

    // 3. Sync deletion in background to Supabase
    try {
      await _inventoryService.deleteCategory(id: category.id, name: category.name);
    } catch (e) {
      debugPrint('Nota al eliminar categoría en Supabase: $e');
    }
  }

  // Action: Save or Update Product (both local and Supabase)
  void saveProduct(Product prodData, {bool isEdit = false}) {
    final now = DateTime.now().toIso8601String();
    
    if (isEdit) {
      // Find old stock to log movement if stock changed
      final oldIndex = _products.indexWhere((p) => p.id == prodData.id);
      if (oldIndex != -1) {
        final oldProd = _products[oldIndex];
        final stockDiff = prodData.totalUnitsStock - oldProd.totalUnitsStock;
        
        _products[oldIndex] = prodData.copyWith(updatedAt: now);
        
        if (stockDiff != 0) {
          final newMov = InventoryMovement(
            id: 'mov-${DateTime.now().millisecondsSinceEpoch}',
            productId: prodData.id,
            productName: prodData.name,
            type: stockDiff > 0 ? MovementType.entradaEmpaque : MovementType.retiroMerma,
            quantityUnits: stockDiff.abs(),
            reason: 'Ajuste por edición de producto (Stock anterior: ${oldProd.totalUnitsStock} -> Nuevo: ${prodData.totalUnitsStock})',
            userId: _currentUser.id,
            userName: _currentUser.name,
            timestamp: now,
            packageCount: prodData.packageCount,
            unitsPerPackage: prodData.unitsPerPackage,
            packageCostUSD: prodData.packageCostUSD,
            unitCostUSD: prodData.unitCostUSD,
            unitPriceUSD: prodData.unitPriceUSD,
            totalCostUSD: stockDiff.abs() * prodData.unitCostUSD,
            previousStock: oldProd.totalUnitsStock,
            newStock: prodData.totalUnitsStock,
          );
          _movements.insert(0, newMov);
          _saveMovements();
          _inventoryService.saveMovement(newMov);
        }
      }
    } else {
      // Create new
      _products.insert(0, prodData);
      
      // Record initial inventory entry with all detailed metrics
      final initialMov = InventoryMovement(
        id: 'mov-${DateTime.now().millisecondsSinceEpoch}',
        productId: prodData.id,
        productName: prodData.name,
        type: MovementType.entradaEmpaque,
        quantityUnits: prodData.totalUnitsStock,
        reason: 'Ingreso inicial: ${prodData.packageCount} empaques x ${prodData.unitsPerPackage} un.',
        userId: _currentUser.id,
        userName: _currentUser.name,
        timestamp: now,
        packageCount: prodData.packageCount,
        unitsPerPackage: prodData.unitsPerPackage,
        packageCostUSD: prodData.packageCostUSD,
        unitCostUSD: prodData.unitCostUSD,
        unitPriceUSD: prodData.unitPriceUSD,
        totalCostUSD: prodData.packageCount * prodData.packageCostUSD,
        previousStock: 0,
        newStock: prodData.totalUnitsStock,
      );
      _movements.insert(0, initialMov);
      _saveMovements();
      _inventoryService.saveMovement(initialMov);
    }
    
    _saveProducts();
    notifyListeners();

    // Sincronizar automáticamente con Supabase en segundo plano
    _syncProductToSupabase(prodData, isEdit: isEdit);
  }

  Future<void> _syncProductToSupabase(Product prodData, {bool isEdit = false}) async {
    try {
      int? categoryId;
      final catMatch = _categories.where((c) => c.name.toLowerCase() == prodData.category.toLowerCase()).toList();
      if (catMatch.isNotEmpty) {
        categoryId = int.tryParse(catMatch.first.id);
      }

      await _inventoryService.saveProduct(
        product: prodData,
        idCategoria: categoryId,
        isEdit: isEdit,
      );
    } catch (e) {
      debugPrint('Nota: Sincronización de producto en Supabase: $e');
    }
  }

  // Action: Stock Adjustment / Withdrawal
  void adjustStock(String productId, int quantityUnits, MovementType type, String reason) {
    final index = _products.indexWhere((p) => p.id == productId);
    if (index == -1) return;

    final product = _products[index];
    final now = DateTime.now().toIso8601String();
    final oldStock = product.totalUnitsStock;

    // Deduct stock (cannot go below 0)
    final newStock = (oldStock - quantityUnits).clamp(0, double.infinity).toInt();
    final unitsPerPkg = product.unitsPerPackage > 0 ? product.unitsPerPackage : 1;
    final newPkgCount = (newStock / unitsPerPkg).ceil();

    _products[index] = product.copyWith(
      totalUnitsStock: newStock,
      packageCount: newPkgCount,
      updatedAt: now,
    );
    _saveProducts();

    // Record movement with full cost and stock details
    final newMov = InventoryMovement(
      id: 'mov-${DateTime.now().millisecondsSinceEpoch}',
      productId: productId,
      productName: product.name,
      type: type,
      quantityUnits: quantityUnits,
      reason: reason.isNotEmpty ? reason : type.displayName,
      userId: _currentUser.id,
      userName: _currentUser.name,
      timestamp: now,
      unitCostUSD: product.unitCostUSD,
      unitPriceUSD: product.unitPriceUSD,
      totalCostUSD: quantityUnits * product.unitCostUSD,
      previousStock: oldStock,
      newStock: newStock,
    );
    _movements.insert(0, newMov);
    _saveMovements();
    _inventoryService.saveMovement(newMov);

    // Background sync updated stock to Supabase
    _syncProductToSupabase(_products[index], isEdit: true);

    notifyListeners();
  }

  // Action: Complete Sale in POS
  void completeSale(Sale newSale) {
    final now = DateTime.now().toIso8601String();
    
    // 1. Deduct stock from products and add sale audit movements
    for (final item in newSale.items) {
      int prevStock = 0;
      int nextStock = 0;
      final index = _products.indexWhere((p) => p.id == item.productId);
      if (index != -1) {
        final prod = _products[index];
        prevStock = prod.totalUnitsStock;
        nextStock = (prevStock - item.quantity).clamp(0, double.infinity).toInt();
        _products[index] = prod.copyWith(
          totalUnitsStock: nextStock,
          updatedAt: now,
        );
        _syncProductToSupabase(_products[index], isEdit: true);
      }

      final saleMov = InventoryMovement(
        id: 'mov-${DateTime.now().millisecondsSinceEpoch}-${item.productId}',
        productId: item.productId,
        productName: item.productName,
        type: MovementType.venta,
        quantityUnits: item.quantity,
        reason: 'Venta POS Factura ${newSale.invoiceNumber}',
        userId: _currentUser.id,
        userName: _currentUser.name,
        timestamp: now,
        unitPriceUSD: item.unitPriceUSD,
        totalCostUSD: item.subtotalUSD,
        previousStock: prevStock,
        newStock: nextStock,
      );
      _movements.insert(0, saleMov);
      _inventoryService.saveMovement(saleMov);
    }

    _sales.insert(0, newSale);

    // 2. If sale is credit, update customer's pending debt
    if (newSale.isCredit && (newSale.customerId != null || newSale.customerRif != null)) {
      final custIndex = _customers.indexWhere(
        (c) => (newSale.customerId != null && c.id.isNotEmpty && c.id == newSale.customerId) ||
               (newSale.customerRif != null && c.cedulaRif.toLowerCase() == newSale.customerRif!.toLowerCase()),
      );
      if (custIndex != -1) {
        final cust = _customers[custIndex];
        final creditAmt = newSale.pendingCreditUSD > 0
            ? newSale.pendingCreditUSD
            : newSale.payments
                .where((p) => p.method == PaymentMethodType.credito)
                .fold(0.0, (sum, p) => sum + p.amountUSD);
        final updatedDebt = cust.currentDebtUSD + creditAmt;
        _customers[custIndex] = cust.copyWith(currentDebtUSD: updatedDebt);
        _saveCustomers();
        // Sync customer debt to Supabase
        _customerService.saveCustomer(_customers[custIndex]);
      }
    }
    
    _saveProducts();
    _saveSales();
    _saveMovements();
    notifyListeners();

    // 3. Sync sale, details and payments to Supabase
    _syncSaleToSupabase(newSale);
  }

  Future<void> _syncSaleToSupabase(Sale sale) async {
    try {
      final saved = await _saleService.saveSale(sale);
      if (saved != null) {
        final index = _sales.indexWhere((s) => s.id == sale.id || s.invoiceNumber == sale.invoiceNumber);
        if (index != -1) {
          _sales[index] = saved;
          await _saveSales();
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Nota al sincronizar venta con Supabase: $e');
    }
  }

  // ==========================================
  // CUSTOMER ACTIONS (CxC)
  // ==========================================

  Future<void> saveCustomer(Customer customer) async {
    final index = _customers.indexWhere(
      (c) => (c.id.isNotEmpty && c.id == customer.id) || c.cedulaRif.toLowerCase() == customer.cedulaRif.toLowerCase(),
    );
    if (index != -1) {
      _customers[index] = customer;
    } else {
      _customers.insert(0, customer);
    }
    await _saveCustomers();
    notifyListeners();

    try {
      final saved = await _customerService.saveCustomer(customer);
      if (saved != null) {
        final idx = _customers.indexWhere((c) => c.cedulaRif.toLowerCase() == customer.cedulaRif.toLowerCase());
        if (idx != -1) {
          _customers[idx] = saved;
          await _saveCustomers();
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Nota al sincronizar cliente en Supabase: $e');
    }
  }

  Future<void> deleteCustomer(Customer customer) async {
    _customers.removeWhere(
      (c) => (c.id.isNotEmpty && c.id == customer.id) || c.cedulaRif.toLowerCase() == customer.cedulaRif.toLowerCase(),
    );
    await _saveCustomers();
    notifyListeners();

    try {
      await _customerService.deleteCustomer(id: customer.id, cedulaRif: customer.cedulaRif);
    } catch (e) {
      debugPrint('Nota al eliminar cliente en Supabase: $e');
    }
  }

  Future<void> recordCustomerPayment(CustomerPayment payment) async {
    _customerPayments.insert(0, payment);
    await _saveCustomerPayments();

    // Deduct debt from customer
    final custIndex = _customers.indexWhere((c) => c.id == payment.customerId);
    if (custIndex != -1) {
      final cust = _customers[custIndex];
      final newDebt = (cust.currentDebtUSD - payment.amountUSD).clamp(0.0, double.infinity);
      _customers[custIndex] = cust.copyWith(currentDebtUSD: newDebt);
      await _saveCustomers();
      _customerService.saveCustomer(_customers[custIndex]);
    }

    notifyListeners();

    // Sync to Supabase in background
    try {
      final saved = await _customerService.saveCustomerPayment(payment);
      if (saved != null && saved.id != payment.id) {
        final pIdx = _customerPayments.indexWhere((p) => p.id == payment.id);
        if (pIdx != -1) {
          _customerPayments[pIdx] = saved;
          await _saveCustomerPayments();
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Nota al sincronizar abono en Supabase: $e');
    }
  }

  // ==========================================
  // SUPPLIER ACTIONS (Proveedores)
  // ==========================================

  Future<void> saveSupplier(Supplier supplier) async {
    final index = _suppliers.indexWhere(
      (s) => (s.id.isNotEmpty && s.id == supplier.id) || s.rif.toLowerCase() == supplier.rif.toLowerCase(),
    );
    if (index != -1) {
      _suppliers[index] = supplier;
    } else {
      _suppliers.insert(0, supplier);
    }
    await _saveSuppliers();
    notifyListeners();

    try {
      final saved = await _supplierService.saveSupplier(supplier);
      if (saved != null) {
        final idx = _suppliers.indexWhere((s) => s.rif.toLowerCase() == supplier.rif.toLowerCase());
        if (idx != -1) {
          _suppliers[idx] = saved;
          await _saveSuppliers();
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Nota al sincronizar proveedor en Supabase: $e');
    }
  }

  Future<void> deleteSupplier(Supplier supplier) async {
    _suppliers.removeWhere(
      (s) => (s.id.isNotEmpty && s.id == supplier.id) || s.rif.toLowerCase() == supplier.rif.toLowerCase(),
    );
    await _saveSuppliers();
    notifyListeners();

    try {
      await _supplierService.deleteSupplier(id: supplier.id, rif: supplier.rif);
    } catch (e) {
      debugPrint('Nota al eliminar proveedor en Supabase: $e');
    }
  }

  // ==========================================
  // PURCHASE & INVENTORY RECEIVING ACTIONS (CxP)
  // ==========================================

  Future<void> savePurchaseInvoice(PurchaseInvoice invoice) async {
    final now = DateTime.now().toIso8601String();
    _purchases.insert(0, invoice);
    await _savePurchases();

    // Automatically increase inventory stock and log audit trail
    for (final item in invoice.items) {
      final prodIndex = _products.indexWhere((p) => p.id == item.productId || p.name.toLowerCase() == item.productName.toLowerCase());
      if (prodIndex != -1) {
        final prod = _products[prodIndex];
        final oldStock = prod.totalUnitsStock;
        final nextStock = oldStock + item.totalUnits;

        _products[prodIndex] = prod.copyWith(
          packageCount: prod.packageCount + item.packageCount,
          unitsPerPackage: item.unitsPerPackage > 0 ? item.unitsPerPackage : prod.unitsPerPackage,
          packageCostUSD: item.packageCostUSD > 0 ? item.packageCostUSD : prod.packageCostUSD,
          totalUnitsStock: nextStock,
          unitPriceUSD: item.unitPriceUSD > 0 ? item.unitPriceUSD : prod.unitPriceUSD,
          updatedAt: now,
        );

        final mov = InventoryMovement(
          id: 'mov-${DateTime.now().millisecondsSinceEpoch}-${item.productId}',
          productId: prod.id,
          productName: prod.name,
          type: MovementType.entradaEmpaque,
          quantityUnits: item.totalUnits,
          reason: 'Recepción Compra Factura ${invoice.invoiceNumber} (Proveedor: ${invoice.supplierName})',
          userId: _currentUser.id,
          userName: _currentUser.name,
          timestamp: now,
          packageCount: item.packageCount,
          unitsPerPackage: item.unitsPerPackage,
          packageCostUSD: item.packageCostUSD,
          unitCostUSD: item.unitCostUSD,
          unitPriceUSD: item.unitPriceUSD > 0 ? item.unitPriceUSD : prod.unitPriceUSD,
          totalCostUSD: item.subtotalUSD,
          previousStock: oldStock,
          newStock: nextStock,
        );
        _movements.insert(0, mov);
        _inventoryService.saveMovement(mov);
        _syncProductToSupabase(_products[prodIndex], isEdit: true);
      } else {
        // Product is new, add as new product
        final newProd = Product(
          id: item.productId.isNotEmpty ? item.productId : 'prod-${DateTime.now().millisecondsSinceEpoch}',
          code: 'GEN-${1000 + _products.length}',
          name: item.productName,
          category: 'Víveres',
          packageCount: item.packageCount,
          unitsPerPackage: item.unitsPerPackage,
          packageCostUSD: item.packageCostUSD,
          totalUnitsStock: item.totalUnits,
          unitPriceUSD: item.unitPriceUSD > 0 ? item.unitPriceUSD : (item.unitCostUSD * 1.30),
          vatPercentage: 16.0,
          minStockAlert: 5,
          createdAt: now,
          updatedAt: now,
        );
        _products.insert(0, newProd);

        final mov = InventoryMovement(
          id: 'mov-${DateTime.now().millisecondsSinceEpoch}-${newProd.id}',
          productId: newProd.id,
          productName: newProd.name,
          type: MovementType.entradaEmpaque,
          quantityUnits: item.totalUnits,
          reason: 'Ingreso inicial por Compra Factura ${invoice.invoiceNumber} (Proveedor: ${invoice.supplierName})',
          userId: _currentUser.id,
          userName: _currentUser.name,
          timestamp: now,
          packageCount: item.packageCount,
          unitsPerPackage: item.unitsPerPackage,
          packageCostUSD: item.packageCostUSD,
          unitCostUSD: item.unitCostUSD,
          unitPriceUSD: newProd.unitPriceUSD,
          totalCostUSD: item.subtotalUSD,
          previousStock: 0,
          newStock: item.totalUnits,
        );
        _movements.insert(0, mov);
        _inventoryService.saveMovement(mov);
        _syncProductToSupabase(newProd, isEdit: false);
      }
    }

    await _saveProducts();
    await _saveMovements();
    notifyListeners();

    // Sync to Supabase in background
    try {
      await _purchaseService.savePurchase(invoice);
    } catch (e) {
      debugPrint('Nota al sincronizar factura de compra en Supabase: $e');
    }
  }

  Future<void> recordSupplierPayment(SupplierPayment payment) async {
    _supplierPayments.insert(0, payment);
    await _saveSupplierPayments();

    // Deduct pending amount from purchase invoice
    final purchIndex = _purchases.indexWhere((p) => p.id == payment.purchaseId);
    if (purchIndex != -1) {
      final purch = _purchases[purchIndex];
      final newPaid = purch.paidAmountUSD + payment.amountUSD;
      final newPending = (purch.totalUSD - newPaid).clamp(0.0, double.infinity);
      final newStatus = newPending <= 0.01 ? 'pagada' : 'pendiente_pago';

      _purchases[purchIndex] = purch.copyWith(
        paidAmountUSD: newPaid,
        pendingAmountUSD: newPending,
        status: newStatus,
      );
      await _savePurchases();
    }

    notifyListeners();
  }

  Future<void> _saveCashClosures() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_cashClosures.map((c) => c.toJson()).toList());
    await prefs.setString('pos_cash_closures', encoded);
  }

  Future<void> saveCashClosure(CashClosure closure) async {
    _cashClosures.insert(0, closure);
    await _saveCashClosures();
    notifyListeners();
  }

  // Action: Void Sale (Anular Venta)
  void voidSale(String saleId, String voidReason) {
    final saleIndex = _sales.indexWhere((s) => s.id == saleId);
    if (saleIndex == -1 || _sales[saleIndex].isVoided) return;

    final saleToVoid = _sales[saleIndex];
    final now = DateTime.now().toIso8601String();

    // 1. Restore stock and log audit movements
    for (final item in saleToVoid.items) {
      int prevStock = 0;
      int nextStock = 0;
      final prodIndex = _products.indexWhere((p) => p.id == item.productId);
      if (prodIndex != -1) {
        final prod = _products[prodIndex];
        prevStock = prod.totalUnitsStock;
        nextStock = prevStock + item.quantity;
        _products[prodIndex] = prod.copyWith(
          totalUnitsStock: nextStock,
          updatedAt: now,
        );
        _syncProductToSupabase(_products[prodIndex], isEdit: true);
      }

      final voidMov = InventoryMovement(
        id: 'mov-${DateTime.now().millisecondsSinceEpoch}-void-${item.productId}',
        productId: item.productId,
        productName: item.productName,
        type: MovementType.anulacionVenta,
        quantityUnits: item.quantity,
        reason: 'Devolución por anulación de Factura ${saleToVoid.invoiceNumber}. Motivo: $voidReason',
        userId: _currentUser.id,
        userName: _currentUser.name,
        timestamp: now,
        unitPriceUSD: item.unitPriceUSD,
        totalCostUSD: item.subtotalUSD,
        previousStock: prevStock,
        newStock: nextStock,
      );
      _movements.insert(0, voidMov);
      _inventoryService.saveMovement(voidMov);
    }

    // 2. If it was a credit sale, deduct pending debt from customer
    if (saleToVoid.isCredit && saleToVoid.customerId != null) {
      final custIndex = _customers.indexWhere((c) => c.id == saleToVoid.customerId);
      if (custIndex != -1) {
        final cust = _customers[custIndex];
        final updatedDebt = (cust.currentDebtUSD - saleToVoid.pendingCreditUSD).clamp(0.0, double.infinity);
        _customers[custIndex] = cust.copyWith(currentDebtUSD: updatedDebt);
        _saveCustomers();
        _customerService.saveCustomer(_customers[custIndex]);
      }
    }

    // 3. Update sale to voided state
    _sales[saleIndex] = saleToVoid.copyWith(
      isVoided: true,
      voidedAt: now,
      voidedBy: _currentUser.id,
      voidReason: voidReason,
    );

    _saveProducts();
    _saveSales();
    _saveMovements();
    notifyListeners();

    // 4. Sync void state to Supabase
    _saleService.voidSaleInSupabase(saleId: saleId, voidReason: voidReason);
  }

  // Action: Update Config
  void updateConfig(StoreConfig newConfig) {
    _config = newConfig;
    _saveConfig();
    notifyListeners();
  }

  // Action: Switch active cashier/user
  void switchUser(UserProfile user) {
    _currentUser = user;
    notifyListeners();
  }

  // Action: Set Authenticated User & Register Rates in public.cotizaciones
  void setAuthenticatedUser(AppUser user) {
    _authenticatedUser = user;
    _currentUser = user.toUserProfile();
    _isAuthenticated = true;
    notifyListeners();
    registerExchangeRatesOnLogin(user);
  }

  /// Register current exchange rates in public.cotizaciones on login
  Future<void> registerExchangeRatesOnLogin(AppUser user) async {
    try {
      double bcvRate = _config.exchangeRateVES;
      double usdtRate = 0.0;

      try {
        bcvRate = await ExchangeRateService.fetchBCVRate();
      } catch (e) {
        debugPrint('Nota al consultar tasa BCV para cotización: $e');
      }

      try {
        usdtRate = await ExchangeRateService.fetchUSDTBestAvailableRate();
      } catch (e) {
        debugPrint('Nota al consultar tasa USDT para cotización: $e');
      }

      if (usdtRate == 0.0) {
        usdtRate = bcvRate * 1.15; // fallback ratio if offline
      }

      final record = await _cotizacionesService.registerCotizacionOnLogin(
        bcvRate: bcvRate,
        usdtRate: usdtRate,
        userId: user.idUsuario.toString(),
      );

      final activeRate = record?.precioBCV ?? bcvRate;
      final activeUSDT = record?.precioUSDT ?? usdtRate;
      _config = _config.copyWith(
        exchangeRateVES: activeRate,
        exchangeRateUSDT: activeUSDT > 0 ? activeUSDT : (activeRate * 1.18),
      );
      await _saveConfig();
      notifyListeners();
    } catch (e) {
      debugPrint('Error en registro de cotización al iniciar sesión: $e');
    }
  }

  // Action: Logout
  Future<void> logout() async {
    await _authService.clearSession();
    _authenticatedUser = null;
    _isAuthenticated = false;
    notifyListeners();
  }

  // Action: Refresh Users List from database
  Future<void> refreshUsersList() async {
    try {
      final dbUsers = await _authService.fetchAllUsers();
      if (dbUsers.isNotEmpty) {
        _allUsers = dbUsers.map((u) => u.toUserProfile()).toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error al refrescar usuarios desde BD: $e');
    }
  }
}

// InheritedWidget to provide AppState down the widget tree
class AppStateProvider extends InheritedNotifier<AppState> {
  const AppStateProvider({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final AppStateProvider? result = context.dependOnInheritedWidgetOfExactType<AppStateProvider>();
    assert(result != null, 'No AppStateProvider found in context');
    return result!.notifier!;
  }
}
