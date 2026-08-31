import 'package:flutter/material.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../main.dart';
import '../../domain/entities/customer.dart';
import 'customer_payment_modal.dart';

class CustomerStatementDialog extends StatelessWidget {
  final Customer customer;

  const CustomerStatementDialog({
    super.key,
    required this.customer,
  });

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    // Find updated customer from state in case payment was made
    final currentCust = state.customers.firstWhere(
      (c) => c.id == customer.id || c.cedulaRif == customer.cedulaRif,
      orElse: () => customer,
    );

    // Sales related to this customer
    final customerSales = state.sales.where((s) => s.customerId == currentCust.id || s.customerRif == currentCust.cedulaRif).toList();
    // Payments related to this customer
    final customerPayments = state.customerPayments.where((p) => p.customerId == currentCust.id).toList();

    final debtUSD = currentCust.currentDebtUSD;
    final debtVES = debtUSD * state.config.exchangeRateVES;

    final isMobile = MediaQuery.of(context).size.width < 700;

    return Dialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderDark),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 700,
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        padding: EdgeInsets.all(isMobile ? 14 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                CircleAvatar(
                  radius: isMobile ? 18 : 24,
                  backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.2),
                  child: Text(
                    currentCust.name.isNotEmpty ? currentCust.name[0].toUpperCase() : 'C',
                    style: TextStyle(fontSize: isMobile ? 16 : 20, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentCust.name,
                        style: TextStyle(fontSize: isMobile ? 15 : 18, fontWeight: FontWeight.bold, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'C.I / RIF: ${currentCust.cedulaRif} ${currentCust.phone != null ? "• Tel: ${currentCust.phone}" : ""}',
                        style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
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

            // Summary cards
            if (isMobile)
              Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: currentCust.hasDebt ? AppTheme.accentRed.withValues(alpha: 0.1) : AppTheme.accentGreen.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: currentCust.hasDebt ? AppTheme.accentRed.withValues(alpha: 0.3) : AppTheme.accentGreen.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Saldo Deudor',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: currentCust.hasDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                CurrencyFormatter.formatUSD(debtUSD),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: currentCust.hasDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                                ),
                              ),
                              Text(
                                CurrencyFormatter.formatVES(debtVES),
                                style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.cardDark,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.borderDark),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Límite Crédito',
                                style: TextStyle(fontSize: 10, color: AppTheme.textMuted, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                CurrencyFormatter.formatUSD(currentCust.creditLimitUSD),
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                              Text(
                                'Disp: ${CurrencyFormatter.formatUSD(currentCust.availableCreditUSD)}',
                                style: const TextStyle(fontSize: 10, color: AppTheme.accentGreen),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (currentCust.hasDebt) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (context) => CustomerPaymentModal(
                              customer: currentCust,
                              exchangeRate: state.config.exchangeRateVES,
                              cashierName: state.currentUser.name,
                              onPaymentCompleted: (payment) => state.recordCustomerPayment(payment),
                            ),
                          );
                        },
                        icon: const Icon(Icons.payments_outlined, size: 16),
                        label: const Text('Registrar Abono'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ],
              )
            else
              Row(
                children: [
                  // Debt card
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: currentCust.hasDebt ? AppTheme.accentRed.withValues(alpha: 0.1) : AppTheme.accentGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: currentCust.hasDebt ? AppTheme.accentRed.withValues(alpha: 0.3) : AppTheme.accentGreen.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Saldo Deudor Pendiente',
                            style: TextStyle(
                              fontSize: 11,
                              color: currentCust.hasDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            CurrencyFormatter.formatUSD(debtUSD),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: currentCust.hasDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                            ),
                          ),
                          Text(
                            CurrencyFormatter.formatVES(debtVES),
                            style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Credit limit card
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.cardDark,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderDark),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Límite de Crédito',
                            style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            CurrencyFormatter.formatUSD(currentCust.creditLimitUSD),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          Text(
                            'Disponible: ${CurrencyFormatter.formatUSD(currentCust.availableCreditUSD)}',
                            style: const TextStyle(fontSize: 11, color: AppTheme.accentGreen),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Action button (Abonar)
                  if (currentCust.hasDebt)
                    ElevatedButton.icon(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => CustomerPaymentModal(
                            customer: currentCust,
                            exchangeRate: state.config.exchangeRateVES,
                            cashierName: state.currentUser.name,
                            onPaymentCompleted: (payment) => state.recordCustomerPayment(payment),
                          ),
                        );
                      },
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Registrar Abono'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 16),

            // Tabbed history (Ventas / Abonos)
            Expanded(
              child: DefaultTabController(
                length: 2,
                child: Column(
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: AppTheme.borderDark)),
                      ),
                      child: const TabBar(
                        tabs: [
                          Tab(text: 'Historial de Compras / Facturas'),
                          Tab(text: 'Historial de Abonos / Pagos'),
                        ],
                        indicatorColor: AppTheme.primaryBlue,
                        labelColor: AppTheme.primaryBlue,
                        unselectedLabelColor: AppTheme.textMuted,
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          // Tab 1: Sales
                          customerSales.isEmpty
                              ? const Center(
                                  child: Text('No hay compras registradas para este cliente', style: TextStyle(color: AppTheme.textMuted)),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  itemCount: customerSales.length,
                                  separatorBuilder: (_, __) => const Divider(color: AppTheme.borderDark, height: 1),
                                  itemBuilder: (context, index) {
                                    final sale = customerSales[index];
                                    return ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(
                                        sale.isCredit ? Icons.credit_score : Icons.receipt_long,
                                        color: sale.isCredit ? AppTheme.accentAmber : AppTheme.primaryBlue,
                                      ),
                                      title: Text(
                                        'Factura ${sale.invoiceNumber}',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                      subtitle: Text(
                                        '${sale.createdAt.split("T").first} • ${sale.items.length} productos ${sale.isCredit ? "• Venta a Crédito" : ""}',
                                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                      ),
                                      trailing: Text(
                                        CurrencyFormatter.formatUSD(sale.totalUSD),
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                      ),
                                    );
                                  },
                                ),

                          // Tab 2: Payments
                          customerPayments.isEmpty
                              ? const Center(
                                  child: Text('No hay abonos registrados para este cliente', style: TextStyle(color: AppTheme.textMuted)),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  itemCount: customerPayments.length,
                                  separatorBuilder: (_, __) => const Divider(color: AppTheme.borderDark, height: 1),
                                  itemBuilder: (context, index) {
                                    final pay = customerPayments[index];
                                    return ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(Icons.check_circle_outline, color: AppTheme.accentGreen),
                                      title: Text(
                                        'Abono: ${CurrencyFormatter.formatUSD(pay.amountUSD)} / ${CurrencyFormatter.formatVES(pay.amountVES)}',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.accentGreen),
                                      ),
                                      subtitle: Text(
                                        '${pay.createdAt.split("T").first} • ${pay.paymentMethod} ${pay.referenceNumber != null ? "• Ref: ${pay.referenceNumber}" : ""}',
                                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                      ),
                                      trailing: Text(
                                        'Por: ${pay.cashierName}',
                                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                      ),
                                    );
                                  },
                                ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
