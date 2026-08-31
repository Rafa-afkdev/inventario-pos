import 'package:flutter/material.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/calculations.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/product.dart';

import 'category_modal.dart';

class AddProductModal extends StatefulWidget {
  final Product? product;

  const AddProductModal({super.key, this.product});

  @override
  State<AddProductModal> createState() => _AddProductModalState();
}

class _AddProductModalState extends State<AddProductModal> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _codeController;
  late TextEditingController _nameController;
  late String _selectedCategory;
  late TextEditingController _totalStockController;
  late TextEditingController _unitCostController;
  late TextEditingController _unitPriceController;
  late TextEditingController _vatController;
  late TextEditingController _minStockController;

  // Real-time calculated fields
  int _totalStock = 0;
  double _unitCostUSD = 0.0;
  double _priceNoVat = 0.0;
  double _netProfit = 0.0;
  double _profitabilityPercent = 0.0;

  @override
  void initState() {
    super.initState();
    final isEdit = widget.product != null;

    _codeController = TextEditingController(text: isEdit ? widget.product!.code : '');
    _nameController = TextEditingController(text: isEdit ? widget.product!.name : '');
    _selectedCategory = isEdit ? widget.product!.category : 'Víveres';
    _totalStockController = TextEditingController(text: isEdit ? widget.product!.totalUnitsStock.toString() : '12');
    _unitCostController = TextEditingController(text: isEdit ? widget.product!.unitCostUSD.toStringAsFixed(2) : '1.00');
    _unitPriceController = TextEditingController(text: isEdit ? widget.product!.unitPriceUSD.toStringAsFixed(2) : '1.50');
    _vatController = TextEditingController(text: isEdit ? widget.product!.vatPercentage.toString() : '16.0');
    _minStockController = TextEditingController(text: isEdit ? widget.product!.minStockAlert.toString() : '10');

    _recalculate();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _totalStockController.dispose();
    _unitCostController.dispose();
    _unitPriceController.dispose();
    _vatController.dispose();
    _minStockController.dispose();
    super.dispose();
  }

  void _recalculate() {
    final totalStock = int.tryParse(_totalStockController.text) ?? 0;
    final unitCost = double.tryParse(_unitCostController.text) ?? 0.0;
    final unitPrice = double.tryParse(_unitPriceController.text) ?? 0.0;
    final vat = double.tryParse(_vatController.text) ?? 16.0;

    setState(() {
      _totalStock = totalStock;
      _unitCostUSD = unitCost;
      _priceNoVat = Calculations.calculatePriceWithoutVAT(unitPrice, vat);
      _netProfit = Calculations.calculateNetProfitUSD(unitPrice, vat, _unitCostUSD);
      _profitabilityPercent = Calculations.calculateNetProfitabilityPercent(unitPrice, vat, _unitCostUSD);
    });
  }

  void _openCreateCategoryDialog() {
    showDialog(
      context: context,
      builder: (context) => CategoryModal(
        onCategoryCreated: (newCat) {
          setState(() {
            _selectedCategory = newCat.name;
          });
        },
      ),
    );
  }

  void _save(AppState state) {
    if (!_formKey.currentState!.validate()) return;

    final isEdit = widget.product != null;
    final id = isEdit ? widget.product!.id : 'prod-${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now().toIso8601String();
    final totalStock = int.parse(_totalStockController.text);
    final unitCost = double.parse(_unitCostController.text);

    final newProduct = Product(
      id: id,
      code: _codeController.text.trim(),
      name: _nameController.text.trim(),
      category: _selectedCategory,
      packageCount: 1,
      unitsPerPackage: totalStock > 0 ? totalStock : 1,
      packageCostUSD: unitCost * (totalStock > 0 ? totalStock : 1),
      totalUnitsStock: totalStock,
      unitPriceUSD: double.parse(_unitPriceController.text),
      vatPercentage: double.parse(_vatController.text),
      minStockAlert: int.parse(_minStockController.text),
      createdAt: isEdit ? widget.product!.createdAt : now,
      updatedAt: now,
    );

    state.saveProduct(newProduct, isEdit: isEdit);
    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isEdit ? 'Producto modificado con éxito (Sincronizado con Supabase)' : 'Producto guardado con éxito (Sincronizado con Supabase)'),
        backgroundColor: AppTheme.accentGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final isEdit = widget.product != null;

    final availableCategories = state.categories.map((c) => c.name).toSet().toList();
    if (!availableCategories.contains(_selectedCategory) && _selectedCategory.isNotEmpty) {
      availableCategories.insert(0, _selectedCategory);
    }
    if (availableCategories.isEmpty) {
      availableCategories.add('Víveres');
    }

    return AlertDialog(
      title: Text(
        isEdit ? 'Editar Producto' : 'Ingreso de Nuevo Producto',
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // SKU & Category Selection
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: TextFormField(
                        controller: _codeController,
                        decoration: const InputDecoration(
                          labelText: 'Código / SKU',
                          prefixIcon: Icon(Icons.qr_code),
                        ),
                        validator: (val) => val == null || val.isEmpty ? 'Requerido' : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 6,
                      child: Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: availableCategories.contains(_selectedCategory) ? _selectedCategory : availableCategories.first,
                              decoration: const InputDecoration(
                                labelText: 'Categoría',
                                prefixIcon: Icon(Icons.category, size: 20),
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                              ),
                              items: availableCategories.map((cat) {
                                return DropdownMenuItem<String>(
                                  value: cat,
                                  child: Text(cat, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedCategory = val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: _openCreateCategoryDialog,
                            tooltip: 'Crear nueva categoría',
                            icon: const Icon(Icons.add_circle, color: AppTheme.primaryBlue, size: 22),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del Producto',
                    prefixIcon: Icon(Icons.shopping_bag),
                  ),
                  validator: (val) => val == null || val.isEmpty ? 'Requerido' : null,
                ),
                const SizedBox(height: 16),

                // Card details for units stock and cost
                Card(
                  color: AppTheme.primaryBlue.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: AppTheme.primaryBlue, width: 0.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Detalle de Stock y Costo USD',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryBlue),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _totalStockController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Stock Inicial (Unidades)',
                                  prefixIcon: Icon(Icons.inventory_2, size: 18),
                                  contentPadding: EdgeInsets.all(10),
                                ),
                                onChanged: (_) => _recalculate(),
                                validator: (val) => val == null || int.tryParse(val) == null ? 'Falta' : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: _unitCostController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Costo Unitario (\$)',
                                  prefixIcon: Icon(Icons.attach_money, size: 18),
                                  contentPadding: EdgeInsets.all(10),
                                ),
                                onChanged: (_) => _recalculate(),
                                validator: (val) => val == null || double.tryParse(val) == null ? 'Falta' : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Stock Inicial: $_totalStock Unidades',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                            Text(
                              'Costo Unitario (\$): ${CurrencyFormatter.formatUSD(_unitCostUSD)}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryBlue),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Sale price & Profit margin outputs
                Card(
                  color: _profitabilityPercent >= 20 ? AppTheme.accentGreen.withValues(alpha: 0.08) : AppTheme.accentAmber.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: _profitabilityPercent >= 20 ? AppTheme.accentGreen : AppTheme.accentAmber,
                      width: 0.5,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Precio de Venta & Cálculo de Rentabilidad',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _unitPriceController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(labelText: 'Precio de Venta (\$)', contentPadding: EdgeInsets.all(10)),
                                onChanged: (_) => _recalculate(),
                                validator: (val) => val == null || double.tryParse(val) == null ? 'Falta' : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _vatController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(labelText: ' % IVA', contentPadding: EdgeInsets.all(10)),
                                onChanged: (_) => _recalculate(),
                                validator: (val) => val == null || double.tryParse(val) == null ? 'Falta' : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Precio sin IVA', style: TextStyle(color: AppTheme.textMuted, fontSize: 10)),
                                Text(CurrencyFormatter.formatUSD(_priceNoVat), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Ganancia Neta/Unid', style: TextStyle(color: AppTheme.textMuted, fontSize: 10)),
                                Text(
                                  CurrencyFormatter.formatUSD(_netProfit),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: _netProfit >= 0 ? AppTheme.accentGreen : AppTheme.accentRed,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text('% Rentabilidad', style: TextStyle(color: AppTheme.textMuted, fontSize: 10)),
                                const SizedBox(height: 2),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _profitabilityPercent >= 20 ? AppTheme.accentGreen : AppTheme.accentAmber,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${_profitabilityPercent.toStringAsFixed(1)}%',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _minStockController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Alerta Stock Mínimo',
                    prefixIcon: Icon(Icons.notifications),
                  ),
                  validator: (val) => val == null || int.tryParse(val) == null ? 'Requerido' : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white)),
        ),
        ElevatedButton(
          onPressed: () => _save(state),
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentGreen),
          child: Text(isEdit ? 'GUARDAR CAMBIOS' : 'GUARDAR PRODUCTO'),
        ),
      ],
    );
  }
}
