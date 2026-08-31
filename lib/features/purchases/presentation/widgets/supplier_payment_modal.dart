import 'package:flutter/material.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/purchase_invoice.dart';
import '../../domain/entities/supplier_payment.dart';

class SupplierPaymentModal extends StatefulWidget {
  final PurchaseInvoice purchase;
  final double exchangeRate;
  final String userName;
  final Function(SupplierPayment payment) onPaymentCompleted;

  const SupplierPaymentModal({
    super.key,
    required this.purchase,
    required this.exchangeRate,
    required this.userName,
    required this.onPaymentCompleted,
  });

  @override
  State<SupplierPaymentModal> createState() => _SupplierPaymentModalState();
}

class _SupplierPaymentModalState extends State<SupplierPaymentModal> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _amountUSDCtrl;
  late TextEditingController _amountVESCtrl;
  late TextEditingController _referenceCtrl;
  late TextEditingController _notesCtrl;

  String _selectedMethod = 'Transferencia Bancaria';
  bool _isUpdatingFromUSD = false;
  bool _isUpdatingFromVES = false;

  final List<String> _paymentMethods = [
    'Transferencia Bancaria',
    'Pago Móvil (Bs)',
    'Efectivo USD (\$)',
    'Efectivo VES (Bs)',
    'Zelle / Divisa Electrónica',
    'Cheque',
  ];

  @override
  void initState() {
    super.initState();
    final pendingUSD = widget.purchase.pendingAmountUSD;
    final pendingVES = pendingUSD * widget.exchangeRate;

    _amountUSDCtrl = TextEditingController(text: pendingUSD > 0 ? pendingUSD.toStringAsFixed(2) : '');
    _amountVESCtrl = TextEditingController(text: pendingVES > 0 ? pendingVES.toStringAsFixed(2) : '');
    _referenceCtrl = TextEditingController();
    _notesCtrl = TextEditingController();

    _amountUSDCtrl.addListener(_onUSDChanged);
    _amountVESCtrl.addListener(_onVESChanged);
  }

  void _onUSDChanged() {
    if (_isUpdatingFromVES) return;
    _isUpdatingFromUSD = true;
    final usd = double.tryParse(_amountUSDCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final ves = usd * widget.exchangeRate;
    _amountVESCtrl.text = ves > 0 ? ves.toStringAsFixed(2) : '';
    _isUpdatingFromUSD = false;
  }

  void _onVESChanged() {
    if (_isUpdatingFromUSD) return;
    _isUpdatingFromVES = true;
    final ves = double.tryParse(_amountVESCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final usd = widget.exchangeRate > 0 ? ves / widget.exchangeRate : 0.0;
    _amountUSDCtrl.text = usd > 0 ? usd.toStringAsFixed(2) : '';
    _isUpdatingFromVES = false;
  }

  @override
  void dispose() {
    _amountUSDCtrl.dispose();
    _amountVESCtrl.dispose();
    _referenceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final amountUSD = double.tryParse(_amountUSDCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final amountVES = double.tryParse(_amountVESCtrl.text.replaceAll(',', '.')) ?? (amountUSD * widget.exchangeRate);

    if (amountUSD <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El monto del pago debe ser mayor a 0')),
      );
      return;
    }

    final payment = SupplierPayment(
      id: 'spay-${DateTime.now().millisecondsSinceEpoch}',
      purchaseId: widget.purchase.id,
      supplierId: widget.purchase.supplierId,
      supplierName: widget.purchase.supplierName,
      invoiceNumber: widget.purchase.invoiceNumber,
      amountUSD: amountUSD,
      amountVES: amountVES,
      exchangeRate: widget.exchangeRate,
      paymentMethod: _selectedMethod,
      referenceNumber: _referenceCtrl.text.trim().isNotEmpty ? _referenceCtrl.text.trim() : null,
      notes: _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null,
      registeredBy: widget.userName,
      createdAt: DateTime.now().toIso8601String(),
    );

    widget.onPaymentCompleted(payment);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final pendingUSD = widget.purchase.pendingAmountUSD;
    final pendingVES = pendingUSD * widget.exchangeRate;

    final isMobile = MediaQuery.of(context).size.width < 700;

    return Dialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderDark),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.payment, color: AppTheme.primaryBlue),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Registrar Pago a Proveedor (CxP)',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Factura: ${widget.purchase.invoiceNumber} • ${widget.purchase.supplierName}',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                          overflow: TextOverflow.ellipsis,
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
              const Divider(color: AppTheme.borderDark, height: 24),

              // Debt status card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.accentAmber.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.accentAmber.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long, color: AppTheme.accentAmber, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Saldo Pendiente de la Factura:', style: TextStyle(color: AppTheme.textMuted, fontSize: 11)),
                          Text(
                            '${CurrencyFormatter.formatUSD(pendingUSD)} / ${CurrencyFormatter.formatVES(pendingVES)}',
                            style: const TextStyle(color: AppTheme.accentAmber, fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          if (widget.purchase.dueDate != null)
                            Text(
                              'Vence: ${widget.purchase.dueDate!.split("T").first}',
                              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                            ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _amountUSDCtrl.text = pendingUSD.toStringAsFixed(2);
                          _amountVESCtrl.text = pendingVES.toStringAsFixed(2);
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentAmber.withValues(alpha: 0.2),
                        foregroundColor: AppTheme.accentAmber,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      child: const Text('Pagar Todo', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Payment Method Selector
              DropdownButtonFormField<String>(
                initialValue: _selectedMethod,
                decoration: const InputDecoration(
                  labelText: 'Método de Pago *',
                  prefixIcon: Icon(Icons.account_balance, size: 20),
                ),
                dropdownColor: AppTheme.surfaceDark,
                items: _paymentMethods.map((m) {
                  return DropdownMenuItem(value: m, child: Text(m));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedMethod = val);
                },
              ),
              const SizedBox(height: 14),

              // Monto USD y VES
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _amountUSDCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Monto a Pagar (USD \$) *',
                        prefixText: '\$ ',
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Requerido';
                        final n = double.tryParse(val.replaceAll(',', '.'));
                        if (n == null || n <= 0) return 'Monto inválido';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _amountVESCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Equivalente en Bs',
                        prefixText: 'Bs ',
                        helperText: 'Tasa: ${widget.exchangeRate.toStringAsFixed(2)} Bs/\$',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Referencia y Notas
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _referenceCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nro. Referencia Bancaria / Cheque',
                        hintText: 'Ej. 8839201',
                        prefixIcon: Icon(Icons.tag, size: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Notas / Observaciones',
                        hintText: 'Ej. Pago parcial lote Harina',
                        prefixIcon: Icon(Icons.edit_note, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    ),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Registrar Pago'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
}
