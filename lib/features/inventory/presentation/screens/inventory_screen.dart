import 'package:flutter/material.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/product.dart';
import '../widgets/add_product_modal.dart';
import '../widgets/category_modal.dart';
import '../widgets/stock_adjustment_modal.dart';
import '../widgets/inventory_movements_modal.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String _searchTerm = '';
  String _selectedCategory = 'TODAS';

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final isMobile = MediaQuery.of(context).size.width < 768;

    // Filter categories list strictly from state.categories (plus 'Sin Categoría' if applicable)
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

    // Filtered products list
    final filteredProducts = state.products.where((p) {
      final matchesSearch = p.name.toLowerCase().contains(_searchTerm.toLowerCase()) ||
          p.code.toLowerCase().contains(_searchTerm.toLowerCase());
      final matchesCategory = _selectedCategory == 'TODAS' || p.category == _selectedCategory;
      return matchesSearch && matchesCategory;
    }).toList();

    Widget buildHeader() {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.inventory, color: AppTheme.primaryBlue, size: 28),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gestión de Inventario',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Administración de productos, categorías, empaques, costo unitario, márgenes e IVA.',
                          style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => const CategoryModal(),
                      );
                    },
                    icon: const Icon(Icons.category_outlined, color: AppTheme.primaryBlue, size: 16),
                    label: const Text('CATEGORÍAS', style: TextStyle(fontSize: 11)),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final res = await showDialog<bool>(
                        context: context,
                        builder: (context) => const StockAdjustmentModal(),
                      );
                      if (res == true && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Ajuste / Retiro de merma registrado con éxito'),
                            backgroundColor: AppTheme.accentGreen,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.remove_circle_outline, color: AppTheme.textMuted, size: 16),
                    label: const Text('AJUSTAR / RETIRAR MERMA', style: TextStyle(fontSize: 11)),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => const InventoryMovementsModal(),
                      );
                    },
                    icon: const Icon(Icons.history, color: AppTheme.primaryBlue, size: 16),
                    label: const Text('VER MOVIMIENTOS', style: TextStyle(fontSize: 11)),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await state.refreshInventory();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Inventario actualizado desde la base de datos'),
                            backgroundColor: AppTheme.accentGreen,
                            duration: Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.refresh, color: AppTheme.accentGreen, size: 16),
                    label: const Text('ACTUALIZAR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.accentGreen)),
                  ),
                  ElevatedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => const AddProductModal(),
                      );
                    },
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('NUEVO PRODUCTO', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    Widget buildCategoryChips() {
      return SizedBox(
        height: 38,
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
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    color: isSelected ? Colors.white : AppTheme.textMuted,
                  ),
                ),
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
      );
    }

    Widget buildProfitabilityChip(Product product) {
      final pct = product.netProfitabilityPercent;
      Color chipColor;
      Color textColor;
      String sign = pct >= 0 ? '+' : '';

      if (pct >= 25) {
        chipColor = AppTheme.accentGreen.withValues(alpha: 0.15);
        textColor = AppTheme.accentGreen;
      } else if (pct >= 10) {
        chipColor = AppTheme.accentAmber.withValues(alpha: 0.15);
        textColor = AppTheme.accentAmber;
      } else {
        chipColor = AppTheme.accentRed.withValues(alpha: 0.15);
        textColor = AppTheme.accentRed;
      }

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: chipColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '$sign${pct.toStringAsFixed(1)}%',
          style: TextStyle(
            color: textColor,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    Widget buildProductCard(Product product) {
      final isLowStock = product.totalUnitsStock <= product.minStockAlert;

      return Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    product.category,
                    style: const TextStyle(color: AppTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    product.code,
                    style: const TextStyle(color: AppTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                product.name,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('PRECIO COMPRA', style: TextStyle(color: AppTheme.textMuted, fontSize: 9, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.formatUSD(product.unitCostUSD),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'monospace', color: Colors.white70),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('DISPONIBLE', style: TextStyle(color: AppTheme.textMuted, fontSize: 9, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            '${product.totalUnitsStock} un.',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isLowStock ? AppTheme.accentAmber : Colors.white,
                            ),
                          ),
                          if (isLowStock) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.warning, color: AppTheme.accentAmber, size: 14),
                          ],
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('PRECIO VENTA', style: TextStyle(color: AppTheme.textMuted, fontSize: 9, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            CurrencyFormatter.formatUSD(product.unitPriceUSD),
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue, fontFamily: 'monospace'),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.accentGreen.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              '${product.priceInUSDT(exchangeRateVES: state.config.exchangeRateVES, exchangeRateUSDT: state.config.exchangeRateUSDT > 0 ? state.config.exchangeRateUSDT : (state.config.exchangeRateVES * 1.18)).toStringAsFixed(2)} USDT',
                              style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppTheme.accentGreen, fontFamily: 'monospace'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.formatVES(product.priceInVES(state.config.exchangeRateVES)),
                        style: const TextStyle(color: AppTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('RENTABILIDAD', style: TextStyle(color: AppTheme.textMuted, fontSize: 9)),
                      const SizedBox(height: 4),
                      buildProfitabilityChip(product),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(Icons.history, color: AppTheme.primaryBlue, size: 18),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => InventoryMovementsModal(initialProductId: product.id),
                      );
                    },
                    tooltip: 'Ver Movimientos',
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit, color: AppTheme.textMuted, size: 18),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => AddProductModal(product: product),
                      );
                    },
                    tooltip: 'Editar Producto',
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline, color: AppTheme.accentRed, size: 18),
                    onPressed: () async {
                      final res = await showDialog<bool>(
                        context: context,
                        builder: (context) => StockAdjustmentModal(productId: product.id),
                      );
                      if (res == true && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Ajuste de inventario registrado con éxito para ${product.name}'),
                            backgroundColor: AppTheme.accentGreen,
                          ),
                        );
                      }
                    },
                    tooltip: 'Ajustar Stock',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildHeader(),
            const SizedBox(height: 16),

            // Search and Category Section
            Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: 'Buscar producto...',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (val) {
                      setState(() => _searchTerm = val);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            buildCategoryChips(),
            const SizedBox(height: 12),

            // Products list
            Expanded(
              child: filteredProducts.isEmpty
                  ? const Center(
                      child: Text(
                        'No se encontraron productos en el inventario.',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
                      ),
                    )
                  : isMobile
                      ? ListView.builder(
                          itemCount: filteredProducts.length,
                          itemBuilder: (context, index) => buildProductCard(filteredProducts[index]),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            return Container(
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceDark,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.borderDark),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.vertical,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(minWidth: constraints.maxWidth),
                                      child: DataTable(
                                        headingRowColor: WidgetStateProperty.all(AppTheme.primaryDark),
                                        headingRowHeight: 52,
                                        dataRowMinHeight: 64,
                                        dataRowMaxHeight: 74,
                                        columnSpacing: 28,
                                        horizontalMargin: 20,
                                        columns: const [
                                          DataColumn(label: Text('CÓDIGO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.white))),
                                          DataColumn(label: Text('PRODUCTO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.white))),
                                          DataColumn(label: Text('DISPONIBLE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.white))),
                                          DataColumn(label: Text('PRECIO COMPRA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.white))),
                                          DataColumn(label: Text('PRECIO VENTA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.white))),
                                          DataColumn(label: Text('% RENTABILIDAD', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.white))),
                                          DataColumn(label: Text('ACCIONES', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.white))),
                                        ],
                                        rows: filteredProducts.map((p) {
                                          final isLowStock = p.totalUnitsStock <= p.minStockAlert;
                                          final bcvRate = state.config.exchangeRateVES;
                                          final usdtRate = state.config.exchangeRateUSDT > 0 ? state.config.exchangeRateUSDT : (bcvRate * 1.18);
                                          final priceVES = p.priceInVES(bcvRate);
                                          final priceUSDT = p.priceInUSDT(exchangeRateVES: bcvRate, exchangeRateUSDT: usdtRate);

                                          return DataRow(
                                            cells: [
                                              // CÓDIGO
                                              DataCell(
                                                Text(
                                                  p.code,
                                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                                ),
                                              ),
                                              // PRODUCTO
                                              DataCell(
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      p.name,
                                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: Colors.white),
                                                    ),
                                                    if (p.category.isNotEmpty) ...[
                                                      const SizedBox(width: 8),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                                        decoration: BoxDecoration(color: AppTheme.borderDark, borderRadius: BorderRadius.circular(4)),
                                                        child: Text(p.category, style: const TextStyle(fontSize: 10, color: Colors.white70)),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              // DISPONIBLE
                                              DataCell(
                                                Row(
                                                  children: [
                                                    Text(
                                                      '${p.totalUnitsStock} un.',
                                                      style: TextStyle(
                                                        fontWeight: FontWeight.w900,
                                                        fontSize: 15,
                                                        color: isLowStock ? AppTheme.accentAmber : Colors.white,
                                                      ),
                                                    ),
                                                    if (isLowStock) ...[
                                                      const SizedBox(width: 6),
                                                      const Icon(Icons.warning, color: AppTheme.accentAmber, size: 16),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              // PRECIO COMPRA
                                              DataCell(
                                                Text(
                                                  CurrencyFormatter.formatUSD(p.unitCostUSD),
                                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'monospace', color: Colors.white70),
                                                ),
                                              ),
                                              // PRECIO VENTA ($, USDT, Bs)
                                              DataCell(
                                                Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        Text(
                                                          CurrencyFormatter.formatUSD(p.unitPriceUSD),
                                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: AppTheme.primaryBlue, fontFamily: 'monospace'),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: AppTheme.accentGreen.withValues(alpha: 0.15),
                                                            borderRadius: BorderRadius.circular(4),
                                                            border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.3)),
                                                          ),
                                                          child: Text(
                                                            '${priceUSDT.toStringAsFixed(2)} USDT',
                                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.accentGreen, fontFamily: 'monospace'),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      CurrencyFormatter.formatVES(priceVES),
                                                      style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              // % RENTABILIDAD
                                              DataCell(buildProfitabilityChip(p)),
                                              // ACCIONES
                                              DataCell(
                                                Row(
                                                  children: [
                                                    IconButton(
                                                      icon: const Icon(Icons.history, color: AppTheme.primaryBlue, size: 18),
                                                      onPressed: () {
                                                        showDialog(
                                                          context: context,
                                                          builder: (context) => InventoryMovementsModal(initialProductId: p.id),
                                                        );
                                                      },
                                                      tooltip: 'Ver Movimientos de ${p.name}',
                                                    ),
                                                    IconButton(
                                                      icon: const Icon(Icons.edit, color: AppTheme.textMuted, size: 18),
                                                      onPressed: () {
                                                        showDialog(
                                                          context: context,
                                                          builder: (context) => AddProductModal(product: p),
                                                        );
                                                      },
                                                      tooltip: 'Editar Producto',
                                                    ),
                                                    IconButton(
                                                      icon: const Icon(Icons.remove_circle_outline, color: AppTheme.accentRed, size: 18),
                                                      onPressed: () async {
                                                        final res = await showDialog<bool>(
                                                          context: context,
                                                          builder: (context) => StockAdjustmentModal(productId: p.id),
                                                        );
                                                        if (res == true && context.mounted) {
                                                          ScaffoldMessenger.of(context).showSnackBar(
                                                            SnackBar(
                                                              content: Text('Ajuste de inventario registrado con éxito para ${p.name}'),
                                                              backgroundColor: AppTheme.accentGreen,
                                                            ),
                                                          );
                                                        }
                                                      },
                                                      tooltip: 'Ajustar Stock',
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          );
                                        }).toList(),
                                      ),
                                    ),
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
    );
  }
}

// Simple filter extension to mimic JS Array.filter
extension FilterExtension<T> on List<T> {
  List<T> filter(bool Function(T) test) {
    return where(test).toList();
  }
}
