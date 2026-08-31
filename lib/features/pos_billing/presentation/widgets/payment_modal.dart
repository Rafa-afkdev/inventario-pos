import 'package:flutter/material.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/calculations.dart';
import '../../../customers/domain/entities/customer.dart';
import '../../domain/entities/cart_item.dart';
import '../../domain/entities/payment_line.dart';
import '../../domain/entities/sale.dart';

class PaymentModal extends StatefulWidget {
  final double totalUSD;
  final List<CartItem> cartItems;
  final Customer? customer;
  final Function(Sale) onCheckoutComplete;

  const PaymentModal({
    super.key,
    required this.totalUSD,
    required this.cartItems,
    this.customer,
    required this.onCheckoutComplete,
  });

  @override
  State<PaymentModal> createState() => _PaymentModalState();
}

class _PaymentModalState extends State<PaymentModal> {
  bool _isCreditSale = false;
  bool _showDownPaymentForm = false;
  Customer? _selectedCustomer;

  final List<PaymentLine> _paymentLines = [];
  PaymentMethodType _activeMethod = PaymentMethodType.pagoMovil;

  final _amountController = TextEditingController();
  final _refController = TextEditingController();

  String? _validationError;

  @override
  void initState() {
    super.initState();
    _selectedCustomer = widget.customer;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final state = AppStateProvider.of(context);
        final rate = state.config.exchangeRateVES;
        final usdtRate = state.config.exchangeRateUSDT > 0 ? state.config.exchangeRateUSDT : (rate * 1.18);
        final totalVES = Calculations.usdToVes(widget.totalUSD, rate);

        if (_activeMethod.isUSDT) {
          _amountController.text = (totalVES / usdtRate).toStringAsFixed(2);
        } else if (_activeMethod.isUSD) {
          _amountController.text = widget.totalUSD.toStringAsFixed(2);
        } else {
          _amountController.text = totalVES.toStringAsFixed(2);
        }
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _refController.dispose();
    super.dispose();
  }

