import 'package:flutter/material.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../main.dart';
import '../../../inventory/domain/entities/product.dart';
import '../../../suppliers/domain/entities/supplier.dart';
import '../../../suppliers/presentation/widgets/add_supplier_modal.dart';
import '../../domain/entities/purchase_invoice.dart';

class AddPurchaseModal extends StatefulWidget {
  final Function(PurchaseInvoice invoice) onSave;

  const AddPurchaseModal({
    super.key,
    required this.onSave,
  });

  @override
  State<AddPurchaseModal> createState() => _AddPurchaseModalState();
}

class _AddPurchaseModalState extends State<AddPurchaseModal> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _invoiceNumCtrl;
  late TextEditingController _controlNumCtrl;
  late TextEditingController _notesCtrl;

  Supplier? _selectedSupplier;
  bool _isCredit = false;
  int _creditDays = 15;
  DateTime _dueDate = DateTime.now().add(const Duration(days: 15));

  // Purchase items
  final List<PurchaseItem> _items = [];

  // Temporary item form
  Product? _selectedProduct;
  final TextEditingController _newProdNameCtrl = TextEditingController();
  final TextEditingController _packagesCtrl = TextEditingController(text: '1');
  final TextEditingController _unitsPerPackCtrl = TextEditingController(text: '1');
  final TextEditingController _packCostCtrl = TextEditingController(text: '0.00');
  final TextEditingController _sellingPriceCtrl = TextEditingController(text: '0.00');
  
  double _selectedVatRate = 16.0; // 0, 8, 16
  final bool _costIncludesVat = false;

  @override
  void initState() {
    super.initState();
    _invoiceNumCtrl = TextEditingController(
      text: 'FC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );
    _controlNumCtrl = TextEditingController();
    _notesCtrl = TextEditingController();

    _packagesCtrl.addListener(_onItemInputsChanged);
    _unitsPerPackCtrl.addListener(_onItemInputsChanged);
    _packCostCtrl.addListener(_onItemInputsChanged);
    _sellingPriceCtrl.addListener(_onItemInputsChanged);
  }

  @override
  void dispose() {
    _invoiceNumCtrl.dispose();
    _controlNumCtrl.dispose();
    _notesCtrl.dispose();
    _newProdNameCtrl.dispose();
    _packagesCtrl.removeListener(_onItemInputsChanged);
    _unitsPerPackCtrl.removeListener(_onItemInputsChanged);
    _packCostCtrl.removeListener(_onItemInputsChanged);
    _sellingPriceCtrl.removeListener(_onItemInputsChanged);
    _packagesCtrl.dispose();
    _unitsPerPackCtrl.dispose();
    _packCostCtrl.dispose();
    _sellingPriceCtrl.dispose();
    super.dispose();
  }

  void _onItemInputsChanged() {
    if (mounted) setState(() {});
  }

  // Real-time calculations
  int get _currentPackages => int.tryParse(_packagesCtrl.text) ?? 1;
  int get _currentUnitsPerPack => int.tryParse(_unitsPerPackCtrl.text) ?? 1;
  int get _currentTotalUnits => _currentPackages * (_currentUnitsPerPack > 0 ? _currentUnitsPerPack : 1);
  double get _currentPackCost => double.tryParse(_packCostCtrl.text.replaceAll(',', '.')) ?? 0.0;
  
  double get _currentUnitCostBase {
    final units = _currentUnitsPerPack > 0 ? _currentUnitsPerPack : 1;
    return _currentPackCost / units;
  }

  double get _currentUnitVatAmount {
    if (_selectedVatRate <= 0) return 0.0;
    if (_costIncludesVat) {
      final net = _currentUnitCostBase / (1 + _selectedVatRate / 100);
      return _currentUnitCostBase - net;
    } else {
      return _currentUnitCostBase * (_selectedVatRate / 100);
    }
  }

  double get _currentUnitCostReal {
    if (_costIncludesVat) {
      return _currentUnitCostBase;
    } else {
      return _currentUnitCostBase + _currentUnitVatAmount;
    }
  }

  double get _currentSellingPrice => double.tryParse(_sellingPriceCtrl.text.replaceAll(',', '.')) ?? 0.0;
  
  double get _currentProfitPerUnit => _currentSellingPrice - _currentUnitCostReal;
  
  double get _currentProfitMarginPercent {
    if (_currentUnitCostReal <= 0) return 0.0;
    return ((_currentSellingPrice - _currentUnitCostReal) / _currentUnitCostReal) * 100;
  }

  double get _currentTotalBatchProfit => _currentProfitPerUnit * _currentTotalUnits;

  void _applyProfitPreset(double marginPercent) {
    final cost = _currentUnitCostReal > 0 ? _currentUnitCostReal : _currentUnitCostBase;
    if (cost <= 0) return;
    final targetPrice = cost * (1 + marginPercent / 100);
    setState(() {
      _sellingPriceCtrl.text = targetPrice.toStringAsFixed(2);
    });
  }

  void _onProductSelected(Product? prod) {
    setState(() {
      _selectedProduct = prod;
      if (prod != null) {
        _newProdNameCtrl.text = prod.name;
        _unitsPerPackCtrl.text = prod.unitsPerPackage.toString();
        _packCostCtrl.text = prod.packageCostUSD.toStringAsFixed(2);
        _sellingPriceCtrl.text = prod.unitPriceUSD.toStringAsFixed(2);
        _selectedVatRate = prod.vatPercentage;
      } else {
        _newProdNameCtrl.clear();
        _packagesCtrl.text = '1';
        _unitsPerPackCtrl.text = '1';
        _packCostCtrl.text = '0.00';
        _sellingPriceCtrl.text = '0.00';
      }
    });
  }

  void _addItem() {
    final name = _selectedProduct != null ? _selectedProduct!.name : _newProdNameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor indique el nombre del producto'), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    final packages = _currentPackages;
    final unitsPerPack = _currentUnitsPerPack;
    final totalUnits = _currentTotalUnits;
    final packCost = _currentPackCost;
    final unitCost = _currentUnitCostReal;
    final sellingPrice = _currentSellingPrice > 0 ? _currentSellingPrice : (unitCost * 1.30);
    final subtotal = packages * (_costIncludesVat ? packCost : (packCost * (1 + _selectedVatRate / 100)));

    setState(() {
      _items.add(
        PurchaseItem(
          productId: _selectedProduct?.id ?? 'prod-${DateTime.now().millisecondsSinceEpoch}',
          productName: name,
          packageCount: packages,
          unitsPerPackage: unitsPerPack,
          totalUnits: totalUnits,
          packageCostUSD: packCost,
          unitCostUSD: unitCost,
          unitPriceUSD: sellingPrice,
          subtotalUSD: subtotal,
        ),
      );

      // Reset item inputs
      _selectedProduct = null;
      _newProdNameCtrl.clear();
      _packagesCtrl.text = '1';
      _unitsPerPackCtrl.text = '1';
      _packCostCtrl.text = '0.00';
      _sellingPriceCtrl.text = '0.00';
    });
  }

  void _removeItem(int index) {
    setState(() => _items.removeAt(index));
  }

  double get _totalUSD => _items.fold(0.0, (sum, i) => sum + i.subtotalUSD);

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedSupplier == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seleccione un proveedor para la factura de compra'), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Agregue al menos un producto a la factura'), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    final state = AppStateProvider.of(context);
    final rate = state.config.exchangeRateVES;
    final totalUSD = _totalUSD;
    final totalVES = totalUSD * rate;
    final now = DateTime.now().toIso8601String();

    final invoice = PurchaseInvoice(
      id: 'comp-${DateTime.now().millisecondsSinceEpoch}',
      invoiceNumber: _invoiceNumCtrl.text.trim(),
      controlNumber: _controlNumCtrl.text.trim().isNotEmpty ? _controlNumCtrl.text.trim() : null,
      supplierId: _selectedSupplier!.id,
      supplierName: _selectedSupplier!.name,
      supplierRif: _selectedSupplier!.rif,
      items: List.from(_items),
      subtotalUSD: totalUSD,
      totalUSD: totalUSD,
      totalVES: totalVES,
      exchangeRate: rate,
      isCredit: _isCredit,
      dueDate: _isCredit ? _dueDate.toIso8601String() : null,
      paidAmountUSD: _isCredit ? 0.0 : totalUSD,
      pendingAmountUSD: _isCredit ? totalUSD : 0.0,
      status: _isCredit ? 'pendiente_pago' : 'recibida',
      notes: _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null,
      registeredBy: state.currentUser.name,
      createdAt: now,
    );

    widget.onSave(invoice);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final suppliers = state.suppliers;
    final products = state.products;
    final rate = state.config.exchangeRateVES;

    final isMobile = MediaQuery.of(context).size.width < 700;

    return Dialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderDark),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 880,
          maxHeight: MediaQuery.of(context).size.height * 0.94,
        ),
        padding: EdgeInsets.all(isMobile ? 14 : 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.accentAmber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.receipt_long, color: AppTheme.accentAmber, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMobile ? 'Factura de Compra' : 'Registrar Factura de Compra / Recepción de Mercancía',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Aumenta existencias en inventario',
                          style: TextStyle(fontSize: isMobile ? 11 : 12, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppTheme.textMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(color: AppTheme.borderDark, height: 20),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Supplier Row
                      Row(
                        children: [
                          Expanded(
                            flex: 7,
                            child: DropdownButtonFormField<Supplier>(
                              initialValue: _selectedSupplier,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Proveedor *',
                                prefixIcon: Icon(Icons.business_outlined, size: 20),
                              ),
                              dropdownColor: AppTheme.surfaceDark,
                              hint: const Text('Seleccione el proveedor'),
                              items: suppliers.map((s) {
                                return DropdownMenuItem(
                                  value: s,
                                  child: Text('${s.name} (${s.rif})', overflow: TextOverflow.ellipsis),
                                );
                              }).toList(),
                              onChanged: (val) => setState(() => _selectedSupplier = val),
                              validator: (val) => val == null ? 'Requerido' : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (context) => AddSupplierModal(
                                  onSave: (s) {
                                    state.saveSupplier(s);
                                    setState(() => _selectedSupplier = s);
                                  },
                                ),
                              );
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Nuevo Prov.'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.surfaceDark,
                              foregroundColor: AppTheme.accentAmber,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (isMobile)
                        Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _invoiceNumCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Nro. Factura Proveedor *',
                                      prefixIcon: Icon(Icons.numbers, size: 20),
                                    ),
                                    validator: (val) => val == null || val.trim().isEmpty ? 'Requerido' : null,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: _controlNumCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Control Fiscal',
                                      prefixIcon: Icon(Icons.confirmation_number_outlined, size: 20),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceDark,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _isCredit ? AppTheme.accentAmber : AppTheme.borderDark,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _isCredit ? 'Compra a Crédito' : 'Compra de Contado',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: _isCredit ? AppTheme.accentAmber : Colors.white,
                                        ),
                                      ),
                                      Text(
                                        _isCredit ? 'Genera CxP' : 'Pagada al recibir',
                                        style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
                                      ),
                                    ],
                                  ),
                                  Switch(
                                    value: _isCredit,
                                    activeThumbColor: AppTheme.accentAmber,
                                    onChanged: (val) => setState(() => _isCredit = val),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _invoiceNumCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Nro. Factura Proveedor *',
                                  prefixIcon: Icon(Icons.numbers, size: 20),
                                ),
                                validator: (val) => val == null || val.trim().isEmpty ? 'Requerido' : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _controlNumCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Nro. Control Fiscal',
                                  prefixIcon: Icon(Icons.confirmation_number_outlined, size: 20),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Condition (Contado vs Crédito)
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceDark,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _isCredit ? AppTheme.accentAmber : AppTheme.borderDark,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          _isCredit ? 'Compra a Crédito' : 'Compra de Contado',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                            color: _isCredit ? AppTheme.accentAmber : Colors.white,
                                          ),
                                        ),
                                        Text(
                                          _isCredit ? 'Genera Cuenta por Pagar' : 'Pagada al recibir',
                                          style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
                                        ),
                                      ],
                                    ),
                                    Switch(
                                      value: _isCredit,
                                      activeThumbColor: AppTheme.accentAmber,
                                      onChanged: (val) => setState(() => _isCredit = val),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),

                      // Due Date selector if credit
                      if (_isCredit) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.accentAmber.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.accentAmber.withValues(alpha: 0.3)),
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.event_outlined, color: AppTheme.accentAmber, size: 20),
                                  SizedBox(width: 6),
                                  Text('Plazo:', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                                ],
                              ),
                              ...[7, 15, 30, 45].map((days) {
                                final isSel = _creditDays == days;
                                return ChoiceChip(
                                  label: Text('$days días'),
                                  selected: isSel,
                                  onSelected: (sel) {
                                    if (sel) {
                                      setState(() {
                                        _creditDays = days;
                                        _dueDate = DateTime.now().add(Duration(days: days));
                                      });
                                    }
                                  },
                                  selectedColor: AppTheme.accentAmber,
                                  labelStyle: TextStyle(
                                    color: isSel ? Colors.black : Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                );
                              }),
                              Text(
                                'Vence: ${_dueDate.toIso8601String().split("T").first}',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.accentAmber, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),

                      // ==========================================
                      // SECTION: PRODUCT INPUTS & RENTABILIDAD
                      // ==========================================
                      Container(
                        padding: EdgeInsets.all(isMobile ? 12 : 16),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceDark,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderDark, width: 1.2),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.add_shopping_cart, color: AppTheme.primaryBlue, size: 18),
                                SizedBox(width: 8),
                                Text(
                                  'Ingresar Producto',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Row 1: Product Selection
                            if (isMobile)
                              Column(
                                children: [
                                  DropdownButtonFormField<Product>(
                                    initialValue: _selectedProduct,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Buscar Producto Existente',
                                      prefixIcon: Icon(Icons.search, size: 18),
                                      isDense: true,
                                    ),
                                    dropdownColor: AppTheme.surfaceDark,
                                    hint: const Text('Seleccionar en inventario...'),
                                    items: products.map((p) {
                                      return DropdownMenuItem(
                                        value: p,
                                        child: Text(p.name, overflow: TextOverflow.ellipsis),
                                      );
                                    }).toList(),
                                    onChanged: _onProductSelected,
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _newProdNameCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'O Escribir Nombre de Producto Nuevo',
                                      prefixIcon: Icon(Icons.add_box_outlined, size: 18),
                                      isDense: true,
                                    ),
                                    onChanged: (val) {
                                      if (val.isNotEmpty && _selectedProduct != null) {
                                        setState(() => _selectedProduct = null);
                                      }
                                    },
                                  ),
                                ],
                              )
                            else
                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<Product>(
                                      initialValue: _selectedProduct,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Buscar Producto Existente',
                                        prefixIcon: Icon(Icons.search, size: 18),
                                        isDense: true,
                                      ),
                                      dropdownColor: AppTheme.surfaceDark,
                                      hint: const Text('Seleccionar en inventario...'),
                                      items: products.map((p) {
                                        return DropdownMenuItem(
                                          value: p,
                                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                                        );
                                      }).toList(),
                                      onChanged: _onProductSelected,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _newProdNameCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'O Escribir Nombre de Producto Nuevo',
                                        prefixIcon: Icon(Icons.add_box_outlined, size: 18),
                                        isDense: true,
                                      ),
                                      onChanged: (val) {
                                        if (val.isNotEmpty && _selectedProduct != null) {
                                          setState(() => _selectedProduct = null);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 12),

                            // Row 2: Packaging, Quantities, Cost & IVA
                            if (isMobile)
                              Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: _packagesCtrl,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            labelText: 'Bultos *',
                                            isDense: true,
                                            helperText: 'Cant. bultos',
                                            helperStyle: TextStyle(fontSize: 10, color: AppTheme.textMuted),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextFormField(
                                          controller: _unitsPerPackCtrl,
                                          keyboardType: TextInputType.number,
                                          decoration: InputDecoration(
                                            labelText: 'Unid x Bulto *',
                                            isDense: true,
                                            helperText: 'Total: $_currentTotalUnits un.',
                                            helperStyle: const TextStyle(fontSize: 10, color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: _packCostCtrl,
                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                          decoration: InputDecoration(
                                            labelText: 'Costo Bulto (\$)',
                                            prefixText: '\$ ',
                                            isDense: true,
                                            helperText: 'Unit: ${CurrencyFormatter.formatUSD(_currentUnitCostBase)}',
                                            helperStyle: const TextStyle(fontSize: 10, color: AppTheme.accentAmber),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: DropdownButtonFormField<double>(
                                          initialValue: _selectedVatRate,
                                          isExpanded: true,
                                          decoration: const InputDecoration(
                                            labelText: 'IVA',
                                            isDense: true,
                                          ),
                                          dropdownColor: AppTheme.surfaceDark,
                                          items: const [
                                            DropdownMenuItem(value: 0.0, child: Text('0%')),
                                            DropdownMenuItem(value: 8.0, child: Text('8%')),
                                            DropdownMenuItem(value: 16.0, child: Text('16%')),
                                          ],
                                          onChanged: (val) {
                                            if (val != null) {
                                              setState(() => _selectedVatRate = val);
                                            }
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              )
                            else
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: TextFormField(
                                      controller: _packagesCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Bultos / Empaques *',
                                        isDense: true,
                                        helperText: 'Cant. de bultos',
                                        helperStyle: TextStyle(fontSize: 10, color: AppTheme.textMuted),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 3,
                                    child: TextFormField(
                                      controller: _unitsPerPackCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: InputDecoration(
                                        labelText: 'Unid x Empaque *',
                                        isDense: true,
                                        helperText: 'Total: $_currentTotalUnits un.',
                                        helperStyle: const TextStyle(fontSize: 10, color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 4,
                                    child: TextFormField(
                                      controller: _packCostCtrl,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      decoration: InputDecoration(
                                        labelText: 'Costo x Empaque (\$)',
                                        prefixText: '\$ ',
                                        isDense: true,
                                        helperText: 'Unit: ${CurrencyFormatter.formatUSD(_currentUnitCostBase)}',
                                        helperStyle: const TextStyle(fontSize: 10, color: AppTheme.accentAmber),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 4,
                                    child: DropdownButtonFormField<double>(
                                      initialValue: _selectedVatRate,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'IVA Aplicable',
                                        isDense: true,
                                      ),
                                      dropdownColor: AppTheme.surfaceDark,
                                      items: const [
                                        DropdownMenuItem(value: 0.0, child: Text('0% (Exento)')),
                                        DropdownMenuItem(value: 8.0, child: Text('8% (Reducido)')),
                                        DropdownMenuItem(value: 16.0, child: Text('16% (General)')),
                                      ],
                                      onChanged: (val) {
                                        if (val != null) {
                                          setState(() => _selectedVatRate = val);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 12),

                            // Row 3: Selling Price & Margin Presets
                            if (isMobile)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextFormField(
                                    controller: _sellingPriceCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(
                                      labelText: 'Precio de Venta Sugerido (\$)',
                                      prefixText: '\$ ',
                                      prefixIcon: Icon(Icons.price_check, color: AppTheme.primaryBlue, size: 20),
                                      isDense: true,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Fijar % Rentabilidad Rápido:',
                                    style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [20.0, 30.0, 40.0, 50.0, 100.0].map((margin) {
                                      return ActionChip(
                                        label: Text('+${margin.toInt()}%'),
                                        labelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                                        backgroundColor: AppTheme.primaryDark,
                                        side: const BorderSide(color: AppTheme.borderDark),
                                        onPressed: () => _applyProfitPreset(margin),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              )
                            else
                              Row(
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: TextFormField(
                                      controller: _sellingPriceCtrl,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      decoration: const InputDecoration(
                                        labelText: 'Precio de Venta Sugerido (\$)',
                                        prefixText: '\$ ',
                                        prefixIcon: Icon(Icons.price_check, color: AppTheme.primaryBlue, size: 20),
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 7,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Fijar % Rentabilidad Rápido:',
                                          style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold),
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 6,
                                          children: [20.0, 30.0, 40.0, 50.0, 100.0].map((margin) {
                                            return ActionChip(
                                              label: Text('+${margin.toInt()}%'),
                                              labelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                                              backgroundColor: AppTheme.primaryDark,
                                              side: const BorderSide(color: AppTheme.borderDark),
                                              onPressed: () => _applyProfitPreset(margin),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 12),

                            // Row 4: Dynamic Profit / Rentabilidad Banner
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryDark,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _currentProfitMarginPercent >= 20
                                      ? AppTheme.accentGreen.withValues(alpha: 0.4)
                                      : _currentProfitMarginPercent >= 0
                                          ? AppTheme.accentAmber.withValues(alpha: 0.4)
                                          : AppTheme.accentRed.withValues(alpha: 0.4),
                                ),
                              ),
                              child: isMobile
                                  ? Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                const Text('Total Unidades', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                                Text('$_currentTotalUnits un.', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                                              ],
                                            ),
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.end,
                                              children: [
                                                const Text('Costo Real Unit.', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                                Text(CurrencyFormatter.formatUSD(_currentUnitCostReal), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.accentAmber)),
                                              ],
                                            ),
                                          ],
                                        ),
                                        const Divider(height: 12),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                const Text('Precio Sugerido', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                                Text(CurrencyFormatter.formatUSD(_currentSellingPrice), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
                                              ],
                                            ),
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.end,
                                              children: [
                                                const Text('Rentabilidad', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                                Text(
                                                  '${_currentProfitMarginPercent >= 0 ? '+' : ''}${_currentProfitMarginPercent.toStringAsFixed(1)}%',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                    color: _currentProfitMarginPercent >= 20
                                                        ? AppTheme.accentGreen
                                                        : _currentProfitMarginPercent >= 0
                                                            ? AppTheme.accentAmber
                                                            : AppTheme.accentRed,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ],
                                    )
                                  : Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text('Costo Real Unit.', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                              Text(CurrencyFormatter.formatUSD(_currentUnitCostReal), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.accentAmber)),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text('Precio Venta', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                              Text(CurrencyFormatter.formatUSD(_currentSellingPrice), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text('Ganancia Neta', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                              Text(
                                                '${_currentProfitPerUnit >= 0 ? '+' : ''}${CurrencyFormatter.formatUSD(_currentProfitPerUnit)} / un.',
                                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: _currentProfitPerUnit >= 0 ? AppTheme.accentGreen : AppTheme.accentRed),
                                              ),
                                              Text(
                                                'Lote: +${CurrencyFormatter.formatUSD(_currentTotalBatchProfit)}',
                                                style: const TextStyle(fontSize: 9, color: AppTheme.textMuted),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: _currentProfitMarginPercent >= 20
                                                ? AppTheme.accentGreen.withValues(alpha: 0.15)
                                                : _currentProfitMarginPercent >= 0
                                                    ? AppTheme.accentAmber.withValues(alpha: 0.15)
                                                    : AppTheme.accentRed.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: _currentProfitMarginPercent >= 20
                                                  ? AppTheme.accentGreen
                                                  : _currentProfitMarginPercent >= 0
                                                      ? AppTheme.accentAmber
                                                      : AppTheme.accentRed,
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              const Text('RENTABILIDAD', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                                              Text(
                                                '${_currentProfitMarginPercent >= 0 ? '+' : ''}${_currentProfitMarginPercent.toStringAsFixed(1)}%',
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w900,
                                                  color: _currentProfitMarginPercent >= 20
                                                      ? AppTheme.accentGreen
                                                      : _currentProfitMarginPercent >= 0
                                                          ? AppTheme.accentAmber
                                                          : AppTheme.accentRed,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                            const SizedBox(height: 14),

                            // Row 5: Add Button
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _addItem,
                                icon: const Icon(Icons.add_circle, size: 18),
                                label: const Text('AGREGAR ESTE PRODUCTO A LA FACTURA'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primaryBlue,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Section: Table of items added
                      const Text(
                        'Productos en la Factura de Compra:',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 8),

                      if (_items.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppTheme.primaryDark,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.borderDark),
                          ),
                          child: const Text(
                            'No hay productos agregados a la factura aún. Use el panel superior para agregar.',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                        )
                      else if (isMobile)
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final item = _items[idx];
                            final margin = item.unitCostUSD > 0 ? ((item.unitPriceUSD - item.unitCostUSD) / item.unitCostUSD) * 100 : 0.0;
                            return Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceDark,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppTheme.borderDark),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.productName,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 18),
                                        onPressed: () => _removeItem(idx),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('${item.packageCount} bultos (${item.totalUnits} un.)', style: const TextStyle(fontSize: 11, color: AppTheme.accentGreen)),
                                      Text('Costo: ${CurrencyFormatter.formatUSD(item.unitCostUSD)}', style: const TextStyle(fontSize: 11, color: AppTheme.accentAmber)),
                                      Text('Precio: ${CurrencyFormatter.formatUSD(item.unitPriceUSD)} (+${margin.toStringAsFixed(0)}%)', style: const TextStyle(fontSize: 11, color: Colors.white)),
                                      Text('Subtotal: ${CurrencyFormatter.formatUSD(item.subtotalUSD)}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        )
                      else
                        Container(
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceDark,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.borderDark),
                          ),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                color: AppTheme.primaryDark,
                                child: const Row(
                                  children: [
                                    Expanded(flex: 4, child: Text('Producto', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                    Expanded(flex: 2, child: Text('Empaques x Unid', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                    Expanded(flex: 2, child: Text('Total Unid.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                    Expanded(flex: 2, child: Text('Costo Real Unit.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                    Expanded(flex: 2, child: Text('Precio Venta', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                    Expanded(flex: 2, child: Text('Subtotal (\$)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                    SizedBox(width: 36),
                                  ],
                                ),
                              ),
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _items.length,
                                separatorBuilder: (_, __) => const Divider(color: AppTheme.borderDark, height: 1),
                                itemBuilder: (context, idx) {
                                  final item = _items[idx];
                                  final margin = item.unitCostUSD > 0 ? ((item.unitPriceUSD - item.unitCostUSD) / item.unitCostUSD) * 100 : 0.0;
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 4,
                                          child: Text(item.productName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text('${item.packageCount} x ${item.unitsPerPackage}', style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text('${item.totalUnits} un.', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.accentGreen)),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text(CurrencyFormatter.formatUSD(item.unitCostUSD), style: const TextStyle(fontSize: 12, color: AppTheme.accentAmber)),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(CurrencyFormatter.formatUSD(item.unitPriceUSD), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                              Text('+${margin.toStringAsFixed(0)}% rent.', style: const TextStyle(fontSize: 9, color: AppTheme.accentGreen)),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text(CurrencyFormatter.formatUSD(item.subtotalUSD), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 18),
                                          onPressed: () => _removeItem(idx),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 14),

                      // Notes
                      TextFormField(
                        controller: _notesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Observaciones de la Factura de Compra',
                          hintText: 'Ej. Mercancía recibida en buen estado, chofer José',
                          prefixIcon: Icon(Icons.notes, size: 20),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const Divider(color: AppTheme.borderDark, height: 20),

              // Bottom totals and submit
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TOTAL FACTURA DE COMPRA', style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                      Text(
                        '${CurrencyFormatter.formatUSD(_totalUSD)} / ${CurrencyFormatter.formatVES(_totalUSD * rate)}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.accentGreen),
                      ),
                    ],
                  ),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14)),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.save),
                    label: const Text('Procesar Entrada de Mercancía'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      textStyle: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
