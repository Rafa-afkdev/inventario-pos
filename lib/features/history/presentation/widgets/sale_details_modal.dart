import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../main.dart';
import '../../../pos_billing/domain/entities/payment_line.dart';
import '../../../pos_billing/domain/entities/sale.dart';
import '../../../pos_billing/presentation/widgets/receipt_modal.dart';

class SaleDetailsModal extends StatelessWidget {
  final Sale sale;
  final VoidCallback? onVoidRequested;

  const SaleDetailsModal({
    super.key,
    required this.sale,
    this.onVoidRequested,
  });

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 750;
    final rate = sale.exchangeRate > 0 ? sale.exchangeRate : state.config.exchangeRateVES;

    DateTime? parsedDate;
    try {
      parsedDate = DateTime.parse(sale.createdAt);
    } catch (_) {
      parsedDate = DateTime.now();
    }
    final formattedDate = DateFormat('dd/MM/yyyy hh:mm a').format(parsedDate);

    // Identify customer and current debt
    final customer = state.customers.where((c) {
      if (sale.customerId != null && sale.customerId!.isNotEmpty && c.id == sale.customerId) {
        return true;
      }
      if (sale.customerRif != null && sale.customerRif!.isNotEmpty && c.cedulaRif.toLowerCase() == sale.customerRif!.toLowerCase()) {
        return true;
      }
      return false;
    }).firstOrNull;

    // Payments calculations
    final creditPaymentLine = sale.payments.where((p) => p.method == PaymentMethodType.credito).toList();
    final totalCreditUSD = creditPaymentLine.fold(0.0, (sum, p) => sum + p.amountUSD);
    final isCreditSale = sale.isCredit || totalCreditUSD > 0.001 || sale.pendingCreditUSD > 0.001;

    final immediatePaidUSD = sale.payments
        .where((p) => p.method != PaymentMethodType.credito)
        .fold(0.0, (sum, p) => sum + p.amountUSD);
    final immediatePaidVES = immediatePaidUSD * rate;

    final creditFinancedUSD = totalCreditUSD > 0.001
        ? totalCreditUSD
        : (sale.pendingCreditUSD > 0.001
            ? sale.pendingCreditUSD
            : (isCreditSale ? (sale.totalUSD - immediatePaidUSD).clamp(0.0, double.infinity) : 0.0));
    final creditFinancedVES = creditFinancedUSD * rate;

    // Check specific abonos/payments made towards this invoice
    final invoicePayments = state.customerPayments
        .where((p) => (p.saleInvoiceNumber != null && (p.saleInvoiceNumber == sale.invoiceNumber || p.saleInvoiceNumber == sale.id)))
        .fold(0.0, (sum, p) => sum + p.amountUSD);

    final invoicePendingUSD = isCreditSale ? (creditFinancedUSD - invoicePayments).clamp(0.0, double.infinity) : 0.0;
    final invoicePendingVES = invoicePendingUSD * rate;

    final bool hasPendingDebt = isCreditSale && invoicePendingUSD > 0.001;

