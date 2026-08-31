import 'package:flutter/material.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../domain/entities/inventory_movement.dart';
import '../../domain/entities/product.dart';

class StockAdjustmentModal extends StatefulWidget {
  final String? productId;

  const StockAdjustmentModal({super.key, this.productId});

  @override
  State<StockAdjustmentModal> createState() => _StockAdjustmentModalState();
}

class _StockAdjustmentModalState extends State<StockAdjustmentModal> {
  final _formKey = GlobalKey<FormState>();

  String? _selectedProductId;
  MovementType _selectedType = MovementType.retiroMerma;
  final _quantityController = TextEditingController(text: '1');
  final _reasonController = TextEditingController();
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String? _validationError;

  final List<MovementType> _allowedTypes = [
    MovementType.retiroMerma,
    MovementType.retiroVencimiento,
    MovementType.retiroUsoInterno,
    MovementType.retiroPerdida,
  ];

  @override
  void initState() {
    super.initState();
    _selectedProductId = widget.productId;
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _reasonController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _confirm(AppState state) {
    setState(() => _validationError = null);

    if (_selectedProductId == null || _selectedProductId!.isEmpty) {
      setState(() => _validationError = 'Debe buscar y seleccionar un producto para realizar el ajuste de stock.');
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    final matches = state.products.where((p) => p.id == _selectedProductId).toList();
    if (matches.isEmpty) {
      setState(() => _validationError = 'El producto seleccionado no existe en el inventario actual.');
      return;
    }

    final product = matches.first;
    final qty = int.tryParse(_quantityController.text.trim()) ?? 0;

    if (qty <= 0) {
      setState(() => _validationError = 'La cantidad a retirar debe ser mayor a 0 unidades.');
      return;
    }

    if (qty > product.totalUnitsStock) {
      setState(() => _validationError = 'No puede retirar $qty un. El stock disponible es de ${product.totalUnitsStock} un.');
      return;
    }

    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      setState(() => _validationError = 'Por favor indique el motivo o justificación del retiro de inventario.');
      return;
    }

    state.adjustStock(
      _selectedProductId!,
      qty,
      _selectedType,
      reason,
    );

    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    // Find selected product if any
    Product? selectedProduct;
    if (_selectedProductId != null) {
      final matches = state.products.where((p) => p.id == _selectedProductId).toList();
      if (matches.isNotEmpty) {
        selectedProduct = matches.first;
      }
    }

    // Filter products list by search query
    final filteredProducts = state.products.where((p) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase().trim();
      return p.name.toLowerCase().contains(q) ||
          p.code.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }).toList();

    return AlertDialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderDark),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.accentRed.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.remove_circle_outline, color: AppTheme.accentRed, size: 26),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Retiro de Stock / Ajuste de Merma',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
                ),
                SizedBox(height: 2),
                Text(
                  'Busque el producto y registre el retiro por merma, vencimiento o uso interno',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 580,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // In-modal Error Alert
                if (_validationError != null) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.accentRed.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.accentRed.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: AppTheme.accentRed, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _validationError!,
                            style: const TextStyle(color: AppTheme.accentRed, fontWeight: FontWeight.bold, fontSize: 12.5),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: AppTheme.accentRed, size: 16),
                          onPressed: () => setState(() => _validationError = null),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),
                ],

                // 1. PRODUCT SEARCH & SELECTION SECTION
                if (selectedProduct == null) ...[
                  const Text('BUSCAR Y SELECCIONAR PRODUCTO *', style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _searchController,
                    autofocus: true,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Escriba nombre, código o categoría...',
                      prefixIcon: const Icon(Icons.search, color: AppTheme.primaryBlue, size: 22),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                setState(() {
                                  _searchController.clear();
                                  _searchQuery = '';
                                });
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                        _validationError = null;
                      });
                    },
                  ),
                  const SizedBox(height: 8),

                  // Search Results List
                  Container(
                    height: 155,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryDark,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderDark),
                    ),
                    child: filteredProducts.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'No se encontraron productos coincidentes.',
                                style: TextStyle(color: AppTheme.textMuted, fontSize: 12.5),
                              ),
                            ),
                          )
                        : Scrollbar(
                            thumbVisibility: true,
                            child: ListView.separated(
                              itemCount: filteredProducts.length,
                              separatorBuilder: (context, index) => const Divider(height: 1, color: AppTheme.borderDark),
                              itemBuilder: (context, index) {
                                final p = filteredProducts[index];
                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      _selectedProductId = p.id;
                                      _validationError = null;
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 14,
                                          backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.15),
                                          child: Text(
                                            p.name.isNotEmpty ? p.name[0].toUpperCase() : 'P',
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                p.name,
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                'Cód: ${p.code} • Cat: ${p.category.isNotEmpty ? p.category : "General"}',
                                                style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: p.totalUnitsStock > 0 ? AppTheme.accentGreen.withValues(alpha: 0.15) : AppTheme.accentRed.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            '${p.totalUnitsStock} un.',
                                            style: TextStyle(
                                              color: p.totalUnitsStock > 0 ? AppTheme.accentGreen : AppTheme.accentRed,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                  ),
                  const SizedBox(height: 14),
                ] else ...[
                  // SELECTED PRODUCT CARD
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.primaryBlue.withValues(alpha: 0.5), width: 1.5),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.2),
                          child: const Icon(Icons.inventory_2, color: AppTheme.primaryBlue, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedProduct.name,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: selectedProduct.totalUnitsStock > 0 ? AppTheme.accentGreen.withValues(alpha: 0.15) : AppTheme.accentRed.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      'Stock Disponible: ${selectedProduct.totalUnitsStock} un.',
                                      style: TextStyle(
                                        color: selectedProduct.totalUnitsStock > 0 ? AppTheme.accentGreen : AppTheme.accentRed,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${selectedProduct.category.isNotEmpty ? selectedProduct.category : "General"} • Cód: ${selectedProduct.code}',
                                      style: const TextStyle(color: AppTheme.textMuted, fontSize: 11.5),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (widget.productId == null)
                          TextButton.icon(
                            onPressed: () {
                              setState(() {
                                _selectedProductId = null;
                                _searchQuery = '';
                                _searchController.clear();
                                _validationError = null;
                              });
                            },
                            icon: const Icon(Icons.swap_horiz, size: 16, color: AppTheme.primaryBlue),
                            label: const Text('Cambiar', style: TextStyle(color: AppTheme.primaryBlue, fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // 2. MOVEMENT TYPE SELECTOR
                const Text('TIPO DE RETIRO / MOTIVO OPERATIVO *', style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                DropdownButtonFormField<MovementType>(
                  initialValue: _selectedType,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.swap_vert, size: 22, color: AppTheme.primaryBlue),
                    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  dropdownColor: AppTheme.surfaceDark,
                  items: _allowedTypes.map((type) {
                    return DropdownMenuItem<MovementType>(
                      value: type,
                      child: Text(type.displayName, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedType = val;
                        _validationError = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),

                // 3. QUANTITY INPUT & QUICK ACTIONS
                const Text('CANTIDAD A RETIRAR (UNIDADES) *', style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: TextFormField(
                        controller: _quantityController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        decoration: const InputDecoration(
                          hintText: 'Ej. 1, 5, 10...',
                          prefixIcon: Icon(Icons.remove_circle_outline, size: 22, color: AppTheme.accentRed),
                          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) return 'Requerido';
                          final numVal = int.tryParse(val.trim());
                          if (numVal == null || numVal <= 0) return 'Mayor a 0';
                          if (selectedProduct != null && numVal > selectedProduct.totalUnitsStock) {
                            return 'Excede stock (${selectedProduct.totalUnitsStock} un.)';
                          }
                          return null;
                        },
                      ),
                    ),
                    if (selectedProduct != null && selectedProduct.totalUnitsStock > 0) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 4,
                        child: SizedBox(
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              setState(() {
                                _quantityController.text = selectedProduct!.totalUnitsStock.toString();
                                _validationError = null;
                              });
                            },
                            icon: const Icon(Icons.all_inclusive, size: 16),
                            label: const Text('Todo el Stock', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.accentGreen,
                              side: const BorderSide(color: AppTheme.accentGreen),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),

                // 4. REASON / JUSTIFICATION INPUT
                const Text('JUSTIFICACIÓN / DETALLE *', style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _reasonController,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: const InputDecoration(
                    hintText: 'Ej. Producto vencido, empaque roto, consumo interno...',
                    prefixIcon: Icon(Icons.description_outlined, size: 22, color: AppTheme.textMuted),
                    contentPadding: EdgeInsets.all(14),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty ? 'Ingrese la justificación del retiro' : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white70, fontSize: 14)),
        ),
        ElevatedButton.icon(
          onPressed: () => _confirm(state),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.accentRed,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          icon: const Icon(Icons.check_circle, size: 20),
          label: const Text('CONFIRMAR RETIRO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        ),
      ],
    );
  }
}
