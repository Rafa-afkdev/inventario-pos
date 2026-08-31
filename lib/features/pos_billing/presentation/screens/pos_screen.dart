import 'package:flutter/material.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/calculations.dart';
import '../../../inventory/domain/entities/product.dart';
import '../../../customers/domain/entities/customer.dart';
import '../../../customers/presentation/widgets/add_customer_modal.dart';
import '../../../cash_register/presentation/widgets/cash_closure_modal.dart';
import '../../../cash_register/presentation/widgets/cash_closure_history_modal.dart';
import '../../domain/entities/cart_item.dart';
import '../widgets/payment_modal.dart';

class POSScreen extends StatefulWidget {
  const POSScreen({super.key});

  @override
  State<POSScreen> createState() => _POSScreenState();
}

class _POSScreenState extends State<POSScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchTerm = '';
  String _selectedCategory = 'TODAS';
  bool _isGridView = true;
  final List<CartItem> _cart = [];
  Customer? _selectedCustomer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showCustomerPicker(BuildContext context, AppState state) {
    showDialog(
      context: context,
      builder: (context) {
        String filter = '';
        return StatefulBuilder(
          builder: (context, setPickerState) {
            final list = state.customers.where((c) {
              if (filter.isEmpty) return true;
              return c.name.toLowerCase().contains(filter) ||
                  c.cedulaRif.toLowerCase().contains(filter);
            }).toList();

            return Dialog(
              backgroundColor: AppTheme.surfaceDark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppTheme.borderDark),
              ),
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: 500,
                  maxHeight: MediaQuery.of(context).size.height * 0.85,
                ),
                padding: EdgeInsets.all(MediaQuery.of(context).size.width < 700 ? 14 : 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Seleccionar Cliente para Venta', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                        IconButton(icon: const Icon(Icons.close, color: AppTheme.textMuted), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Buscar por nombre o cédula/RIF...',
                        prefixIcon: Icon(Icons.search, size: 20),
                        isDense: true,
                      ),
                      onChanged: (val) => setPickerState(() => filter = val.trim().toLowerCase()),
                    ),
                    const SizedBox(height: 12),
                    // Option: Consumidor Final
                    ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      tileColor: _selectedCustomer == null ? AppTheme.primaryBlue.withValues(alpha: 0.15) : AppTheme.surfaceDark,
                      leading: const Icon(Icons.person_outline, color: AppTheme.primaryBlue),
                      title: const Text('Consumidor Final (Venta Rápida)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: const Text('Sin crédito ni cuenta corriente', style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                      onTap: () {
                        setState(() => _selectedCustomer = null);
                        Navigator.pop(context);
                      },
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 250),
                      child: list.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text('No hay clientes coincidentes', style: TextStyle(color: AppTheme.textMuted)),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: list.length,
                              separatorBuilder: (_, __) => const Divider(color: AppTheme.borderDark, height: 1),
                              itemBuilder: (context, idx) {
                                final c = list[idx];
                                final isSel = _selectedCustomer?.id == c.id;
                                return ListTile(
                                  dense: true,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  tileColor: isSel ? AppTheme.primaryBlue.withValues(alpha: 0.2) : null,
                                  leading: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: c.hasDebt ? AppTheme.accentRed.withValues(alpha: 0.2) : AppTheme.primaryBlue.withValues(alpha: 0.2),
                                    child: Text(
                                      c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  title: Text(c.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                  subtitle: Text(
                                     c.creditLimitUSD > 0
                                         ? '${c.cedulaRif} • Crédito disp: ${CurrencyFormatter.formatUSD(c.availableCreditUSD)}'
                                         : c.cedulaRif,
                                     style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                   ),
                                  trailing: c.hasDebt
                                      ? Text(
                                          'Debe: ${CurrencyFormatter.formatUSD(c.currentDebtUSD)}',
                                          style: const TextStyle(color: AppTheme.accentRed, fontSize: 11, fontWeight: FontWeight.bold),
                                        )
                                      : null,
                                  onTap: () {
                                    setState(() => _selectedCustomer = c);
                                    Navigator.pop(context);
                                  },
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            showDialog(
                              context: context,
                              builder: (context) => AddCustomerModal(
                                onSave: (newCust) {
                                  state.saveCustomer(newCust);
                                  setState(() => _selectedCustomer = newCust);
                                },
                              ),
                            );
                          },
                          icon: const Icon(Icons.person_add_alt_1, size: 16),
                          label: const Text('Nuevo Cliente'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Cart operations
  void _addToCart(Product product, {int customQuantity = 1}) {
    if (product.totalUnitsStock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('El producto ${product.name} no tiene stock disponible.'), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    if (customQuantity <= 0) return;

    final index = _cart.indexWhere((item) => item.product.id == product.id);
    final rate = AppStateProvider.of(context).config.exchangeRateVES;

    final currentQty = index != -1 ? _cart[index].quantity : 0;
    final newQty = currentQty + customQuantity;

    if (newQty > product.totalUnitsStock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No hay suficiente stock. Disponible: ${product.totalUnitsStock} un. (Tienes $currentQty en carrito)'),
          backgroundColor: AppTheme.accentAmber,
        ),
      );
      return;
    }

    setState(() {
      if (index != -1) {
        _cart[index] = _cart[index].copyWith(
          quantity: newQty,
          subtotalUSD: newQty * product.unitPriceUSD,
          subtotalVES: Calculations.usdToVes(newQty * product.unitPriceUSD, rate),
        );
      } else {
        _cart.add(
          CartItem(
            product: product,
            quantity: newQty,
            subtotalUSD: newQty * product.unitPriceUSD,
            subtotalVES: Calculations.usdToVes(newQty * product.unitPriceUSD, rate),
          ),
        );
      }
    });
  }

  void _setExactQuantity(String productId, int newQty) {
    final index = _cart.indexWhere((item) => item.product.id == productId);
    if (index == -1) return;

    final item = _cart[index];
    final rate = AppStateProvider.of(context).config.exchangeRateVES;

    if (newQty > item.product.totalUnitsStock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stock máximo disponible: ${item.product.totalUnitsStock} unidades.'),
          backgroundColor: AppTheme.accentAmber,
        ),
      );
      return;
    }

    setState(() {
      if (newQty <= 0) {
        _cart.removeAt(index);
      } else {
        _cart[index] = item.copyWith(
          quantity: newQty,
          subtotalUSD: newQty * item.product.unitPriceUSD,
          subtotalVES: Calculations.usdToVes(newQty * item.product.unitPriceUSD, rate),
        );
      }
    });
  }

  void _showQuantityDialog(Product product) {
    if (product.totalUnitsStock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('El producto ${product.name} no tiene stock disponible.'), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    final qtyController = TextEditingController(text: '1');
    final existingIndex = _cart.indexWhere((item) => item.product.id == product.id);
    final currentCartQty = existingIndex != -1 ? _cart[existingIndex].quantity : 0;
    final maxAvailable = product.totalUnitsStock - currentCartQty;

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.borderDark),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.dialpad, color: AppTheme.primaryBlue, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Precio: ${CurrencyFormatter.formatUSD(product.unitPriceUSD)} c/u',
                    style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.primaryDark,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  const Icon(Icons.inventory_2_outlined, size: 14, color: AppTheme.textMuted),
                  const SizedBox(width: 6),
                  Text(
                    'Stock total: ${product.totalUnitsStock} un.${currentCartQty > 0 ? ' ($currentCartQty en carrito)' : ''}',
                    style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: qtyController,
              autofocus: true,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Escriba la cantidad a agregar',
                hintText: 'Ej. 10',
                prefixIcon: Icon(Icons.add_shopping_cart, color: AppTheme.primaryBlue),
              ),
              onSubmitted: (val) {
                final qty = int.tryParse(val) ?? 0;
                if (qty > 0) {
                  Navigator.pop(dialogCtx);
                  _addToCart(product, customQuantity: qty);
                }
              },
            ),
            const SizedBox(height: 12),
            // Quick preset chips (+5, +10, +20, +50, Todo)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final q in [5, 10, 20, 50])
                  ActionChip(
                    label: Text('+$q', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    backgroundColor: AppTheme.primaryDark,
                    onPressed: () {
                      final current = int.tryParse(qtyController.text) ?? 0;
                      qtyController.text = (current + q).toString();
                    },
                  ),
                if (maxAvailable > 0)
                  ActionChip(
                    label: const Text('Todo el Stock', style: TextStyle(fontSize: 11, color: AppTheme.accentGreen, fontWeight: FontWeight.bold)),
                    backgroundColor: AppTheme.accentGreen.withValues(alpha: 0.15),
                    onPressed: () {
                      qtyController.text = maxAvailable.toString();
                    },
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancelar', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final qty = int.tryParse(qtyController.text.trim()) ?? 0;
              if (qty <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Por favor ingrese una cantidad válida mayor a 0.'), backgroundColor: AppTheme.accentAmber),
                );
                return;
              }
              Navigator.pop(dialogCtx);
              _addToCart(product, customQuantity: qty);
            },
            icon: const Icon(Icons.check, size: 16),
            label: const Text('Agregar'),
          ),
        ],
      ),
    );
  }

  void _showEditCartQuantityDialog(CartItem item) {
    final qtyController = TextEditingController(text: item.quantity.toString());

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.borderDark),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.edit_note, color: AppTheme.primaryBlue, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.product.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Text(
                    'Modificar cantidad en carrito',
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Stock máximo disponible: ${item.product.totalUnitsStock} unidades',
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: qtyController,
              autofocus: true,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Escriba la nueva cantidad',
                hintText: 'Ej. 25',
                prefixIcon: Icon(Icons.dialpad, color: AppTheme.primaryBlue),
              ),
              onSubmitted: (val) {
                final newQty = int.tryParse(val) ?? 0;
                Navigator.pop(dialogCtx);
                _setExactQuantity(item.product.id, newQty);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancelar', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            onPressed: () {
              final newQty = int.tryParse(qtyController.text.trim()) ?? 0;
              Navigator.pop(dialogCtx);
              _setExactQuantity(item.product.id, newQty);
            },
            child: const Text('Guardar Cantidad'),
          ),
        ],
      ),
    );
  }

  void _updateQuantity(String productId, int delta) {
    final index = _cart.indexWhere((item) => item.product.id == productId);
    if (index == -1) return;

    final item = _cart[index];
    final newQty = item.quantity + delta;
    final rate = AppStateProvider.of(context).config.exchangeRateVES;

    if (newQty > item.product.totalUnitsStock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stock máximo disponible: ${item.product.totalUnitsStock} unidades.'), backgroundColor: AppTheme.accentAmber),
      );
      return;
    }

    setState(() {
      if (newQty <= 0) {
        _cart.removeAt(index);
      } else {
        _cart[index] = item.copyWith(
          quantity: newQty,
          subtotalUSD: newQty * item.product.unitPriceUSD,
          subtotalVES: Calculations.usdToVes(newQty * item.product.unitPriceUSD, rate),
        );
      }
    });
  }

  void _removeFromCart(String productId) {
    setState(() {
      _cart.removeWhere((item) => item.product.id == productId);
    });
  }

  void _clearCart() {
    setState(() {
      _cart.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    final categorySet = <String>{
      'TODAS',
      ...state.categories.map((c) => c.name),
    };
    if (state.products.any((p) => p.category == 'Sin Categoría' || p.category.isEmpty)) {
      categorySet.add('Sin Categoría');
    }
    final categories = categorySet.toList();

    if (!categories.contains(_selectedCategory)) {
      _selectedCategory = 'TODAS';
    }

    // Filter products
    final filteredProducts = state.products.where((p) {
      final matchesSearch = p.name.toLowerCase().contains(_searchTerm.toLowerCase()) ||
          p.code.toLowerCase().contains(_searchTerm.toLowerCase());
      final matchesCategory = _selectedCategory == 'TODAS' || p.category == _selectedCategory;
      return matchesSearch && matchesCategory;
    }).toList();

    // Totals
    final bcvRate = state.config.exchangeRateVES;
    final usdtRate = state.config.exchangeRateUSDT > 0 ? state.config.exchangeRateUSDT : (bcvRate * 1.18);
    final totalUSD = _cart.fold<double>(0.0, (acc, item) => acc + item.subtotalUSD);
    final totalVES = Calculations.usdToVes(totalUSD, bcvRate);
    final totalUSDT = usdtRate > 0 ? (totalVES / usdtRate) : totalUSD;

    Widget buildCatalogGrid() {
      return Column(
        children: [
          // Search box & Actions Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                    decoration: InputDecoration(
                      hintText: MediaQuery.of(context).size.width < 500 ? 'Buscar producto...' : 'Escanear código o buscar producto...',
                      prefixIcon: const Icon(Icons.qr_code_scanner, size: 22),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      isDense: false,
                    ),
                    onChanged: (val) {
                      setState(() => _searchTerm = val);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                // View Mode Toggle
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceDark,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.borderDark),
                  ),
                  child: MediaQuery.of(context).size.width < 700
                      ? IconButton(
                          icon: Icon(
                            _isGridView ? Icons.format_list_bulleted : Icons.grid_view,
                            size: 20,
                            color: AppTheme.primaryBlue,
                          ),
                          tooltip: _isGridView ? 'Ver Lista' : 'Ver Cuadrícula',
                          onPressed: () => setState(() => _isGridView = !_isGridView),
                        )
                      : Row(
                          children: [
                            IconButton(
                              icon: Icon(
                                Icons.grid_view,
                                size: 20,
                                color: _isGridView ? AppTheme.primaryBlue : AppTheme.textMuted,
                              ),
                              tooltip: 'Vista Cuadrícula',
                              onPressed: () => setState(() => _isGridView = true),
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.format_list_bulleted,
                                size: 20,
                                color: !_isGridView ? AppTheme.primaryBlue : AppTheme.textMuted,
                              ),
                              tooltip: 'Vista Lista Densa',
                              onPressed: () => setState(() => _isGridView = false),
                            ),
                          ],
                        ),
                ),
                const SizedBox(width: 8),
                // Botón de Actualizar Catálogo
                IconButton(
                  onPressed: () async {
                    await state.refreshInventory();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Catálogo de productos y precios actualizados'),
                          backgroundColor: AppTheme.accentGreen,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.refresh, size: 20, color: AppTheme.accentGreen),
                  tooltip: 'Actualizar Catálogo desde Supabase',
                ),
                const SizedBox(width: 4),
                // Arqueo de Caja Button
                if (MediaQuery.of(context).size.width < 700)
                  IconButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => const CashClosureModal(),
                      );
                    },
                    icon: const Icon(Icons.point_of_sale, size: 22, color: AppTheme.primaryBlue),
                    tooltip: 'Arqueo de Caja',
                  )
                else
                  ElevatedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => const CashClosureModal(),
                      );
                    },
                    icon: const Icon(Icons.point_of_sale, size: 18),
                    label: const Text('Arqueo Caja', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.2),
                      foregroundColor: AppTheme.primaryBlue,
                      side: const BorderSide(color: AppTheme.primaryBlue),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                  ),
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.history, size: 22, color: AppTheme.textMuted),
                  tooltip: 'Historial de Cierres de Caja',
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => const CashClosureHistoryModal(),
                    );
                  },
                ),
              ],
            ),
          ),

          // Categories list
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              itemBuilder: (context, index) {
                final cat = categories[index];
                final isSelected = cat == _selectedCategory;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      cat,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? Colors.white : AppTheme.textMuted,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    selected: isSelected,
                    selectedColor: AppTheme.primaryBlue,
                    backgroundColor: AppTheme.surfaceDark,
                    onSelected: (val) {
                      setState(() => _selectedCategory = cat);
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),

          // Product List / Grid
          Expanded(
            child: filteredProducts.isEmpty
                ? const Center(
                    child: Text('No hay productos disponibles', style: TextStyle(color: AppTheme.textMuted, fontSize: 15)),
                  )
                : _isGridView
                    ? GridView.builder(
                        padding: const EdgeInsets.all(14),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isDesktop ? 4 : 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: isDesktop ? 1.30 : 1.20,
                        ),
                        itemCount: filteredProducts.length,
                        itemBuilder: (context, index) {
                          final p = filteredProducts[index];
                          final isOut = p.totalUnitsStock <= 0;
                          final isLow = !isOut && p.totalUnitsStock <= p.minStockAlert;
                          final bcvRate = state.config.exchangeRateVES;
                          final usdtRate = state.config.exchangeRateUSDT > 0 ? state.config.exchangeRateUSDT : (bcvRate * 1.18);
                          final priceVES = p.priceInVES(bcvRate);
                          final priceUSDT = p.priceInUSDT(exchangeRateVES: bcvRate, exchangeRateUSDT: usdtRate);

                          return Card(
                            color: isOut ? AppTheme.surfaceDark.withValues(alpha: 0.5) : AppTheme.surfaceDark,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                color: isLow ? AppTheme.accentAmber.withValues(alpha: 0.4) : AppTheme.borderDark,
                                width: 1,
                              ),
                            ),
                            child: InkWell(
                              onTap: isOut ? null : () => _addToCart(p),
                              borderRadius: BorderRadius.circular(10),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    // Top row: Category & Stock
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            p.category.isNotEmpty ? p.category : 'General',
                                            style: const TextStyle(color: AppTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: isOut
                                                ? AppTheme.accentRed.withValues(alpha: 0.15)
                                                : (isLow ? AppTheme.accentAmber.withValues(alpha: 0.15) : AppTheme.accentGreen.withValues(alpha: 0.15)),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            isOut ? 'AGOTADO' : '${p.totalUnitsStock} un.',
                                            style: TextStyle(
                                              color: isOut
                                                  ? AppTheme.accentRed
                                                  : (isLow ? AppTheme.accentAmber : AppTheme.accentGreen),
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    // Middle: Product name
                                    Text(
                                      p.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, height: 1.2),
                                    ),
                                    // Bottom: Price & Quick Buttons
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    CurrencyFormatter.formatUSD(p.unitPriceUSD),
                                                    style: const TextStyle(
                                                      color: AppTheme.primaryBlue,
                                                      fontSize: 15,
                                                      fontWeight: FontWeight.w900,
                                                      fontFamily: 'monospace',
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                                                    decoration: BoxDecoration(
                                                      color: AppTheme.accentGreen.withValues(alpha: 0.15),
                                                      borderRadius: BorderRadius.circular(3),
                                                      border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.3)),
                                                    ),
                                                    child: Text(
                                                      '${priceUSDT.toStringAsFixed(2)} USDT',
                                                      style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: AppTheme.accentGreen, fontFamily: 'monospace'),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                CurrencyFormatter.formatVES(priceVES),
                                                style: const TextStyle(
                                                  color: AppTheme.textMuted,
                                                  fontSize: 10.5,
                                                  fontFamily: 'monospace',
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (!isOut)
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              InkWell(
                                                onTap: () => _showQuantityDialog(p),
                                                borderRadius: BorderRadius.circular(6),
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.surfaceDark,
                                                    borderRadius: BorderRadius.circular(6),
                                                    border: Border.all(color: AppTheme.borderDark),
                                                  ),
                                                  child: const Text('Qty', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
                                                ),
                                              ),
                                              const SizedBox(width: 5),
                                              Container(
                                                padding: const EdgeInsets.all(5),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.primaryBlue,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: const Icon(Icons.add, size: 15, color: Colors.white),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      )
                    : Column(
                        children: [
                          // Table Header for Desktop List View
                          if (isDesktop)
                            Container(
                              margin: const EdgeInsets.only(left: 14, right: 14, top: 6, bottom: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceDark,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppTheme.borderDark),
                              ),
                              child: const Row(
                                children: [
                                  SizedBox(width: 44),
                                  Expanded(flex: 4, child: Text('PRODUCTO / CÓDIGO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: AppTheme.textMuted))),
                                  Expanded(flex: 2, child: Text('CATEGORÍA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: AppTheme.textMuted))),
                                  Expanded(flex: 2, child: Text('DISPONIBLE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: AppTheme.textMuted))),
                                  Expanded(flex: 3, child: Text('PRECIO (\$ / USDT / Bs)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: AppTheme.textMuted))),
                                  SizedBox(width: 140, child: Text('ACCIONES', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: AppTheme.textMuted))),
                                ],
                              ),
                            ),
                          Expanded(
                            child: ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              itemCount: filteredProducts.length,
                              itemBuilder: (context, index) {
                                final p = filteredProducts[index];
                                final isOut = p.totalUnitsStock <= 0;
                                final isLowStock = !isOut && p.totalUnitsStock <= p.minStockAlert;
                                final bcvRate = state.config.exchangeRateVES;
                                final usdtRate = state.config.exchangeRateUSDT > 0 ? state.config.exchangeRateUSDT : (bcvRate * 1.18);
                                final priceVES = p.priceInVES(bcvRate);
                                final priceUSDT = p.priceInUSDT(exchangeRateVES: bcvRate, exchangeRateUSDT: usdtRate);

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  color: isOut ? AppTheme.surfaceDark.withValues(alpha: 0.4) : AppTheme.surfaceDark,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    side: BorderSide(
                                      color: isLowStock ? AppTheme.accentAmber.withValues(alpha: 0.3) : AppTheme.borderDark,
                                      width: 1,
                                    ),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: isOut ? null : () => _addToCart(p),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      child: isDesktop
                                          ? Row(
                                              children: [
                                                // 1. Icon
                                                CircleAvatar(
                                                  radius: 18,
                                                  backgroundColor: isOut
                                                      ? AppTheme.accentRed.withValues(alpha: 0.15)
                                                      : (isLowStock ? AppTheme.accentAmber.withValues(alpha: 0.15) : AppTheme.primaryBlue.withValues(alpha: 0.15)),
                                                  child: Icon(
                                                    isOut
                                                        ? Icons.remove_shopping_cart_outlined
                                                        : (isLowStock ? Icons.warning_amber_rounded : Icons.inventory_2_outlined),
                                                    size: 18,
                                                    color: isOut
                                                        ? AppTheme.accentRed
                                                        : (isLowStock ? AppTheme.accentAmber : AppTheme.primaryBlue),
                                                  ),
                                                ),
                                                const SizedBox(width: 12),

                                                // 2. Product Name & Code
                                                Expanded(
                                                  flex: 4,
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        p.name,
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 14,
                                                          color: isOut ? AppTheme.textMuted : Colors.white,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Row(
                                                        children: [
                                                          Text(
                                                            p.code,
                                                            style: const TextStyle(
                                                              fontSize: 11.5,
                                                              fontWeight: FontWeight.bold,
                                                              color: AppTheme.textMuted,
                                                              fontFamily: 'monospace',
                                                            ),
                                                          ),
                                                          if (isLowStock) ...[
                                                            const SizedBox(width: 8),
                                                            Container(
                                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                              decoration: BoxDecoration(
                                                                color: AppTheme.accentAmber.withValues(alpha: 0.15),
                                                                borderRadius: BorderRadius.circular(4),
                                                              ),
                                                              child: const Text(
                                                                'Bajo Stock',
                                                                style: TextStyle(fontSize: 10, color: AppTheme.accentAmber, fontWeight: FontWeight.bold),
                                                              ),
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),

                                                // 3. Category
                                                Expanded(
                                                  flex: 2,
                                                  child: Align(
                                                    alignment: Alignment.centerLeft,
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: AppTheme.primaryDark,
                                                        borderRadius: BorderRadius.circular(6),
                                                        border: Border.all(color: AppTheme.borderDark),
                                                      ),
                                                      child: Text(
                                                        p.category.isNotEmpty ? p.category : 'General',
                                                        style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w500),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                ),

                                                // 4. Stock Available
                                                Expanded(
                                                  flex: 2,
                                                  child: Row(
                                                    children: [
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                        decoration: BoxDecoration(
                                                          color: isOut
                                                              ? AppTheme.accentRed.withValues(alpha: 0.15)
                                                              : (isLowStock ? AppTheme.accentAmber.withValues(alpha: 0.15) : AppTheme.accentGreen.withValues(alpha: 0.15)),
                                                          borderRadius: BorderRadius.circular(6),
                                                          border: Border.all(
                                                            color: isOut
                                                                ? AppTheme.accentRed.withValues(alpha: 0.3)
                                                                : (isLowStock ? AppTheme.accentAmber.withValues(alpha: 0.3) : AppTheme.accentGreen.withValues(alpha: 0.3)),
                                                          ),
                                                        ),
                                                        child: Text(
                                                          isOut ? 'AGOTADO' : '${p.totalUnitsStock} un.',
                                                          style: TextStyle(
                                                            color: isOut
                                                                ? AppTheme.accentRed
                                                                : (isLowStock ? AppTheme.accentAmber : AppTheme.accentGreen),
                                                            fontSize: 12,
                                                            fontWeight: FontWeight.w900,
                                                            fontFamily: 'monospace',
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),

                                                // 5. Pricing ($ / USDT / Bs)
                                                Expanded(
                                                  flex: 3,
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                    children: [
                                                      Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Text(
                                                            CurrencyFormatter.formatUSD(p.unitPriceUSD),
                                                            style: const TextStyle(
                                                              fontWeight: FontWeight.w900,
                                                              fontSize: 15,
                                                              color: AppTheme.primaryBlue,
                                                              fontFamily: 'monospace',
                                                            ),
                                                          ),
                                                          const SizedBox(width: 6),
                                                          Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                            decoration: BoxDecoration(
                                                              color: AppTheme.accentGreen.withValues(alpha: 0.15),
                                                              borderRadius: BorderRadius.circular(4),
                                                              border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.3)),
                                                            ),
                                                            child: Text(
                                                              '${priceUSDT.toStringAsFixed(2)} USDT',
                                                              style: const TextStyle(
                                                                fontSize: 10,
                                                                fontWeight: FontWeight.bold,
                                                                color: AppTheme.accentGreen,
                                                                fontFamily: 'monospace',
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        CurrencyFormatter.formatVES(priceVES),
                                                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                                      ),
                                                    ],
                                                  ),
                                                ),

                                                // 6. Actions
                                                SizedBox(
                                                  width: 140,
                                                  child: Row(
                                                    mainAxisAlignment: MainAxisAlignment.end,
                                                    children: [
                                                      if (!isOut) ...[
                                                        OutlinedButton(
                                                          style: OutlinedButton.styleFrom(
                                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                                            minimumSize: Size.zero,
                                                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                            side: const BorderSide(color: AppTheme.borderDark),
                                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                                          ),
                                                          onPressed: () => _showQuantityDialog(p),
                                                          child: const Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              Icon(Icons.dialpad, size: 14, color: AppTheme.primaryBlue),
                                                              SizedBox(width: 4),
                                                              Text('Qty', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
                                                            ],
                                                          ),
                                                        ),
                                                        const SizedBox(width: 6),
                                                        ElevatedButton(
                                                          style: ElevatedButton.styleFrom(
                                                            backgroundColor: AppTheme.primaryBlue,
                                                            foregroundColor: Colors.white,
                                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                            minimumSize: Size.zero,
                                                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                                          ),
                                                          onPressed: () => _addToCart(p),
                                                          child: const Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              Icon(Icons.add, size: 15),
                                                              SizedBox(width: 3),
                                                              Text('Agregar', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                                            ],
                                                          ),
                                                        ),
                                                      ] else
                                                        const Text('Sin Stock', style: TextStyle(color: AppTheme.accentRed, fontSize: 11.5, fontWeight: FontWeight.bold)),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            )
                                          : Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        p.name,
                                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: isOut ? AppTheme.accentRed.withValues(alpha: 0.15) : AppTheme.accentGreen.withValues(alpha: 0.15),
                                                        borderRadius: BorderRadius.circular(5),
                                                      ),
                                                      child: Text(
                                                        isOut ? 'AGOTADO' : '${p.totalUnitsStock} un.',
                                                        style: TextStyle(
                                                          color: isOut ? AppTheme.accentRed : AppTheme.accentGreen,
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 6),
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Row(
                                                          children: [
                                                            Text(
                                                              CurrencyFormatter.formatUSD(p.unitPriceUSD),
                                                              style: const TextStyle(
                                                                fontWeight: FontWeight.bold,
                                                                fontSize: 14,
                                                                color: AppTheme.primaryBlue,
                                                                fontFamily: 'monospace',
                                                              ),
                                                            ),
                                                            const SizedBox(width: 6),
                                                            Container(
                                                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                                              decoration: BoxDecoration(
                                                                color: AppTheme.accentGreen.withValues(alpha: 0.15),
                                                                borderRadius: BorderRadius.circular(4),
                                                              ),
                                                              child: Text(
                                                                '${priceUSDT.toStringAsFixed(2)} USDT',
                                                                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppTheme.accentGreen, fontFamily: 'monospace'),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        Text(
                                                          CurrencyFormatter.formatVES(priceVES),
                                                          style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                                        ),
                                                      ],
                                                    ),
                                                    if (!isOut)
                                                      Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          IconButton(
                                                            icon: const Icon(Icons.dialpad, size: 20, color: AppTheme.primaryBlue),
                                                            tooltip: 'Escribir cantidad',
                                                            onPressed: () => _showQuantityDialog(p),
                                                          ),
                                                          IconButton(
                                                            icon: const Icon(Icons.add_circle, size: 24, color: AppTheme.accentGreen),
                                                            tooltip: 'Agregar 1',
                                                            onPressed: () => _addToCart(p),
                                                          ),
                                                        ],
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
          ),
        ],
      );
    }

    Widget buildCartPanel() {
      return Container(
        decoration: const BoxDecoration(
          color: AppTheme.surfaceDark,
          border: Border(left: BorderSide(color: AppTheme.borderDark)),
        ),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.shopping_cart, color: AppTheme.primaryBlue, size: 24),
                    SizedBox(width: 10),
                    Text('Detalle del Carrito', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  ],
                ),
                if (_cart.isNotEmpty)
                  TextButton.icon(
                    onPressed: _clearCart,
                    icon: const Icon(Icons.delete_sweep, color: AppTheme.accentRed, size: 18),
                    label: const Text('Limpiar', style: TextStyle(color: AppTheme.accentRed, fontSize: 13, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Customer Selector Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.cardDark,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _selectedCustomer != null ? AppTheme.primaryBlue.withValues(alpha: 0.4) : AppTheme.borderDark,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.person,
                    size: 20,
                    color: _selectedCustomer != null ? AppTheme.primaryBlue : AppTheme.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedCustomer != null ? _selectedCustomer!.name : 'Consumidor Final',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Colors.white),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          _selectedCustomer != null
                              ? (_selectedCustomer!.creditLimitUSD > 0
                                  ? '${_selectedCustomer!.cedulaRif} • Crédito: ${CurrencyFormatter.formatUSD(_selectedCustomer!.availableCreditUSD)}'
                                  : (_selectedCustomer!.hasDebt
                                      ? '${_selectedCustomer!.cedulaRif} • Deuda: ${CurrencyFormatter.formatUSD(_selectedCustomer!.currentDebtUSD)}'
                                      : _selectedCustomer!.cedulaRif))
                              : 'Venta rápida (Contado)',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => _showCustomerPicker(context, state),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _selectedCustomer != null ? 'Cambiar' : 'Asignar',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue),
                      ),
                    ),
                  ),
                  if (_selectedCustomer != null) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.close, size: 16, color: AppTheme.textMuted),
                      tooltip: 'Volver a Consumidor Final',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => setState(() => _selectedCustomer = null),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            Expanded(
              child: _cart.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.shopping_basket_outlined, size: 54, color: AppTheme.textMuted),
                          SizedBox(height: 14),
                          Text('El carrito está vacío', style: TextStyle(color: AppTheme.textMuted, fontSize: 15)),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: _cart.length,
                      separatorBuilder: (context, index) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = _cart[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.product.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${CurrencyFormatter.formatUSD(item.product.unitPriceUSD)} (${CurrencyFormatter.formatVES(item.product.priceInVES(state.config.exchangeRateVES))})',
                                      style: const TextStyle(color: AppTheme.textMuted, fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline, color: AppTheme.textMuted, size: 22),
                                    onPressed: () => _updateQuantity(item.product.id, -1),
                                  ),
                                  Tooltip(
                                    message: 'Toca para escribir cantidad exacta',
                                    child: InkWell(
                                      onTap: () => _showEditCartQuantityDialog(item),
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryDark,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: AppTheme.primaryBlue.withValues(alpha: 0.6)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              item.quantity.toString(),
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                                            ),
                                            const SizedBox(width: 5),
                                            const Icon(Icons.edit, size: 13, color: AppTheme.primaryBlue),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline, color: AppTheme.primaryBlue, size: 22),
                                    onPressed: () => _updateQuantity(item.product.id, 1),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: AppTheme.accentRed, size: 22),
                                    onPressed: () => _removeFromCart(item.product.id),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            const Divider(),
            const SizedBox(height: 12),
            // Totals and Checkout
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('TOTAL USD', style: TextStyle(color: AppTheme.textMuted, fontWeight: FontWeight.bold, fontSize: 13.5)),
                    Text(
                      CurrencyFormatter.formatUSD(totalUSD),
                      style: const TextStyle(color: AppTheme.primaryBlue, fontSize: 24, fontWeight: FontWeight.w900, fontFamily: 'monospace'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Text('TOTAL USDT', style: TextStyle(color: AppTheme.textMuted, fontWeight: FontWeight.bold, fontSize: 13.5)),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: AppTheme.accentGreen.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.3)),
                          ),
                          child: const Text(
                            'USDT',
                            style: TextStyle(fontSize: 9.5, color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${totalUSDT.toStringAsFixed(2)} USDT',
                      style: const TextStyle(color: AppTheme.accentGreen, fontSize: 21, fontWeight: FontWeight.w900, fontFamily: 'monospace'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('TOTAL BOLÍVARES', style: TextStyle(color: AppTheme.textMuted, fontWeight: FontWeight.bold, fontSize: 13.5)),
                    Text(
                      CurrencyFormatter.formatVES(totalVES),
                      style: const TextStyle(color: AppTheme.accentAmber, fontSize: 19, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: _cart.isEmpty
                      ? null
                      : () {
                          showDialog(
                            context: context,
                            builder: (context) => PaymentModal(
                              totalUSD: totalUSD,
                              cartItems: _cart,
                              customer: _selectedCustomer,
                              onCheckoutComplete: (sale) {
                                state.completeSale(sale);
                                _clearCart();
                              },
                            ),
                          );
                        },
                  icon: const Icon(Icons.credit_card, size: 22),
                  label: const Text('PROCESAR COBRO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentGreen,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            Expanded(flex: 7, child: buildCatalogGrid()),
            Expanded(flex: 5, child: buildCartPanel()),
          ],
        ),
      );
    } else {
      return Scaffold(
        appBar: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primaryBlue,
          unselectedLabelColor: AppTheme.textMuted,
          indicatorColor: AppTheme.primaryBlue,
          tabs: [
            const Tab(icon: Icon(Icons.grid_view), text: 'Productos'),
            Tab(
              icon: Badge(
                label: Text(_cart.length.toString()),
                child: const Icon(Icons.shopping_cart),
              ),
              text: 'Carrito',
            ),
          ],
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            buildCatalogGrid(),
            buildCartPanel(),
          ],
        ),
      );
    }
  }
}
