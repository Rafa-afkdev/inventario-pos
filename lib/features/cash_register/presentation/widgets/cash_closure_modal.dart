import 'package:flutter/material.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/calculations.dart';
import '../../../../main.dart';
import '../../../pos_billing/domain/entities/payment_line.dart';
import '../../domain/entities/cash_closure.dart';
import '../services/cash_closure_pdf.dart';

class CashClosureModal extends StatefulWidget {
  final Function(CashClosure closure)? onClosed;

  const CashClosureModal({
    super.key,
    this.onClosed,
  });

  @override
  State<CashClosureModal> createState() => _CashClosureModalState();
}

class _CashClosureModalState extends State<CashClosureModal> {
  final TextEditingController _initialCashUSDCtrl = TextEditingController(text: '0.00');
  final TextEditingController _initialCashVESCtrl = TextEditingController(text: '0.00');
  final TextEditingController _actualCashUSDCtrl = TextEditingController(text: '0.00');
  final TextEditingController _actualCashVESCtrl = TextEditingController(text: '0.00');
  final TextEditingController _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _actualCashUSDCtrl.addListener(_onInputsChanged);
    _actualCashVESCtrl.addListener(_onInputsChanged);
    _initialCashUSDCtrl.addListener(_onInputsChanged);
    _initialCashVESCtrl.addListener(_onInputsChanged);
  }

  @override
  void dispose() {
    _actualCashUSDCtrl.removeListener(_onInputsChanged);
    _actualCashVESCtrl.removeListener(_onInputsChanged);
    _initialCashUSDCtrl.removeListener(_onInputsChanged);
    _initialCashVESCtrl.removeListener(_onInputsChanged);
    _initialCashUSDCtrl.dispose();
    _initialCashVESCtrl.dispose();
    _actualCashUSDCtrl.dispose();
    _actualCashVESCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _onInputsChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final rate = state.config.exchangeRateVES;
    final now = DateTime.now();

    // Determine shift start: either last closure time or start of today
    final lastClosure = state.cashClosures.isNotEmpty ? state.cashClosures.first : null;
    final shiftOpenedAt = lastClosure?.closedAt ?? DateTime(now.year, now.month, now.day, 7, 0).toIso8601String();
    final shiftNumber = (lastClosure != null ? lastClosure.shiftNumber + 1 : 1);

    // Sales in current shift (not voided)
    final shiftSales = state.sales.where((s) {
      if (s.isVoided) return false;
      if (lastClosure == null) return true;
      return s.createdAt.compareTo(lastClosure.closedAt) > 0;
    }).toList();

    // Sales by method
    double salesEfectivoUSD = 0.0;
    double salesEfectivoVES = 0.0;
    double salesPagoMovilVES = 0.0;
    double salesPuntoVentaVES = 0.0;
    double salesBioPagoVES = 0.0;
    double salesCreditUSD = 0.0;

    for (final s in shiftSales) {
      for (final p in s.payments) {
        switch (p.method) {
          case PaymentMethodType.efectivoUSD:
            salesEfectivoUSD += p.amountUSD;
            break;
          case PaymentMethodType.usdt:
            salesEfectivoUSD += p.amountUSD;
            break;
          case PaymentMethodType.efectivoVES:
            salesEfectivoVES += Calculations.usdToVes(p.amountUSD, rate);
            break;
          case PaymentMethodType.pagoMovil:
            salesPagoMovilVES += Calculations.usdToVes(p.amountUSD, rate);
            break;
          case PaymentMethodType.puntoVenta:
            salesPuntoVentaVES += Calculations.usdToVes(p.amountUSD, rate);
            break;
          case PaymentMethodType.biopago:
            salesBioPagoVES += Calculations.usdToVes(p.amountUSD, rate);
            break;
          case PaymentMethodType.credito:
            salesCreditUSD += p.amountUSD;
            break;
        }
      }
    }

    final totalSalesUSD = shiftSales.fold<double>(0.0, (acc, s) => acc + s.totalUSD);
    final totalSalesVES = shiftSales.fold<double>(0.0, (acc, s) => acc + s.totalVES);

    // Customer payments (abonos) received in cash in this shift
    final shiftAbonos = state.customerPayments.where((ap) {
      if (lastClosure == null) return true;
      return ap.createdAt.compareTo(lastClosure.closedAt) > 0;
    }).toList();

    double customerAbonosCashUSD = 0.0;
    double customerAbonosCashVES = 0.0;
    for (final ap in shiftAbonos) {
      if (ap.paymentMethod.toLowerCase().contains('usd')) {
        customerAbonosCashUSD += ap.amountUSD;
      } else if (ap.paymentMethod.toLowerCase().contains('ves') || ap.paymentMethod.toLowerCase().contains('efectivo')) {
        customerAbonosCashVES += ap.amountVES;
      }
    }

    // Initial Cash
    final initialCashUSD = double.tryParse(_initialCashUSDCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final initialCashVES = double.tryParse(_initialCashVESCtrl.text.replaceAll(',', '.')) ?? 0.0;

    // Expected in Cash Drawer
    final expectedCashUSD = initialCashUSD + salesEfectivoUSD + customerAbonosCashUSD;
    final expectedCashVES = initialCashVES + salesEfectivoVES + customerAbonosCashVES;

    // Actual Physically Counted Cash
    final actualCashUSD = double.tryParse(_actualCashUSDCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final actualCashVES = double.tryParse(_actualCashVESCtrl.text.replaceAll(',', '.')) ?? 0.0;

    // Differences
    final diffUSD = actualCashUSD - expectedCashUSD;
    final diffVES = actualCashVES - expectedCashVES;

    CashClosure buildClosureObject() {
      return CashClosure(
        id: 'cierre-${now.millisecondsSinceEpoch}',
        shiftNumber: shiftNumber,
        openedAt: shiftOpenedAt,
        closedAt: now.toIso8601String(),
        cashierId: state.currentUser.id,
        cashierName: state.currentUser.name,
        initialCashUSD: initialCashUSD,
        initialCashVES: initialCashVES,
        salesCount: shiftSales.length,
        totalSalesUSD: totalSalesUSD,
        totalSalesVES: totalSalesVES,
        salesEfectivoUSD: salesEfectivoUSD,
        salesEfectivoVES: salesEfectivoVES,
        salesPagoMovilVES: salesPagoMovilVES,
        salesPuntoVentaVES: salesPuntoVentaVES,
        salesBioPagoVES: salesBioPagoVES,
        salesCreditUSD: salesCreditUSD,
        customerAbonosCashUSD: customerAbonosCashUSD,
        customerAbonosCashVES: customerAbonosCashVES,
        expectedCashUSD: expectedCashUSD,
        expectedCashVES: expectedCashVES,
        actualCashUSD: actualCashUSD,
        actualCashVES: actualCashVES,
        differenceUSD: diffUSD,
        differenceVES: diffVES,
        notes: _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null,
      );
    }

    final isMobile = MediaQuery.of(context).size.width < 700;

    return Dialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderDark),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 860,
          maxHeight: MediaQuery.of(context).size.height * 0.94,
        ),
        padding: EdgeInsets.all(isMobile ? 14 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.point_of_sale, color: AppTheme.primaryBlue, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMobile ? 'Arqueo de Caja #$shiftNumber' : 'Arqueo de Caja & Cierre de Turno #$shiftNumber',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Cajero: ${state.currentUser.name} • ${now.toIso8601String().split("T").first}',
                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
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
            const Divider(color: AppTheme.borderDark, height: 20),

            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Shift metrics bar
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryDark,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.borderDark),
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
                                        const Text('Apertura', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                        Text(shiftOpenedAt.split('.').first.replaceAll('T', ' '), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        const Text('Corte', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                        Text(now.toIso8601String().split('.').first.replaceAll('T', ' '), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.accentGreen)),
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
                                        const Text('Tickets', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                        Text('${shiftSales.length} ventas', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        const Text('Total Facturado', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                        Text(CurrencyFormatter.formatUSD(totalSalesUSD), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppTheme.accentGreen)),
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
                                      const Text('Apertura de Turno', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                      Text(
                                        shiftOpenedAt.split('.').first.replaceAll('T', ' '),
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Hora de Corte', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                      Text(
                                        now.toIso8601String().split('.').first.replaceAll('T', ' '),
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.accentGreen),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Tickets Procesados', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                      Text(
                                        '${shiftSales.length} ventas',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Total Facturado Turno', style: TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                                      Text(
                                        CurrencyFormatter.formatUSD(totalSalesUSD),
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppTheme.accentGreen),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 14),

                    // Section 1: Sales breakdown by payment method
                    const Text('Desglose de Ventas del Turno:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 8),

                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: isMobile ? 2 : 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: isMobile ? 1.7 : 2.2,
                      children: [
                        _buildMethodTile('Efectivo USD (\$)', CurrencyFormatter.formatUSD(salesEfectivoUSD), Icons.attach_money, AppTheme.accentGreen),
                        _buildMethodTile('Efectivo VES (Bs)', CurrencyFormatter.formatVES(salesEfectivoVES), Icons.money, AppTheme.accentAmber),
                        _buildMethodTile('Pago Móvil (Bs)', CurrencyFormatter.formatVES(salesPagoMovilVES), Icons.phone_android, AppTheme.primaryBlue),
                        _buildMethodTile('Punto de Venta (Bs)', CurrencyFormatter.formatVES(salesPuntoVentaVES), Icons.credit_card, Colors.purple),
                        _buildMethodTile('BioPago (Bs)', CurrencyFormatter.formatVES(salesBioPagoVES), Icons.fingerprint, Colors.teal),
                        _buildMethodTile('Ventas a Crédito (CxC)', CurrencyFormatter.formatUSD(salesCreditUSD), Icons.account_balance_wallet, Colors.orange),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Section 2: Cash Count Form (Arqueo Físico)
                    Container(
                      padding: EdgeInsets.all(isMobile ? 12 : 16),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryDark,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderDark, width: 1.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.inventory, color: AppTheme.accentAmber, size: 18),
                              SizedBox(width: 8),
                              Text(
                                'Conteo Físico de Efectivo en Gaveta / Caja',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Opening Float Inputs
                          if (isMobile)
                            Column(
                              children: [
                                TextFormField(
                                  controller: _initialCashUSDCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(
                                    labelText: 'Fondo Inicial Apertura (\$)',
                                    prefixText: '\$ ',
                                    isDense: true,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _initialCashVESCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(
                                    labelText: 'Fondo Inicial Apertura (Bs)',
                                    prefixText: 'Bs. ',
                                    isDense: true,
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _initialCashUSDCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(
                                      labelText: 'Fondo Inicial Apertura (\$)',
                                      prefixText: '\$ ',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _initialCashVESCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(
                                      labelText: 'Fondo Inicial Apertura (Bs)',
                                      prefixText: 'Bs. ',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 12),

                          // Physically Counted Cash Inputs
                          if (isMobile)
                            Column(
                              children: [
                                TextFormField(
                                  controller: _actualCashUSDCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.accentGreen),
                                  decoration: const InputDecoration(
                                    labelText: 'Efectivo Contado Físico (\$)',
                                    prefixText: '\$ ',
                                    helperText: 'Billetes contados \$',
                                    isDense: true,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _actualCashVESCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.accentAmber),
                                  decoration: const InputDecoration(
                                    labelText: 'Efectivo Contado Físico (Bs)',
                                    prefixText: 'Bs. ',
                                    helperText: 'Billetes contados Bs',
                                    isDense: true,
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _actualCashUSDCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.accentGreen),
                                    decoration: const InputDecoration(
                                      labelText: 'Efectivo Contado Físico (\$)',
                                      prefixText: '\$ ',
                                      helperText: 'Ingrese el total contado en billetes \$',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _actualCashVESCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.accentAmber),
                                    decoration: const InputDecoration(
                                      labelText: 'Efectivo Contado Físico (Bs)',
                                      prefixText: 'Bs. ',
                                      helperText: 'Ingrese el total contado en billetes Bs',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 14),

                          // Live Cash Reconciliation Banner
                          if (isMobile)
                            Column(
                              children: [
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceDark,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: diffUSD.abs() < 0.01
                                          ? AppTheme.accentGreen
                                          : diffUSD > 0
                                              ? AppTheme.primaryBlue
                                              : AppTheme.accentRed,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('CUADRE DE EFECTIVO USD (\$)', style: TextStyle(fontSize: 10, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 4),
                                      Text('Esperado: ${CurrencyFormatter.formatUSD(expectedCashUSD)}', style: const TextStyle(fontSize: 12, color: Colors.white)),
                                      Text('Contado: ${CurrencyFormatter.formatUSD(actualCashUSD)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 4),
                                      Text(
                                        diffUSD.abs() < 0.01
                                            ? '✓ CAJA CUADRADA (\$0.00)'
                                            : diffUSD > 0
                                                ? '+ SOBRANTE: ${CurrencyFormatter.formatUSD(diffUSD)}'
                                                : '- FALTANTE: ${CurrencyFormatter.formatUSD(diffUSD.abs())}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          color: diffUSD.abs() < 0.01
                                              ? AppTheme.accentGreen
                                              : diffUSD > 0
                                                  ? AppTheme.primaryBlue
                                                  : AppTheme.accentRed,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceDark,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: diffVES.abs() < 0.01
                                          ? AppTheme.accentGreen
                                          : diffVES > 0
                                              ? AppTheme.primaryBlue
                                              : AppTheme.accentRed,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('CUADRE DE EFECTIVO VES (Bs)', style: TextStyle(fontSize: 10, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 4),
                                      Text('Esperado: ${CurrencyFormatter.formatVES(expectedCashVES)}', style: const TextStyle(fontSize: 12, color: Colors.white)),
                                      Text('Contado: ${CurrencyFormatter.formatVES(actualCashVES)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 4),
                                      Text(
                                        diffVES.abs() < 0.01
                                            ? '✓ CAJA CUADRADA (Bs. 0,00)'
                                            : diffVES > 0
                                                ? '+ SOBRANTE: ${CurrencyFormatter.formatVES(diffVES)}'
                                                : '- FALTANTE: ${CurrencyFormatter.formatVES(diffVES.abs())}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          color: diffVES.abs() < 0.01
                                              ? AppTheme.accentGreen
                                              : diffVES > 0
                                                  ? AppTheme.primaryBlue
                                                  : AppTheme.accentRed,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              children: [
                                // Reconciliation USD
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceDark,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: diffUSD.abs() < 0.01
                                            ? AppTheme.accentGreen
                                            : diffUSD > 0
                                                ? AppTheme.primaryBlue
                                                : AppTheme.accentRed,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('CUADRE DE EFECTIVO USD (\$)', style: TextStyle(fontSize: 10, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 4),
                                        Text('Esperado: ${CurrencyFormatter.formatUSD(expectedCashUSD)}', style: const TextStyle(fontSize: 12, color: Colors.white)),
                                        Text('Contado: ${CurrencyFormatter.formatUSD(actualCashUSD)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 4),
                                        Text(
                                          diffUSD.abs() < 0.01
                                              ? '✓ CAJA CUADRADA (\$0.00)'
                                              : diffUSD > 0
                                                  ? '+ SOBRANTE: ${CurrencyFormatter.formatUSD(diffUSD)}'
                                                  : '- FALTANTE: ${CurrencyFormatter.formatUSD(diffUSD.abs())}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                            color: diffUSD.abs() < 0.01
                                                ? AppTheme.accentGreen
                                                : diffUSD > 0
                                                    ? AppTheme.primaryBlue
                                                    : AppTheme.accentRed,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),

                                // Reconciliation VES
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceDark,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: diffVES.abs() < 0.01
                                            ? AppTheme.accentGreen
                                            : diffVES > 0
                                                ? AppTheme.primaryBlue
                                                : AppTheme.accentRed,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('CUADRE DE EFECTIVO VES (Bs)', style: TextStyle(fontSize: 10, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 4),
                                        Text('Esperado: ${CurrencyFormatter.formatVES(expectedCashVES)}', style: const TextStyle(fontSize: 12, color: Colors.white)),
                                        Text('Contado: ${CurrencyFormatter.formatVES(actualCashVES)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 4),
                                        Text(
                                          diffVES.abs() < 0.01
                                              ? '✓ CAJA CUADRADA (Bs. 0,00)'
                                              : diffVES > 0
                                                  ? '+ SOBRANTE: ${CurrencyFormatter.formatVES(diffVES)}'
                                                  : '- FALTANTE: ${CurrencyFormatter.formatVES(diffVES.abs())}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                            color: diffVES.abs() < 0.01
                                                ? AppTheme.accentGreen
                                                : diffVES > 0
                                                    ? AppTheme.primaryBlue
                                                    : AppTheme.accentRed,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Observations
                    TextFormField(
                      controller: _notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Observaciones / Justificación de Cierre',
                        hintText: 'Ej. Turno cerrado sin novedades',
                        prefixIcon: Icon(Icons.note_alt_outlined, size: 20),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const Divider(color: AppTheme.borderDark, height: 20),

            // Footer Actions
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final closure = buildClosureObject();
                    await CashClosurePdfService.printClosureTicket(
                      closure: closure,
                      businessName: state.config.storeName,
                      businessRif: state.config.rif,
                      exchangeRate: rate,
                    );
                  },
                  icon: const Icon(Icons.print, size: 18),
                  label: const Text('Imprimir / Exportar PDF'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  ),
                ),
                const Spacer(),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
                  child: const Text('Cancelar'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () async {
                    final closure = buildClosureObject();
                    await state.saveCashClosure(closure);
                    if (widget.onClosed != null) widget.onClosed!(closure);

                    if (context.mounted) {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Arqueo de Turno #${closure.shiftNumber} guardado y cerrado exitosamente.'),
                          backgroundColor: AppTheme.accentGreen,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.check_circle),
                  label: const Text('Guardar y Cerrar Caja'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                    textStyle: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMethodTile(String title, String amount, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDark,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderDark),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: const TextStyle(fontSize: 10, color: AppTheme.textMuted), overflow: TextOverflow.ellipsis),
                Text(amount, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
