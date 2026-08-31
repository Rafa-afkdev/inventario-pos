import 'package:flutter/material.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/calculations.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../main.dart';
import '../../../pos_billing/domain/entities/payment_line.dart';
import '../../../pos_billing/domain/entities/sale.dart';
import '../../domain/entities/customer.dart';
import '../../domain/entities/customer_payment.dart';

class CustomerPaymentModal extends StatefulWidget {
  final Customer customer;
  final double exchangeRate;
  final String cashierName;
  final Function(CustomerPayment payment) onPaymentCompleted;

  const CustomerPaymentModal({
    super.key,
    required this.customer,
    required this.exchangeRate,
    required this.cashierName,
    required this.onPaymentCompleted,
  });

  @override
  State<CustomerPaymentModal> createState() => _CustomerPaymentModalState();
}

class _CustomerPaymentModalState extends State<CustomerPaymentModal> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _amountController;
  late TextEditingController _referenceCtrl;
  late TextEditingController _notesCtrl;

  PaymentMethodType _activeMethod = PaymentMethodType.efectivoUSD;
  Sale? _selectedSale;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final debtUSD = widget.customer.currentDebtUSD;
    _amountController = TextEditingController(text: debtUSD > 0 ? debtUSD.toStringAsFixed(2) : '');
    _referenceCtrl = TextEditingController();
    _notesCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _referenceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _onMethodChanged(PaymentMethodType newMethod, double debtUSD, double rate, double usdtRate) {
    setState(() {
      _activeMethod = newMethod;
      _validationError = null;
      final debtVES = Calculations.usdToVes(debtUSD, rate);
      final debtUSDT = usdtRate > 0 ? (debtVES / usdtRate) : debtUSD;

      if (newMethod.isUSDT) {
        _amountController.text = debtUSDT > 0 ? debtUSDT.toStringAsFixed(2) : '';
      } else if (newMethod.isUSD) {
        _amountController.text = debtUSD > 0 ? debtUSD.toStringAsFixed(2) : '';
      } else {
        _amountController.text = debtVES > 0 ? debtVES.toStringAsFixed(2) : '';
      }
    });
  }

  void _setFullPayment(double debtUSD, double rate, double usdtRate) {
    setState(() {
      _validationError = null;
      final debtVES = Calculations.usdToVes(debtUSD, rate);
      final debtUSDT = usdtRate > 0 ? (debtVES / usdtRate) : debtUSD;

      if (_activeMethod.isUSDT) {
        _amountController.text = debtUSDT > 0 ? debtUSDT.toStringAsFixed(2) : '0.00';
      } else if (_activeMethod.isUSD) {
        _amountController.text = debtUSD > 0 ? debtUSD.toStringAsFixed(2) : '0.00';
      } else {
        _amountController.text = debtVES > 0 ? debtVES.toStringAsFixed(2) : '0.00';
      }
    });
  }

  String _getMethodHelpText(PaymentMethodType method, double usdtRate) {
    switch (method) {
      case PaymentMethodType.pagoMovil:
        return 'Ingrese el monto en Bolívares (VES) y el número de referencia bancaria obligatorio.';
      case PaymentMethodType.puntoVenta:
        return 'Ingrese el monto en Bolívares (VES) procesado en el punto de venta (tarjeta débito/crédito).';
      case PaymentMethodType.biopago:
        return 'Ingrese el monto en Bolívares (VES) cobrado a través de BioPago BDV / Huella.';
      case PaymentMethodType.efectivoUSD:
        return 'Ingrese el monto recibido en billetes de Dólares en efectivo (\$ USD).';
      case PaymentMethodType.usdt:
        return 'Ingrese el monto transferido en USDT (Binance Pay / TRC20). Equivalencia calculada según la Tasa USDT activa (${CurrencyFormatter.formatVES(usdtRate)} Bs/USDT).';
      case PaymentMethodType.efectivoVES:
        return 'Ingrese el monto en Bolívares en efectivo (Bs).';
      case PaymentMethodType.credito:
        return '';
    }
  }

  void _submit(double calculatedUSD, double calculatedVES, double rate, double debtUSD) {
    setState(() => _validationError = null);
    if (!_formKey.currentState!.validate()) return;

    final enteredVal = double.tryParse(_amountController.text.trim().replaceAll(',', '.')) ?? 0.0;
    if (enteredVal <= 0) {
      setState(() => _validationError = 'El monto del abono debe ser mayor a 0');
      return;
    }

    if (_activeMethod == PaymentMethodType.pagoMovil && _referenceCtrl.text.trim().isEmpty) {
      setState(() => _validationError = 'El número de referencia bancaria es obligatorio para Pago Móvil.');
      return;
    }

    final appliedUSD = calculatedUSD > debtUSD ? debtUSD : calculatedUSD;
    final appliedVES = Calculations.usdToVes(appliedUSD, rate);
    final changeUSD = (calculatedUSD - debtUSD) > 0.0001 ? (calculatedUSD - debtUSD) : 0.0;
    final changeVES = Calculations.usdToVes(changeUSD, rate);

    String? finalNotes = _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null;
    if (changeUSD > 0.0001) {
      final changeInfo = 'Recibido: ${CurrencyFormatter.formatUSD(calculatedUSD)} (${CurrencyFormatter.formatVES(calculatedVES)}) | Vuelto: ${CurrencyFormatter.formatUSD(changeUSD)} (${CurrencyFormatter.formatVES(changeVES)})';
      finalNotes = finalNotes != null ? '$finalNotes - $changeInfo' : changeInfo;
    }

    final payment = CustomerPayment(
      id: 'cpay-${DateTime.now().millisecondsSinceEpoch}',
      customerId: widget.customer.id,
      customerName: widget.customer.name,
      saleInvoiceNumber: _selectedSale?.invoiceNumber,
      amountUSD: appliedUSD,
      amountVES: appliedVES,
      exchangeRate: rate,
      paymentMethod: _activeMethod.displayName,
      referenceNumber: _referenceCtrl.text.trim().isNotEmpty ? _referenceCtrl.text.trim() : null,
      notes: finalNotes,
      cashierName: widget.cashierName,
      createdAt: DateTime.now().toIso8601String(),
    );

    widget.onPaymentCompleted(payment);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final rate = state.config.exchangeRateVES > 0 ? state.config.exchangeRateVES : (widget.exchangeRate > 0 ? widget.exchangeRate : 1.0);
    final usdtRate = state.config.exchangeRateUSDT > 0 ? state.config.exchangeRateUSDT : (rate * 1.18);

    final currentDebtUSD = widget.customer.currentDebtUSD;
    final currentDebtVES = Calculations.usdToVes(currentDebtUSD, rate);
    final currentDebtUSDT = usdtRate > 0 ? (currentDebtVES / usdtRate) : currentDebtUSD;

    final isMobile = MediaQuery.of(context).size.width < 700;

    final enteredInput = double.tryParse(_amountController.text.trim().replaceAll(',', '.')) ?? 0.0;
    double calculatedUSD = 0.0;
    double calculatedVES = 0.0;
    double calculatedUSDT = 0.0;

    if (_activeMethod.isUSDT) {
      calculatedUSDT = enteredInput;
      calculatedVES = calculatedUSDT * usdtRate;
      calculatedUSD = rate > 0 ? (calculatedVES / rate) : calculatedUSDT;
    } else if (_activeMethod.isUSD) {
      calculatedUSD = enteredInput;
      calculatedVES = Calculations.usdToVes(calculatedUSD, rate);
      calculatedUSDT = usdtRate > 0 ? (calculatedVES / usdtRate) : calculatedUSD;
    } else {
      calculatedVES = enteredInput;
      calculatedUSD = rate > 0 ? (calculatedVES / rate) : 0.0;
      calculatedUSDT = usdtRate > 0 ? (calculatedVES / usdtRate) : 0.0;
    }

    final hasOverpayment = (calculatedUSD - currentDebtUSD) > 0.0001;
    final changeUSD = hasOverpayment ? (calculatedUSD - currentDebtUSD) : 0.0;
    final changeVES = Calculations.usdToVes(changeUSD, rate);
    final changeUSDT = usdtRate > 0 ? (changeVES / usdtRate) : changeUSD;

    final remainingDebtUSD = (currentDebtUSD - calculatedUSD).clamp(0.0, double.infinity);
    final remainingDebtVES = Calculations.usdToVes(remainingDebtUSD, rate);

    final availableMethods = PaymentMethodType.values.where((m) => m != PaymentMethodType.credito).toList();

    return Dialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderDark),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: MediaQuery.of(context).size.height * 0.92,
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
                        color: AppTheme.accentGreen.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.payments_outlined, color: AppTheme.accentGreen),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Registrar Abono / Pago de Crédito',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Cliente: ${widget.customer.name} (${widget.customer.cedulaRif})',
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

                // Error alert banner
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

                // Debt status card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.accentRed.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.accentRed.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.account_balance_wallet, color: AppTheme.accentRed, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Saldo Deudor Actual:',
                              style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                            ),
                            Text(
                              '${CurrencyFormatter.formatUSD(currentDebtUSD)} / ${CurrencyFormatter.formatVES(currentDebtVES)}',
                              style: const TextStyle(
                                color: AppTheme.accentRed,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Equiv. USDT: ${currentDebtUSDT.toStringAsFixed(2)} USDT',
                              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () => _setFullPayment(currentDebtUSD, rate, usdtRate),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentRed.withValues(alpha: 0.2),
                          foregroundColor: AppTheme.accentRed,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        child: const Text('Abonar Todo', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Pending Credit Invoices Selector (Optional)
                Builder(
                  builder: (context) {
                    final pendingSales = state.sales.where((s) {
                      final matchesCust = (s.customerId != null && s.customerId == widget.customer.id) ||
                          (s.customerRif != null && s.customerRif!.toLowerCase() == widget.customer.cedulaRif.toLowerCase());
                      return matchesCust && s.isCredit && !s.isVoided;
                    }).toList();

                    if (pendingSales.isEmpty) return const SizedBox.shrink();

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: DropdownButtonFormField<Sale?>(
                        initialValue: _selectedSale,
                        decoration: const InputDecoration(
                          labelText: 'Factura / Venta a Abonar',
                          prefixIcon: Icon(Icons.receipt_long, size: 20),
                          contentPadding: EdgeInsets.all(12),
                        ),
                        dropdownColor: AppTheme.surfaceDark,
                        items: [
                          const DropdownMenuItem<Sale?>(
                            value: null,
                            child: Text('Abono General al Saldo Deudor', style: TextStyle(fontSize: 13, color: Colors.white)),
                          ),
                          ...pendingSales.map((s) => DropdownMenuItem<Sale?>(
                            value: s,
                            child: Text(
                              '${s.invoiceNumber} - Total: ${CurrencyFormatter.formatUSD(s.totalUSD)}',
                              style: const TextStyle(fontSize: 13, color: Colors.white),
                            ),
                          )),
                        ],
                        onChanged: (sale) {
                          setState(() {
                            _selectedSale = sale;
                            if (sale != null) {
                              final targetUSD = sale.pendingCreditUSD > 0 ? sale.pendingCreditUSD : sale.totalUSD;
                              if (_activeMethod.isUSDT) {
                                _amountController.text = (targetUSD * rate / usdtRate).toStringAsFixed(2);
                              } else if (_activeMethod.isUSD) {
                                _amountController.text = targetUSD.toStringAsFixed(2);
                              } else {
                                _amountController.text = (targetUSD * rate).toStringAsFixed(2);
                              }
                            }
                          });
                        },
                      ),
                    );
                  },
                ),

                // Method info help card
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.primaryBlue.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: AppTheme.primaryBlue, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _getMethodHelpText(_activeMethod, usdtRate),
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Payment Method Selector
                DropdownButtonFormField<PaymentMethodType>(
                  initialValue: _activeMethod,
                  decoration: const InputDecoration(
                    labelText: 'Método de Pago *',
                    prefixIcon: Icon(Icons.credit_card, size: 20),
                    contentPadding: EdgeInsets.all(12),
                  ),
                  dropdownColor: AppTheme.surfaceDark,
                  items: availableMethods.map((method) {
                    return DropdownMenuItem<PaymentMethodType>(
                      value: method,
                      child: Text(
                        method.displayName,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Colors.white),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      _onMethodChanged(val, currentDebtUSD, rate, usdtRate);
                    }
                  },
                ),
                const SizedBox(height: 14),

                // Reference Number Field
                if (_activeMethod == PaymentMethodType.pagoMovil ||
                    _activeMethod == PaymentMethodType.puntoVenta ||
                    _activeMethod == PaymentMethodType.biopago ||
                    _activeMethod == PaymentMethodType.usdt) ...[
                  TextFormField(
                    controller: _referenceCtrl,
                    decoration: InputDecoration(
                      labelText: _activeMethod == PaymentMethodType.pagoMovil
                          ? 'Número de Referencia Bancaria (Obligatorio)'
                          : 'Número de Referencia / Comprobante (Opcional)',
                      hintText: 'Ej. 0928174',
                      prefixIcon: const Icon(Icons.pin, size: 20),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Amount Input Field
                TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: _activeMethod.isUSDT
                        ? 'Monto a Abonar en USDT *'
                        : _activeMethod.isUSD
                            ? 'Monto a Abonar en USD (\$) *'
                            : 'Monto a Abonar en Bolívares (Bs) *',
                    labelStyle: const TextStyle(fontSize: 14),
                    prefixIcon: Icon(
                      _activeMethod.isUSDT || _activeMethod.isUSD ? Icons.attach_money : Icons.account_balance_wallet,
                      size: 22,
                      color: _activeMethod.isUSDT || _activeMethod.isUSD ? AppTheme.accentGreen : AppTheme.accentAmber,
                    ),
                    helperText: _activeMethod.isUSDT
                        ? 'Tasa USDT: ${CurrencyFormatter.formatVES(usdtRate)} Bs/USDT'
                        : 'Tasa Oficial BCV: ${CurrencyFormatter.formatVES(rate)} Bs/\$',
                    contentPadding: const EdgeInsets.all(14),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return 'Requerido';
                    final n = double.tryParse(val.replaceAll(',', '.'));
                    if (n == null || n <= 0) return 'Monto inválido';
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                // Breakdown Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.cardDark,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.borderDark),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.calculate_outlined, size: 16, color: AppTheme.primaryBlue),
                          SizedBox(width: 6),
                          Text(
                            'DESGLOSE DEL MONTO INGRESADO',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Equiv. USD', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                              Text(
                                CurrencyFormatter.formatUSD(calculatedUSD),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppTheme.primaryBlue, fontFamily: 'monospace'),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Text('Equiv. USDT', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                              Text(
                                '${calculatedUSDT.toStringAsFixed(2)} USDT',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppTheme.accentGreen, fontFamily: 'monospace'),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('Equiv. VES', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                              Text(
                                CurrencyFormatter.formatVES(calculatedVES),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppTheme.accentAmber, fontFamily: 'monospace'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (calculatedUSD > 0) ...[
                        const Divider(height: 14, color: AppTheme.borderDark),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                if (remainingDebtUSD <= 0.001)
                                  const Icon(Icons.check_circle, size: 15, color: AppTheme.accentGreen),
                                if (remainingDebtUSD <= 0.001)
                                  const SizedBox(width: 4),
                                Text(
                                  remainingDebtUSD <= 0.001 ? '¡Deuda totalmente saldada!' : 'Saldo restante tras abono:',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: remainingDebtUSD <= 0.001 ? AppTheme.accentGreen : AppTheme.accentAmber,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '${CurrencyFormatter.formatUSD(remainingDebtUSD)} (${CurrencyFormatter.formatVES(remainingDebtVES)})',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: remainingDebtUSD <= 0.001 ? AppTheme.accentGreen : Colors.white,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                // VUELTO / CAMBIO A ENTREGAR (If customer paid more than debt)
                if (changeUSD > 0.0001) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppTheme.accentGreen.withValues(alpha: 0.22),
                          AppTheme.surfaceDark,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.accentGreen, width: 1.8),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.accentGreen.withValues(alpha: 0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppTheme.accentGreen.withValues(alpha: 0.25),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.currency_exchange, color: AppTheme.accentGreen, size: 18),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'CAMBIO / VUELTO A ENTREGAR',
                              style: TextStyle(
                                color: AppTheme.accentGreen,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppTheme.accentGreen,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'VUELTO',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceDark.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppTheme.borderDark),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('En Dólares (\$ USD)', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                                    const SizedBox(height: 2),
                                    Text(
                                      CurrencyFormatter.formatUSD(changeUSD),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceDark.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppTheme.borderDark),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('En Bolívares (Bs)', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                                    const SizedBox(height: 2),
                                    Text(
                                      CurrencyFormatter.formatVES(changeVES),
                                      style: const TextStyle(
                                        color: AppTheme.accentAmber,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (usdtRate > 0) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceDark.withValues(alpha: 0.8),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppTheme.borderDark),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('En USDT', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${changeUSDT.toStringAsFixed(2)} USDT',
                                        style: const TextStyle(
                                          color: AppTheme.accentGreen,
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                // Observaciones / Notas
                TextFormField(
                  controller: _notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Observaciones / Notas (Opcional)',
                    hintText: 'Ej. Abono parcial de deuda',
                    prefixIcon: Icon(Icons.edit_note, size: 20),
                    contentPadding: EdgeInsets.all(12),
                  ),
                ),
                const SizedBox(height: 20),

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
                      onPressed: () => _submit(calculatedUSD, calculatedVES, rate, currentDebtUSD),
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Procesar Abono'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentGreen,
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