  void _showCustomerPicker(BuildContext context, AppState state) {
    showDialog(
      context: context,
      builder: (ctx) {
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
                        IconButton(icon: const Icon(Icons.close, color: AppTheme.textMuted), onPressed: () => Navigator.pop(ctx)),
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
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 300),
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
                                  tileColor: isSel ? AppTheme.primaryBlue.withValues(alpha: 0.15) : null,
                                  leading: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: isSel ? AppTheme.primaryBlue : AppTheme.surfaceDark,
                                    child: Text(c.name.isNotEmpty ? c.name[0].toUpperCase() : '?', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  ),
                                  title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  subtitle: Text(
                                     c.creditLimitUSD > 0
                                         ? '${c.cedulaRif} • Crédito disp: ${CurrencyFormatter.formatUSD(c.availableCreditUSD)}'
                                         : c.cedulaRif,
                                     style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                   ),
                                  trailing: c.hasDebt
                                      ? Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(color: AppTheme.accentRed.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
                                          child: Text('Deuda: ${CurrencyFormatter.formatUSD(c.currentDebtUSD)}', style: const TextStyle(fontSize: 10, color: AppTheme.accentRed, fontWeight: FontWeight.bold)),
                                        )
                                      : null,
                                  onTap: () {
                                    setState(() {
                                      _selectedCustomer = c;
                                      _validationError = null;
                                    });
                                    Navigator.pop(ctx);
                                  },
                                );
                              },
                            ),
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

  void _addPaymentLine(double rate, double usdtRate) {
    setState(() => _validationError = null);
    final inputVal = double.tryParse(_amountController.text.replaceAll(',', '.'));
    if (inputVal == null || inputVal <= 0) {
      setState(() => _validationError = 'Por favor ingrese un monto válido mayor a 0.');
      return;
    }

    if (_activeMethod == PaymentMethodType.pagoMovil && _refController.text.trim().isEmpty) {
      setState(() => _validationError = 'El número de referencia es obligatorio para Pago Móvil.');
      return;
    }

    double amtUSD;
    double amtVES;
    double? amtUSDT;

    if (_activeMethod.isUSDT) {
      amtUSDT = inputVal;
      amtVES = amtUSDT * usdtRate;
      amtUSD = rate > 0 ? (amtVES / rate) : amtUSDT;
    } else if (_activeMethod.isUSD) {
      amtUSD = inputVal;
      amtVES = Calculations.usdToVes(amtUSD, rate);
      amtUSDT = usdtRate > 0 ? (amtVES / usdtRate) : amtUSD;
    } else {
      amtVES = inputVal;
      amtUSD = rate > 0 ? (amtVES / rate) : 0.0;
      amtUSDT = usdtRate > 0 ? (amtVES / usdtRate) : 0.0;
    }

    _paymentLines.add(
      PaymentLine(
        id: 'pay-${DateTime.now().millisecondsSinceEpoch}-${_paymentLines.length}',
        method: _activeMethod,
        amountUSD: amtUSD,
        amountVES: amtVES,
        amountUSDT: amtUSDT,
        referenceNumber: _refController.text.trim().isNotEmpty ? _refController.text.trim() : null,
      ),
    );

    // Auto recalculate remaining amount
    final totalPaid = _paymentLines.fold<double>(0.0, (acc, p) => acc + p.amountUSD);
    final remainingUSD = (widget.totalUSD - totalPaid).clamp(0.0, double.infinity);
    final remainingVES = Calculations.usdToVes(remainingUSD, rate);
    final remainingUSDT = usdtRate > 0 ? (remainingVES / usdtRate) : remainingUSD;

    if (_activeMethod.isUSDT) {
      _amountController.text = remainingUSDT.toStringAsFixed(2);
    } else if (_activeMethod.isUSD) {
      _amountController.text = remainingUSD.toStringAsFixed(2);
    } else {
      _amountController.text = remainingVES.toStringAsFixed(2);
    }
    _refController.clear();
    _validationError = null;
    setState(() {});
  }

  void _removePaymentLine(String id, double rate, double usdtRate) {
    _paymentLines.removeWhere((p) => p.id == id);
    final totalPaid = _paymentLines.fold<double>(0.0, (acc, p) => acc + p.amountUSD);
    final remainingUSD = (widget.totalUSD - totalPaid).clamp(0.0, double.infinity);
    final remainingVES = Calculations.usdToVes(remainingUSD, rate);
    final remainingUSDT = usdtRate > 0 ? (remainingVES / usdtRate) : remainingUSD;

    if (_activeMethod.isUSDT) {
      _amountController.text = remainingUSDT.toStringAsFixed(2);
    } else if (_activeMethod.isUSD) {
      _amountController.text = remainingUSD.toStringAsFixed(2);
    } else {
      _amountController.text = remainingVES.toStringAsFixed(2);
    }
    _validationError = null;
    setState(() {});
  }

  void _showEditPaymentDialog(PaymentLine line, double rate, double usdtRate) {
    PaymentMethodType editMethod = line.method;
    final editAmountController = TextEditingController(
      text: editMethod.isUSDT
          ? (line.amountUSDT ?? (line.amountVES / usdtRate)).toStringAsFixed(2)
          : editMethod.isUSD
              ? line.amountUSD.toStringAsFixed(2)
              : line.amountVES.toStringAsFixed(2),
    );
    final editRefController = TextEditingController(
      text: line.referenceNumber ?? '',
    );
    String? editError;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final entered = double.tryParse(editAmountController.text.replaceAll(',', '.')) ?? 0.0;
            double equivUSD = 0.0;
            double equivVES = 0.0;
            double equivUSDT = 0.0;

            if (editMethod.isUSDT) {
              equivUSDT = entered;
              equivVES = equivUSDT * usdtRate;
              equivUSD = rate > 0 ? (equivVES / rate) : equivUSDT;
            } else if (editMethod.isUSD) {
              equivUSD = entered;
              equivVES = Calculations.usdToVes(equivUSD, rate);
              equivUSDT = usdtRate > 0 ? (equivVES / usdtRate) : equivUSD;
            } else {
              equivVES = entered;
              equivUSD = rate > 0 ? (equivVES / rate) : 0.0;
              equivUSDT = usdtRate > 0 ? (equivVES / usdtRate) : 0.0;
            }

            final selectableMethods = PaymentMethodType.values.where((m) => m != PaymentMethodType.credito).toList();

            return Dialog(
              backgroundColor: AppTheme.surfaceDark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppTheme.borderDark),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.edit_note, color: AppTheme.primaryBlue, size: 24),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Editar Pago Registrado', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Colors.white)),
                                SizedBox(height: 2),
                                Text('Modifique el método, monto o referencia', style: TextStyle(color: AppTheme.textMuted, fontSize: 11)),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: AppTheme.textMuted, size: 20),
                            onPressed: () => Navigator.pop(dialogCtx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (editError != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: AppTheme.accentRed.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.accentRed.withValues(alpha: 0.4)),
                          ),
                          child: Text(editError!, style: const TextStyle(color: AppTheme.accentRed, fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ],
                      DropdownButtonFormField<PaymentMethodType>(
                        initialValue: editMethod,
                        decoration: const InputDecoration(
                          labelText: 'Método de Pago',
                          prefixIcon: Icon(Icons.credit_card, size: 18),
                          contentPadding: EdgeInsets.all(12),
                        ),
                        items: selectableMethods.map((method) {
                          return DropdownMenuItem<PaymentMethodType>(
                            value: method,
                            child: Text(method.displayName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() {
                              editMethod = val;
                              if (val.isUSDT) {
                                editAmountController.text = (line.amountUSDT ?? (line.amountVES / usdtRate)).toStringAsFixed(2);
                              } else if (val.isUSD) {
                                editAmountController.text = line.amountUSD.toStringAsFixed(2);
                              } else {
                                editAmountController.text = line.amountVES.toStringAsFixed(2);
                              }
                            });
                          }
                        },
                      ),
                      if (editMethod == PaymentMethodType.pagoMovil ||
                          editMethod == PaymentMethodType.puntoVenta ||
                          editMethod == PaymentMethodType.biopago ||
                          editMethod == PaymentMethodType.usdt) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: editRefController,
                          decoration: InputDecoration(
                            labelText: editMethod == PaymentMethodType.pagoMovil
                                ? 'Número de Referencia (Obligatorio)'
                                : 'Número de Referencia (Opcional)',
                            prefixIcon: const Icon(Icons.pin, size: 18),
                            contentPadding: const EdgeInsets.all(12),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: editAmountController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          labelText: editMethod.isUSDT
                              ? 'Monto en USDT'
                              : editMethod.isUSD
                                  ? 'Monto en USD (\$)'
                                  : 'Monto en Bolívares (Bs)',
                          prefixIcon: Icon(
                            editMethod.isUSDT || editMethod.isUSD ? Icons.attach_money : Icons.account_balance_wallet,
                            size: 20,
                            color: editMethod.isUSDT || editMethod.isUSD ? AppTheme.accentGreen : AppTheme.accentAmber,
                          ),
                          contentPadding: const EdgeInsets.all(12),
                        ),
                      ),
                      if (entered > 0) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: editMethod.isUSDT
                                ? AppTheme.accentGreen.withValues(alpha: 0.12)
                                : editMethod.isUSD
                                    ? AppTheme.accentAmber.withValues(alpha: 0.12)
                                    : AppTheme.accentGreen.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            editMethod.isUSDT
                                ? 'Equiv: ${CurrencyFormatter.formatVES(equivVES)} (Tasa: ${CurrencyFormatter.formatVES(usdtRate)} Bs/USDT) = ${CurrencyFormatter.formatUSD(equivUSD)} (BCV)'
                                : editMethod.isUSD
                                    ? 'Equiv: ${CurrencyFormatter.formatVES(equivVES)} (BCV) = ${equivUSDT.toStringAsFixed(2)} USDT'
                                    : 'Equiv: ${CurrencyFormatter.formatUSD(equivUSD)} (BCV) = ${equivUSDT.toStringAsFixed(2)} USDT',
                            style: TextStyle(
                              color: editMethod.isUSDT ? AppTheme.accentGreen : (editMethod.isUSD ? AppTheme.accentAmber : AppTheme.accentGreen),
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogCtx),
                            child: const Text('Cancelar', style: TextStyle(color: Colors.white, fontSize: 13)),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: () {
                              final val = double.tryParse(editAmountController.text.replaceAll(',', '.'));
                              if (val == null || val <= 0) {
                                setDialogState(() => editError = 'Ingrese un monto válido mayor a 0.');
                                return;
                              }
                              if (editMethod == PaymentMethodType.pagoMovil && editRefController.text.trim().isEmpty) {
                                setDialogState(() => editError = 'El número de referencia es obligatorio para Pago Móvil.');
                                return;
                              }

                              double newAmtUSD;
                              double newAmtVES;
                              double? newAmtUSDT;

                              if (editMethod.isUSDT) {
                                newAmtUSDT = val;
                                newAmtVES = newAmtUSDT * usdtRate;
                                newAmtUSD = rate > 0 ? (newAmtVES / rate) : newAmtUSDT;
                              } else if (editMethod.isUSD) {
                                newAmtUSD = val;
                                newAmtVES = Calculations.usdToVes(newAmtUSD, rate);
                                newAmtUSDT = usdtRate > 0 ? (newAmtVES / usdtRate) : newAmtUSD;
                              } else {
                                newAmtVES = val;
                                newAmtUSD = rate > 0 ? (newAmtVES / rate) : 0.0;
                                newAmtUSDT = usdtRate > 0 ? (newAmtVES / usdtRate) : 0.0;
                              }

                              final idx = _paymentLines.indexWhere((p) => p.id == line.id);
                              if (idx != -1) {
                                setState(() {
                                  _paymentLines[idx] = PaymentLine(
                                    id: line.id,
                                    method: editMethod,
                                    amountUSD: newAmtUSD,
                                    amountVES: newAmtVES,
                                    amountUSDT: newAmtUSDT,
                                    referenceNumber: editRefController.text.trim().isNotEmpty ? editRefController.text.trim() : null,
                                  );

                                  // Auto recalculate remaining amount
                                  final totalPaid = _paymentLines.fold<double>(0.0, (acc, p) => acc + p.amountUSD);
                                  final remainingUSD = (widget.totalUSD - totalPaid).clamp(0.0, double.infinity);
                                  final remainingVES = Calculations.usdToVes(remainingUSD, rate);
                                  final remainingUSDT = usdtRate > 0 ? (remainingVES / usdtRate) : remainingUSD;

                                  if (_activeMethod.isUSDT) {
                                    _amountController.text = remainingUSDT.toStringAsFixed(2);
                                  } else if (_activeMethod.isUSD) {
                                    _amountController.text = remainingUSD.toStringAsFixed(2);
                                  } else {
                                    _amountController.text = remainingVES.toStringAsFixed(2);
                                  }
                                  _validationError = null;
                                });
                              }
                              Navigator.pop(dialogCtx);
                            },
                            icon: const Icon(Icons.save, size: 16),
                            label: const Text('Guardar Cambios', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryBlue,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _processCheckout(AppState state) {
    setState(() => _validationError = null);
    final rate = state.config.exchangeRateVES;
    final totalPaidUSD = _paymentLines.fold<double>(0.0, (acc, p) => acc + p.amountUSD);
    final remainingUSD = (widget.totalUSD - totalPaidUSD).clamp(0.0, double.infinity);

    if (!_isCreditSale) {
      // Venta al contado: debe estar 100% cubierta
      if (remainingUSD > 0.01) {
        setState(() {
          _validationError = 'El cobro al contado debe estar 100% cubierto. Faltan ${CurrencyFormatter.formatUSD(remainingUSD)} por registrar.';
        });
        return;
      }
    } else {
      // Venta a crédito: requiere cliente registrado
      if (_selectedCustomer == null) {
        setState(() {
          _validationError = 'Para procesar una venta a crédito debe seleccionar un cliente registrado.';
        });
        return;
      }

      final creditAmount = remainingUSD;
      if (_selectedCustomer!.creditLimitUSD > 0 && creditAmount > _selectedCustomer!.availableCreditUSD + 0.01) {
        setState(() {
          _validationError = 'El monto a crédito (${CurrencyFormatter.formatUSD(creditAmount)}) excede el crédito disponible del cliente (${CurrencyFormatter.formatUSD(_selectedCustomer!.availableCreditUSD)}).';
        });
        return;
      }
    }

    final changeUSD = !_isCreditSale ? (totalPaidUSD - widget.totalUSD).clamp(0.0, double.infinity) : 0.0;
    final changeVES = Calculations.usdToVes(changeUSD, rate);
    final pendingCreditUSD = _isCreditSale ? remainingUSD : 0.0;

    final finalPayments = List<PaymentLine>.from(_paymentLines);
    if (_isCreditSale && remainingUSD > 0.001) {
      finalPayments.add(
        PaymentLine(
          id: 'cred-${DateTime.now().millisecondsSinceEpoch}',
          method: PaymentMethodType.credito,
          amountUSD: remainingUSD,
          amountVES: Calculations.usdToVes(remainingUSD, rate),
        ),
      );
    }

    final now = DateTime.now().toIso8601String();
    final sale = Sale(
      id: 'sale-${DateTime.now().millisecondsSinceEpoch}',
      invoiceNumber: 'FACT-${1000 + state.sales.length}',
      items: widget.cartItems.map((c) => SaleItem(
        productId: c.product.id,
        productName: c.product.name,
        quantity: c.quantity,
        unitPriceUSD: c.product.unitPriceUSD,
        vatPercentage: 16.0,
        subtotalUSD: c.subtotalUSD,
      )).toList(),
      totalUSD: widget.totalUSD,
      totalVES: Calculations.usdToVes(widget.totalUSD, rate),
      exchangeRate: rate,
      payments: finalPayments,
      changeUSD: changeUSD,
      changeVES: changeVES,
      cashierId: state.currentUser.id,
      cashierName: state.currentUser.name,
      createdAt: now,
      isVoided: false,
      customerId: _selectedCustomer?.id,
      customerName: _selectedCustomer?.name ?? 'Consumidor Final',
      customerRif: _selectedCustomer?.cedulaRif,
      isCredit: _isCreditSale,
      creditDueDate: null,
      pendingCreditUSD: pendingCreditUSD,
    );

    widget.onCheckoutComplete(sale);
    Navigator.pop(context);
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
        return 'Venta a crédito.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final rate = state.config.exchangeRateVES;
    final usdtRate = state.config.exchangeRateUSDT > 0 ? state.config.exchangeRateUSDT : (rate * 1.18);
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 768;

    final totalPaid = _paymentLines.fold<double>(0.0, (acc, p) => acc + p.amountUSD);
    final remainingUSD = (widget.totalUSD - totalPaid).clamp(0.0, double.infinity);
    final remainingVES = Calculations.usdToVes(remainingUSD, rate);
    final remainingUSDT = usdtRate > 0 ? (remainingVES / usdtRate) : remainingUSD;
    final changeUSD = (totalPaid - widget.totalUSD).clamp(0.0, double.infinity);
    final changeVES = Calculations.usdToVes(changeUSD, rate);

    final totalVES = Calculations.usdToVes(widget.totalUSD, rate);
    final totalUSDT = usdtRate > 0 ? (totalVES / usdtRate) : widget.totalUSD;

    final enteredInput = double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0.0;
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

    final canCheckoutContado = totalPaid >= widget.totalUSD - 0.01;
    final canCheckoutCredito = _selectedCustomer != null && (_selectedCustomer!.creditLimitUSD <= 0 || remainingUSD <= _selectedCustomer!.availableCreditUSD + 0.01);
    final canCheckout = _isCreditSale ? canCheckoutCredito : canCheckoutContado;

    // Filter available payment methods (No credit in payment methods)
    final availableMethods = PaymentMethodType.values.where((m) => m != PaymentMethodType.credito).toList();

    return Dialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderDark, width: 1.5),
      ),
      insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 20, vertical: isMobile ? 12 : 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isMobile ? double.infinity : 980,
          maxHeight: screenSize.height * 0.92,
        ),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 14 : 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. HEADER
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (_isCreditSale ? AppTheme.accentAmber : AppTheme.primaryBlue).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _isCreditSale ? Icons.assignment_outlined : Icons.point_of_sale,
                      color: _isCreditSale ? AppTheme.accentAmber : AppTheme.primaryBlue,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isCreditSale ? 'Procesar Venta a Crédito (CxC)' : 'Procesar Cobro de Venta (Contado)',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19, color: Colors.white),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isCreditSale ? 'Registro en cuenta corriente sin requerir pago previo' : 'Cobro inmediato multimoneda en divisas USD, USDT y Bolívares',
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: AppTheme.textMuted),
                    tooltip: 'Cerrar',
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 2. RADIO BUTTONS: TIPO DE VENTA (AL CONTADO vs A CRÉDITO)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.primaryDark,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderDark, width: 1.2),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.tune, size: 18, color: AppTheme.primaryBlue),
                    const SizedBox(width: 8),
                    const Text(
                      'Condición de Venta:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppTheme.textMuted),
                    ),
                    const SizedBox(width: 16),
                    // Option 1: Contado
                    InkWell(
                      onTap: () {
                        setState(() {
                          _isCreditSale = false;
                          _validationError = null;
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Radio<bool>(
                              value: false,
                              groupValue: _isCreditSale,
                              activeColor: AppTheme.primaryBlue,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _isCreditSale = val;
                                    _validationError = null;
                                  });
                                }
                              },
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Venta al Contado',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    // Option 2: Crédito
                    InkWell(
                      onTap: () {
                        setState(() {
                          _isCreditSale = true;
                          _showDownPaymentForm = false;
                          _amountController.clear();
                          _validationError = null;
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Radio<bool>(
                              value: true,
                              groupValue: _isCreditSale,
                              activeColor: AppTheme.accentAmber,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _isCreditSale = val;
                                    _showDownPaymentForm = false;
                                    _amountController.clear();
                                    _validationError = null;
                                  });
                                }
                              },
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Venta a Crédito (CxC)',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 3. SCROLLABLE BODY
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Validation error banner
                      if (_validationError != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppTheme.accentRed.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.accentRed.withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: AppTheme.accentRed, size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _validationError!,
                                  style: const TextStyle(color: AppTheme.accentRed, fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, color: AppTheme.accentRed, size: 18),
                                onPressed: () => setState(() => _validationError = null),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Invoice Totals Card (USD / USDT / VES)
                      Card(
                        color: AppTheme.primaryDark,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: AppTheme.borderDark, width: 1.5),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  // 1. USD
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Row(
                                        children: [
                                          Text('TOTAL FACTURA (USD)', style: TextStyle(color: AppTheme.textMuted, fontSize: 11.5, fontWeight: FontWeight.bold)),
                                          SizedBox(width: 4),
                                          Icon(Icons.attach_money, size: 15, color: AppTheme.primaryBlue),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        CurrencyFormatter.formatUSD(widget.totalUSD),
                                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 26, color: AppTheme.primaryBlue, fontFamily: 'monospace'),
                                      ),
                                    ],
                                  ),

                                  // 2. USDT
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppTheme.accentGreen.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.3)),
                                        ),
                                        child: Text(
                                          'Tasa USDT: ${CurrencyFormatter.formatVES(usdtRate)}',
                                          style: const TextStyle(color: AppTheme.accentGreen, fontWeight: FontWeight.bold, fontSize: 11),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${totalUSDT.toStringAsFixed(2)} USDT',
                                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: AppTheme.accentGreen, fontFamily: 'monospace'),
                                      ),
                                    ],
                                  ),

                                  // 3. VES
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppTheme.accentAmber.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: AppTheme.accentAmber.withValues(alpha: 0.3)),
                                        ),
                                        child: Text(
                                          'Tasa BCV: ${CurrencyFormatter.formatVES(rate)}',
                                          style: const TextStyle(color: AppTheme.accentAmber, fontWeight: FontWeight.bold, fontSize: 11),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        CurrencyFormatter.formatVES(totalVES),
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 22, color: AppTheme.accentAmber, fontFamily: 'monospace'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const Divider(height: 20),
                              Row(
                                children: [
                                  Icon(Icons.person, size: 22, color: _selectedCustomer != null ? AppTheme.primaryBlue : AppTheme.textMuted),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _selectedCustomer != null
                                              ? 'Cliente: ${_selectedCustomer!.name} (${_selectedCustomer!.cedulaRif})'
                                              : 'Cliente: Consumidor Final (Venta Rápida de Contado)',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: _selectedCustomer != null ? Colors.white : AppTheme.textMuted,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (_selectedCustomer?.phone != null && _selectedCustomer!.phone!.isNotEmpty)
                                          Text('Teléfono: ${_selectedCustomer!.phone}', style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                                      ],
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => _showCustomerPicker(context, state),
                                    icon: const Icon(Icons.person_search, size: 16),
                                    label: Text(
                                      _selectedCustomer != null ? 'Cambiar Cliente' : 'Asignar Cliente',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppTheme.primaryBlue,
                                      backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.12),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // === VIEW SPECIFIC CONTENT: CREDIT vs CASH ===
                      if (_isCreditSale) ...[
                        // CREDIT CONFIGURATION CARD
                        if (_selectedCustomer == null)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppTheme.accentRed.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.accentRed.withValues(alpha: 0.4), width: 1.5),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded, color: AppTheme.accentRed, size: 28),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Se requiere un Cliente Registrado',
                                        style: TextStyle(color: AppTheme.accentRed, fontSize: 14, fontWeight: FontWeight.bold),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Para vender a crédito debe seleccionar un cliente en el botón superior o buscarlo ahora.',
                                        style: TextStyle(color: Colors.white70, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () => _showCustomerPicker(context, state),
                                  icon: const Icon(Icons.search, size: 16),
                                  label: const Text('Buscar Cliente', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.accentRed,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppTheme.accentAmber.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.accentAmber.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accentAmber.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.assignment_turned_in, color: AppTheme.accentAmber, size: 24),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Venta a Crédito en Cuenta Corriente (CxC)',
                                        style: TextStyle(color: AppTheme.accentAmber, fontWeight: FontWeight.bold, fontSize: 13.5),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _paymentLines.isEmpty
                                            ? 'El monto total de ${CurrencyFormatter.formatUSD(remainingUSD)} se cargará directamente a la cuenta del cliente.'
                                            : 'Se cargará el saldo restante de ${CurrencyFormatter.formatUSD(remainingUSD)} a crédito tras el abono.',
                                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      CurrencyFormatter.formatUSD(remainingUSD),
                                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppTheme.accentAmber, fontFamily: 'monospace'),
                                    ),
                                    Text(
                                      '${(remainingVES / usdtRate).toStringAsFixed(2)} USDT  •  ${CurrencyFormatter.formatVES(remainingVES)}',
                                      style: const TextStyle(fontSize: 11, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 14),

                        // Expandable Down Payment Section
                        InkWell(
                          onTap: () {
                            setState(() {
                              _showDownPaymentForm = !_showDownPaymentForm;
                              if (_showDownPaymentForm && _amountController.text.isEmpty) {
                                _amountController.text = remainingUSD.toStringAsFixed(2);
                              }
                            });
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryDark,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.borderDark),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _showDownPaymentForm ? Icons.remove_circle_outline : Icons.add_circle_outline,
                                  color: AppTheme.primaryBlue,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _showDownPaymentForm
                                        ? 'Ocultar formulario de abono inicial'
                                        : '¿El cliente dejará un abono inicial hoy? (Opcional - Clic aquí para registrar)',
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white),
                                  ),
                                ),
                                Icon(
                                  _showDownPaymentForm ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                                  color: AppTheme.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // STATUS BANNER & SUMMARY COUNTERS (When in Contado Mode)
                      if (!_isCreditSale) ...[
                        // Status Summary Banner for Contado
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: canCheckoutContado
                                ? AppTheme.accentGreen.withValues(alpha: 0.12)
                                : AppTheme.accentAmber.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: canCheckoutContado
                                  ? AppTheme.accentGreen.withValues(alpha: 0.4)
                                  : AppTheme.accentAmber.withValues(alpha: 0.4),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                canCheckoutContado ? Icons.check_circle : Icons.pending_actions,
                                color: canCheckoutContado ? AppTheme.accentGreen : AppTheme.accentAmber,
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      canCheckoutContado
                                          ? 'COBRO COMPLETO - Factura 100% Cubierta'
                                          : 'PENDIENTE POR REGISTRAR PAGO',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                        color: canCheckoutContado ? AppTheme.accentGreen : AppTheme.accentAmber,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      canCheckoutContado
                                          ? (changeUSD > 0
                                              ? 'Cambio / Vuelto a entregar: ${CurrencyFormatter.formatUSD(changeUSD)} (${CurrencyFormatter.formatVES(changeVES)})'
                                              : 'Monto exacto registrado. Puede procesar la venta.')
                                          : 'Faltan ${CurrencyFormatter.formatUSD(remainingUSD)} (${remainingUSDT.toStringAsFixed(2)} USDT / ${CurrencyFormatter.formatVES(remainingVES)}) por ingresar.',
                                      style: const TextStyle(fontSize: 12.5, color: Colors.white70),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Summary Counters
                        Row(
                          children: [
                            // Total Cubierto
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryDark,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppTheme.borderDark),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Total Cubierto', style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    Text(
                                      CurrencyFormatter.formatUSD(totalPaid),
                                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: Colors.white, fontFamily: 'monospace'),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      CurrencyFormatter.formatVES(Calculations.usdToVes(totalPaid, rate)),
                                      style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),

                            // Resta por Cubrir (Faltante)
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: remainingUSD > 0 ? AppTheme.accentAmber.withValues(alpha: 0.1) : AppTheme.primaryDark,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: remainingUSD > 0 ? AppTheme.accentAmber.withValues(alpha: 0.4) : AppTheme.borderDark),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      remainingUSD > 0 ? 'Faltante por Cubrir' : 'Resta por Cubrir',
                                      style: TextStyle(
                                        color: remainingUSD > 0 ? AppTheme.accentAmber : AppTheme.textMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      remainingUSD <= 0 ? '\$0.00' : CurrencyFormatter.formatUSD(remainingUSD),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 17,
                                        color: remainingUSD > 0 ? AppTheme.accentAmber : AppTheme.textMuted,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      remainingUSD <= 0
                                          ? '¡Factura 100% cubierta!'
                                          : '${remainingUSDT.toStringAsFixed(2)} USDT  •  ${CurrencyFormatter.formatVES(remainingVES)}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: remainingUSD > 0 ? AppTheme.accentAmber : AppTheme.accentGreen,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),

                            // Cambio / Vuelto a entregar
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: changeUSD > 0 ? AppTheme.accentGreen.withValues(alpha: 0.12) : AppTheme.primaryDark,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: changeUSD > 0 ? AppTheme.accentGreen.withValues(alpha: 0.5) : AppTheme.borderDark),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      changeUSD > 0 ? 'Vuelto a Entregar' : 'Cambio / Vuelto',
                                      style: TextStyle(
                                        color: changeUSD > 0 ? AppTheme.accentGreen : AppTheme.textMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      changeUSD <= 0 ? '\$0.00' : CurrencyFormatter.formatUSD(changeUSD),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 17,
                                        color: changeUSD > 0 ? AppTheme.accentGreen : AppTheme.textMuted,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      changeUSD <= 0
                                          ? 'Sin vuelto pendiente'
                                          : '${CurrencyFormatter.formatVES(changeVES)}  •  ${(changeVES / usdtRate).toStringAsFixed(2)} USDT',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: changeUSD > 0 ? AppTheme.accentGreen : AppTheme.textMuted,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],

                      // PAYMENTS LIST
                      if (_paymentLines.isNotEmpty) ...[
                        Text(
                          _isCreditSale ? 'ABONOS INICIALES REGISTRADOS' : 'PAGOS REGISTRADOS EN ESTA FACTURA',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryBlue),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: AppTheme.primaryDark,
                            border: Border.all(color: AppTheme.borderDark),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            children: [
                              for (int i = 0; i < _paymentLines.length; i++) ...[
                                if (i > 0) const Divider(height: 1, color: AppTheme.borderDark),
                                ListTile(
                                  dense: true,
                                  onTap: () => _showEditPaymentDialog(_paymentLines[i], rate, usdtRate),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                                  leading: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(color: AppTheme.surfaceDark, borderRadius: BorderRadius.circular(6)),
                                    child: Icon(
                                      _paymentLines[i].method == PaymentMethodType.usdt
                                          ? Icons.currency_exchange
                                          : _paymentLines[i].method.isUSD
                                              ? Icons.attach_money
                                              : Icons.account_balance_wallet,
                                      size: 18,
                                      color: _paymentLines[i].method == PaymentMethodType.usdt || _paymentLines[i].method.isUSD
                                          ? AppTheme.accentGreen
                                          : AppTheme.accentAmber,
                                    ),
                                  ),
                                  title: Text(_paymentLines[i].method.displayName, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                                  subtitle: Text(
                                    _paymentLines[i].referenceNumber != null
                                        ? 'Ref: ${_paymentLines[i].referenceNumber}'
                                        : 'Pago directo',
                                    style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          if (_paymentLines[i].method == PaymentMethodType.usdt) ...[
                                            Text(
                                              '${(_paymentLines[i].amountUSDT ?? (_paymentLines[i].amountVES / usdtRate)).toStringAsFixed(2)} USDT',
                                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppTheme.accentGreen, fontFamily: 'monospace'),
                                            ),
                                            Text(
                                              CurrencyFormatter.formatVES(_paymentLines[i].amountVES),
                                              style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                            ),
                                          ] else if (_paymentLines[i].method.isUSD) ...[
                                            Text(
                                              CurrencyFormatter.formatUSD(_paymentLines[i].amountUSD),
                                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue, fontFamily: 'monospace'),
                                            ),
                                            Text(
                                              CurrencyFormatter.formatVES(_paymentLines[i].amountVES),
                                              style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                            ),
                                          ] else ...[
                                            Text(
                                              CurrencyFormatter.formatVES(_paymentLines[i].amountVES),
                                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppTheme.accentAmber, fontFamily: 'monospace'),
                                            ),
                                            Text(
                                              CurrencyFormatter.formatUSD(_paymentLines[i].amountUSD),
                                              style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(width: 6),
                                      IconButton(
                                        icon: const Icon(Icons.edit_outlined, color: AppTheme.primaryBlue, size: 20),
                                        tooltip: 'Editar este pago',
                                        onPressed: () => _showEditPaymentDialog(_paymentLines[i], rate, usdtRate),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 20),
                                        tooltip: 'Quitar este pago',
                                        onPressed: () => _removePaymentLine(_paymentLines[i].id, rate, usdtRate),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // ADD PAYMENT SECTION (Always shown in Contado mode; shown conditionally in Credito mode)
                      if (!_isCreditSale || _showDownPaymentForm) ...[
                        Text(
                          _isCreditSale ? 'REGISTRAR ABONO INICIAL' : 'REGISTRAR MÉTODO Y MONTO DE PAGO',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryBlue),
                        ),
                        const SizedBox(height: 8),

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
                        const SizedBox(height: 12),

                        DropdownButtonFormField<PaymentMethodType>(
                          initialValue: _activeMethod,
                          decoration: const InputDecoration(
                            labelText: 'Método de Pago',
                            prefixIcon: Icon(Icons.credit_card, size: 20),
                            contentPadding: EdgeInsets.all(12),
                          ),
                          items: availableMethods.map((method) {
                            return DropdownMenuItem<PaymentMethodType>(
                              value: method,
                              child: Text(method.displayName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _activeMethod = val;
                                if (val.isUSDT) {
                                  _amountController.text = remainingUSDT.toStringAsFixed(2);
                                } else if (val.isUSD) {
                                  _amountController.text = remainingUSD.toStringAsFixed(2);
                                } else {
                                  _amountController.text = remainingVES.toStringAsFixed(2);
                                }
                              });
                            }
                          },
                        ),

                        if (_activeMethod == PaymentMethodType.pagoMovil ||
                            _activeMethod == PaymentMethodType.puntoVenta ||
                            _activeMethod == PaymentMethodType.biopago ||
                            _activeMethod == PaymentMethodType.usdt) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _refController,
                            decoration: InputDecoration(
                              labelText: _activeMethod == PaymentMethodType.pagoMovil
                                  ? 'Número de Referencia Bancaria (Obligatorio)'
                                  : 'Número de Referencia / Comprobante (Opcional)',
                              prefixIcon: const Icon(Icons.pin, size: 20),
                              contentPadding: const EdgeInsets.all(12),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),

                        // Amount Input & Button
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 6,
                              child: TextFormField(
                                controller: _amountController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: _activeMethod.isUSDT
                                      ? 'Monto en USDT'
                                      : _activeMethod.isUSD
                                          ? 'Monto en USD (\$)'
                                          : 'Monto en Bolívares (Bs)',
                                  labelStyle: const TextStyle(fontSize: 14),
                                  prefixIcon: Icon(
                                    _activeMethod.isUSDT || _activeMethod.isUSD ? Icons.attach_money : Icons.account_balance_wallet,
                                    size: 22,
                                    color: _activeMethod.isUSDT || _activeMethod.isUSD ? AppTheme.accentGreen : AppTheme.accentAmber,
                                  ),
                                  contentPadding: const EdgeInsets.all(14),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 4,
                              child: SizedBox(
                                height: 52,
                                child: ElevatedButton.icon(
                                  onPressed: () => _addPaymentLine(rate, usdtRate),
                                  icon: const Icon(Icons.add_circle, size: 20),
                                  label: Text(
                                    _isCreditSale ? 'AGREGAR ABONO' : 'AGREGAR PAGO',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.primaryBlue,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (enteredInput > 0) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryDark,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: (_activeMethod.isUSDT
                                        ? AppTheme.accentGreen
                                        : _activeMethod.isUSD
                                            ? AppTheme.primaryBlue
                                            : AppTheme.accentAmber)
                                    .withValues(alpha: 0.5),
                                width: 1.5,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Header row
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.calculate_outlined,
                                          size: 18,
                                          color: _activeMethod.isUSDT
                                              ? AppTheme.accentGreen
                                              : _activeMethod.isUSD
                                                  ? AppTheme.primaryBlue
                                                  : AppTheme.accentAmber,
                                        ),
                                        const SizedBox(width: 8),
                                        const Text(
                                          'DESGLOSE DEL MONTO INGRESADO',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70),
                                        ),
                                      ],
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppTheme.surfaceDark,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: AppTheme.borderDark),
                                      ),
                                      child: Text(
                                        _activeMethod.isUSDT
                                            ? 'Tasa USDT: ${CurrencyFormatter.formatVES(usdtRate)}'
                                            : 'Tasa BCV: ${CurrencyFormatter.formatVES(rate)}',
                                        style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                // Currency breakdown chips
                                Row(
                                  children: [
                                    // USD
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryBlue.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text('Dólares (\$):', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                                            const SizedBox(height: 2),
                                            Text(
                                              CurrencyFormatter.formatUSD(calculatedUSD),
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.primaryBlue, fontFamily: 'monospace'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // USDT
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: AppTheme.accentGreen.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text('USDT / Crypto:', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${calculatedUSDT.toStringAsFixed(2)} USDT',
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.accentGreen, fontFamily: 'monospace'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // VES
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: AppTheme.accentAmber.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text('Bolívares (Bs):', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                                            const SizedBox(height: 2),
                                            Text(
                                              CurrencyFormatter.formatVES(calculatedVES),
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.accentAmber, fontFamily: 'monospace'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                // Dynamic impact: Faltante vs Vuelto
                                Builder(
                                  builder: (context) {
                                    final newTotalPaid = totalPaid + calculatedUSD;
                                    final diffUSD = widget.totalUSD - newTotalPaid;
                                    final diffVES = Calculations.usdToVes(diffUSD.abs(), rate);
                                    final diffUSDT = usdtRate > 0 ? (diffVES / usdtRate) : diffUSD.abs();

                                    if (diffUSD > 0.005) {
                                      // Faltante
                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: AppTheme.accentAmber.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: AppTheme.accentAmber.withValues(alpha: 0.4)),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.pending, color: AppTheme.accentAmber, size: 20),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'FALTANTE POR CUBRIR: Faltarán ${CurrencyFormatter.formatUSD(diffUSD)}  •  ${diffUSDT.toStringAsFixed(2)} USDT  •  ${CurrencyFormatter.formatVES(diffVES)}',
                                                style: const TextStyle(color: AppTheme.accentAmber, fontWeight: FontWeight.bold, fontSize: 12.5),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    } else if (diffUSD.abs() <= 0.005) {
                                      // Exacto
                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: AppTheme.accentGreen.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.4)),
                                        ),
                                        child: const Row(
                                          children: [
                                            Icon(Icons.check_circle, color: AppTheme.accentGreen, size: 20),
                                            SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'PAGO EXACTO: Este monto cubre el 100% de la factura (Sin vuelto ni faltante)',
                                                style: TextStyle(color: AppTheme.accentGreen, fontWeight: FontWeight.bold, fontSize: 12.5),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    } else {
                                      // Vuelto
                                      final vueltoUSD = diffUSD.abs();
                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: AppTheme.accentGreen.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.5)),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.monetization_on, color: AppTheme.accentGreen, size: 20),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'VUELTO / CAMBIO A ENTREGAR: ${CurrencyFormatter.formatUSD(vueltoUSD)} USD  •  ${CurrencyFormatter.formatVES(diffVES)}  •  ${diffUSDT.toStringAsFixed(2)} USDT',
                                                style: const TextStyle(color: AppTheme.accentGreen, fontWeight: FontWeight.bold, fontSize: 12.5),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 4. ACTIONS FOOTER
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar', style: TextStyle(color: Colors.white, fontSize: 14)),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: canCheckout ? () => _processCheckout(state) : null,
                    icon: Icon(_isCreditSale ? Icons.assignment_turned_in : Icons.check_circle, size: 20),
                    label: Text(
                      _isCreditSale ? 'PROCESAR VENTA A CRÉDITO' : 'PROCESAR Y FINALIZAR COBRO',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isCreditSale ? AppTheme.accentAmber : AppTheme.accentGreen,
                      foregroundColor: _isCreditSale ? Colors.black : Colors.white,
                      disabledBackgroundColor: AppTheme.surfaceDark,
                      disabledForegroundColor: AppTheme.textMuted,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