    return Dialog(
      backgroundColor: const Color(0xFF131826),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppTheme.borderDark.withValues(alpha: 0.8), width: 1.5),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: isDesktop ? 840 : 540,
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        padding: EdgeInsets.all(isDesktop ? 26 : 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ================================================================
            // HEADER PRINCIPAL
            // ================================================================
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: sale.isVoided
                        ? AppTheme.accentRed.withValues(alpha: 0.18)
                        : AppTheme.primaryBlue.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: sale.isVoided
                          ? AppTheme.accentRed.withValues(alpha: 0.5)
                          : AppTheme.primaryBlue.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Icon(
                    sale.isVoided ? Icons.cancel_outlined : Icons.receipt_long,
                    color: sale.isVoided ? AppTheme.accentRed : AppTheme.primaryBlue,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Factura ${sale.invoiceNumber}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: sale.isVoided
                                  ? AppTheme.accentRed.withValues(alpha: 0.2)
                                  : AppTheme.accentGreen.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: sale.isVoided ? AppTheme.accentRed : AppTheme.accentGreen,
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  sale.isVoided ? Icons.close : Icons.check_circle,
                                  size: 13,
                                  color: sale.isVoided ? AppTheme.accentRed : AppTheme.accentGreen,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  sale.isVoided ? 'FACTURA ANULADA' : 'FACTURA ACTIVA',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: sale.isVoided ? AppTheme.accentRed : AppTheme.accentGreen,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 14,
                        runSpacing: 4,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.calendar_today_outlined, size: 14, color: AppTheme.textMuted),
                              const SizedBox(width: 5),
                              Text(
                                formattedDate,
                                style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.person_outline, size: 15, color: AppTheme.textMuted),
                              const SizedBox(width: 5),
                              Text(
                                'Cajero: ${sale.cashierName}',
                                style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.currency_exchange, size: 14, color: AppTheme.accentAmber),
                              const SizedBox(width: 5),
                              Text(
                                'Tasa BCV: ${CurrencyFormatter.formatVES(rate)} Bs/\$',
                                style: const TextStyle(fontSize: 12.5, color: AppTheme.accentAmber, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppTheme.textMuted, size: 24),
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Cerrar ventana',
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: AppTheme.borderDark, height: 1),
            const SizedBox(height: 16),

            // ================================================================
            // CONTENIDO SCROLLABLE PRINCIPAL
            // ================================================================
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // --------------------------------------------------------
                    // TARJETA DE CLIENTE
                    // --------------------------------------------------------
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B2234),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderDark),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.25),
                            child: const Icon(Icons.person, color: AppTheme.primaryBlue, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      sale.customerName?.isNotEmpty == true ? sale.customerName! : 'Consumidor Final (Cliente General)',
                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                                    if (customer != null) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryBlue.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: const Text(
                                          'Registrado',
                                          style: TextStyle(fontSize: 10, color: AppTheme.primaryBlue, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    Text(
                                      'C.I. / RIF: ${sale.customerRif?.isNotEmpty == true ? sale.customerRif! : 'No registrado'}',
                                      style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                                    ),
                                    if (customer?.phone != null && customer!.phone!.isNotEmpty) ...[
                                      const SizedBox(width: 12),
                                      Text(
                                        '•  Tel: ${customer.phone}',
                                        style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Builder(
                            builder: (context) {
                              final displayDebt = (customer?.currentDebtUSD != null && customer!.currentDebtUSD > 0.001)
                                  ? customer.currentDebtUSD
                                  : (hasPendingDebt ? invoicePendingUSD : 0.0);
                              final hasAnyDebt = displayDebt > 0.001;

                              if (customer == null && !hasPendingDebt) return const SizedBox.shrink();

                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: hasAnyDebt
                                      ? AppTheme.accentRed.withValues(alpha: 0.15)
                                      : AppTheme.accentGreen.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: hasAnyDebt
                                        ? AppTheme.accentRed.withValues(alpha: 0.4)
                                        : AppTheme.accentGreen.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      hasAnyDebt ? 'Saldo Deudor Pendiente' : 'Estado en CxC',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: hasAnyDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      hasAnyDebt ? CurrencyFormatter.formatUSD(displayDebt) : 'Al Día (\$0.00)',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: hasAnyDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // --------------------------------------------------------
                    // SECCIÓN 1: PRODUCTOS COMPRADOS
                    // --------------------------------------------------------
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.shopping_bag_outlined, size: 18, color: AppTheme.primaryBlue),
                            SizedBox(width: 8),
                            Text(
                              '1. PRODUCTOS QUE SE LLEVÓ EL CLIENTE',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5),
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
                            '${sale.items.length} ${sale.items.length == 1 ? 'artículo' : 'artículos'}',
                            style: const TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Lista de productos
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF171E2E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderDark),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: sale.items.length,
                        separatorBuilder: (_, __) => const Divider(color: AppTheme.borderDark, height: 1),
                        itemBuilder: (context, idx) {
                          final item = sale.items[idx];
                          final itemTotalVES = item.subtotalUSD * rate;
                          final itemUnitVES = item.unitPriceUSD * rate;

                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryBlue.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppTheme.primaryBlue.withValues(alpha: 0.4)),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '${item.quantity}x',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                      color: AppTheme.primaryBlue,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.productName,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: Colors.white),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Precio Unitario: ${CurrencyFormatter.formatUSD(item.unitPriceUSD)}  •  ${CurrencyFormatter.formatVES(itemUnitVES)} c/u',
                                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      CurrencyFormatter.formatUSD(item.subtotalUSD),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15.5,
                                        color: Colors.white,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                    Text(
                                      CurrencyFormatter.formatVES(itemTotalVES),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.accentAmber,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Barra Total de la venta
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppTheme.primaryBlue.withValues(alpha: 0.15),
                            const Color(0xFF171E2E),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.primaryBlue.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.point_of_sale, size: 20, color: AppTheme.accentGreen),
                              SizedBox(width: 8),
                              Text(
                                'TOTAL DE ESTA VENTA:',
                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: Colors.white, letterSpacing: 0.5),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Text(
                                '${CurrencyFormatter.formatUSD(sale.totalUSD)} USD',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 19,
                                  color: AppTheme.accentGreen,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '(${CurrencyFormatter.formatVES(sale.totalVES)})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: AppTheme.accentAmber,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // --------------------------------------------------------
                    // SECCIÓN 2: FORMAS Y MÉTODOS DE PAGO
                    // --------------------------------------------------------
                    const Row(
                      children: [
                        Icon(Icons.payments_outlined, size: 18, color: AppTheme.accentGreen),
                        SizedBox(width: 8),
                        Text(
                          '2. FORMA EN QUE PAGÓ EL CLIENTE (MÉTODOS DE PAGO)',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (sale.payments.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF171E2E),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderDark),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.info_outline, size: 18, color: AppTheme.textMuted),
                            SizedBox(width: 8),
                            Text(
                              'No se especificaron líneas de pago detalladas para esta factura.',
                              style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: sale.payments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final p = sale.payments[idx];
                          final isCred = p.method == PaymentMethodType.credito;
                          final isUSD = p.method == PaymentMethodType.efectivoUSD;
                          final isPM = p.method == PaymentMethodType.pagoMovil;
                          final isPV = p.method == PaymentMethodType.puntoVenta;
                          final isUSDT = p.method == PaymentMethodType.usdt;

                          IconData iconData = Icons.payment;
                          Color iconColor = AppTheme.primaryBlue;
                          String desc = 'Pago registrado en caja';

                          if (isCred) {
                            iconData = Icons.assignment_late_outlined;
                            iconColor = AppTheme.accentAmber;
                            desc = 'Mercancía despachada a crédito para cobro posterior (CxC)';
                          } else if (isUSD) {
                            iconData = Icons.attach_money;
                            iconColor = AppTheme.accentGreen;
                            desc = 'Pago recibido en efectivo (billetes de \$ USD)';
                          } else if (isPM) {
                            iconData = Icons.phone_android;
                            iconColor = const Color(0xFF38BDF8);
                            desc = 'Transferencia bancaria inmediata Pago Móvil (Bs)';
                          } else if (isPV) {
                            iconData = Icons.credit_card;
                            iconColor = const Color(0xFFA78BFA);
                            desc = 'Tarjeta procesada por punto de venta bancario (Bs)';
                          } else if (isUSDT) {
                            iconData = Icons.currency_bitcoin;
                            iconColor = AppTheme.accentGreen;
                            desc = 'Transferencia de criptomoneda USDT (Binance Pay)';
                          }

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: isCred
                                  ? AppTheme.accentAmber.withValues(alpha: 0.1)
                                  : const Color(0xFF171E2E),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isCred
                                    ? AppTheme.accentAmber.withValues(alpha: 0.4)
                                    : AppTheme.borderDark,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: iconColor.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(iconData, color: iconColor, size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            p.method.displayName,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                              color: isCred ? AppTheme.accentAmber : Colors.white,
                                            ),
                                          ),
                                          if (p.referenceNumber != null && p.referenceNumber!.isNotEmpty) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppTheme.surfaceDark,
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(color: AppTheme.borderDark),
                                              ),
                                              child: Text(
                                                'Ref: #${p.referenceNumber}',
                                                style: const TextStyle(fontSize: 11, color: AppTheme.accentAmber, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        desc,
                                        style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      CurrencyFormatter.formatUSD(p.amountUSD),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15,
                                        color: isCred ? AppTheme.accentAmber : AppTheme.accentGreen,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                    Text(
                                      CurrencyFormatter.formatVES(p.amountVES),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppTheme.accentAmber,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                    // Cambio / Vuelto entregado si existió
                    if (sale.changeUSD > 0.0001) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.accentGreen.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.currency_exchange, size: 18, color: AppTheme.accentGreen),
                                SizedBox(width: 8),
                                Text(
                                  'Cambio / Vuelto entregado en caja:',
                                  style: TextStyle(fontSize: 12.5, color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            Text(
                              '${CurrencyFormatter.formatUSD(sale.changeUSD)}  (${CurrencyFormatter.formatVES(sale.changeVES)})',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),

                    // --------------------------------------------------------
                    // SECCIÓN 3: ESTADO DE DEUDA Y SALDO PENDIENTE
                    // --------------------------------------------------------
                    const Row(
                      children: [
                        Icon(Icons.account_balance_wallet_outlined, size: 18, color: AppTheme.accentAmber),
                        SizedBox(width: 8),
                        Text(
                          '3. ESTADO DE COBRO Y SALDO PENDIENTE (¿FALTA POR PAGAR?)',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (isCreditSale) ...[
                      // TARJETA DE VENTA A CRÉDITO
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: hasPendingDebt
                                ? [const Color(0xFF2E2214), const Color(0xFF1C1917)]
                                : [const Color(0xFF132B20), const Color(0xFF141D1A)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: hasPendingDebt ? AppTheme.accentAmber : AppTheme.accentGreen,
                            width: 1.8,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: (hasPendingDebt ? AppTheme.accentAmber : AppTheme.accentGreen).withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    hasPendingDebt ? Icons.warning_amber_rounded : Icons.check_circle,
                                    color: hasPendingDebt ? AppTheme.accentAmber : AppTheme.accentGreen,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        hasPendingDebt
                                            ? 'VENTA CON SALDO PENDIENTE POR COBRAR'
                                            : '¡CRÉDITO TOTALMENTE SALDADO!',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 14,
                                          color: hasPendingDebt ? AppTheme.accentAmber : AppTheme.accentGreen,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      Text(
                                        hasPendingDebt
                                            ? 'Esta venta fue despachada a crédito y aún tiene saldo pendiente por cobrar.'
                                            : 'El cliente ya canceló todos sus compromisos de crédito y se encuentra al día.',
                                        style: const TextStyle(fontSize: 12, color: Colors.white70),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Divider(color: Colors.white24, height: 1),
                            const SizedBox(height: 14),

                            // 3 Columnas Claras de Desglose
                            Row(
                              children: [
                                // Columna 1: Pagado de contado
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.black26,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Pagado al Contado', style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                                        const SizedBox(height: 4),
                                        Text(
                                          CurrencyFormatter.formatUSD(immediatePaidUSD),
                                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white, fontFamily: 'monospace'),
                                        ),
                                        Text(
                                          CurrencyFormatter.formatVES(immediatePaidVES),
                                          style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),

                                // Columna 2: Llevado a crédito
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.black26,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Llevado a Crédito', style: TextStyle(fontSize: 11, color: AppTheme.accentAmber)),
                                        const SizedBox(height: 4),
                                        Text(
                                          CurrencyFormatter.formatUSD(creditFinancedUSD),
                                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: AppTheme.accentAmber, fontFamily: 'monospace'),
                                        ),
                                        Text(
                                          CurrencyFormatter.formatVES(creditFinancedVES),
                                          style: const TextStyle(fontSize: 10.5, color: AppTheme.accentAmber, fontFamily: 'monospace'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),

                                // Columna 3: Falta por Pagar de esta Factura
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: (hasPendingDebt ? AppTheme.accentRed : AppTheme.accentGreen).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: (hasPendingDebt ? AppTheme.accentRed : AppTheme.accentGreen).withValues(alpha: 0.4),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          hasPendingDebt ? 'Falta por Pagar' : 'Deuda Factura',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: hasPendingDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          CurrencyFormatter.formatUSD(invoicePendingUSD),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 16,
                                            color: hasPendingDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                        Text(
                                          CurrencyFormatter.formatVES(invoicePendingVES),
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: hasPendingDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Mensaje final grande y directo
                            if (hasPendingDebt) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentAmber.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.arrow_forward_ios, size: 14, color: AppTheme.accentAmber),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'AL CLIENTE LE FALTA POR PAGAR EN ESTA FACTURA: ${CurrencyFormatter.formatUSD(invoicePendingUSD)}  (${CurrencyFormatter.formatVES(invoicePendingVES)})',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w900,
                                          color: AppTheme.accentAmber,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ] else ...[
                      // TARJETA DE VENTA 100% AL CONTADO
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF132B20), Color(0xFF141D1A)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.accentGreen, width: 1.5),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppTheme.accentGreen.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.verified, color: AppTheme.accentGreen, size: 26),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'VENTA TOTALMENTE PAGADA (100% AL CONTADO)',
                                    style: TextStyle(fontWeight: FontWeight.w900, color: AppTheme.accentGreen, fontSize: 13.5),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    'El cliente canceló la totalidad de esta compra al momento de la venta. No debe ningún monto ni queda saldo pendiente.',
                                    style: TextStyle(fontSize: 12, color: Colors.white70),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Divider(color: AppTheme.borderDark, height: 1),
            const SizedBox(height: 14),

            // ================================================================
            // ACCIONES DEL PIE DE PÁGINA
            // ================================================================
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (!sale.isVoided && onVoidRequested != null)
                  TextButton.icon(
                    onPressed: onVoidRequested,
                    icon: const Icon(Icons.cancel_outlined, size: 18, color: AppTheme.accentRed),
                    label: const Text(
                      'Anular Factura',
                      style: TextStyle(color: AppTheme.accentRed, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  )
                else
                  const SizedBox.shrink(),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => ReceiptModal(sale: sale),
                        );
                      },
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: const Text('Ver Ticket / Imprimir', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        side: const BorderSide(color: AppTheme.borderDark),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Cerrar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
