import 'package:flutter/material.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../main.dart';
import '../../domain/entities/customer.dart';
import '../widgets/add_customer_modal.dart';
import '../widgets/customer_payment_modal.dart';
import '../widgets/customer_statement_dialog.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAddCustomerModal([Customer? customer]) {
    final state = AppStateProvider.of(context);
    showDialog(
      context: context,
      builder: (context) => AddCustomerModal(
        customerToEdit: customer,
        onSave: (c) => state.saveCustomer(c),
      ),
    );
  }

  void _confirmDeleteCustomer(Customer customer) {
    final state = AppStateProvider.of(context);
    if (customer.hasDebt) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppTheme.surfaceDark,
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppTheme.accentAmber),
              SizedBox(width: 10),
              Text('Cliente con Saldo Deudor'),
            ],
          ),
          content: Text(
            'El cliente "${customer.name}" tiene una deuda pendiente de ${CurrencyFormatter.formatUSD(customer.currentDebtUSD)}. ¿Seguro que deseas eliminarlo?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                state.deleteCustomer(customer);
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentRed),
              child: const Text('Eliminar de todos modos'),
            ),
          ],
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        title: const Text('Eliminar Cliente'),
        content: Text('¿Deseas eliminar al cliente "${customer.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              state.deleteCustomer(customer);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentRed),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final customers = state.customers;
    final payments = state.customerPayments;

    // Filter customers by query
    final filteredCustomers = customers.where((c) {
      if (_searchQuery.isEmpty) return true;
      return c.name.toLowerCase().contains(_searchQuery) ||
          c.cedulaRif.toLowerCase().contains(_searchQuery) ||
          (c.phone != null && c.phone!.contains(_searchQuery));
    }).toList();

    // Debtors only
    final debtorCustomers = filteredCustomers.where((c) => c.hasDebt).toList();

    // Totals
    final totalReceivableUSD = customers.fold(0.0, (sum, c) => sum + c.currentDebtUSD);
    final totalReceivableVES = totalReceivableUSD * state.config.exchangeRateVES;
    final totalDebtorsCount = customers.where((c) => c.hasDebt).length;

    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: AppTheme.backgroundDark,
      body: Padding(
        padding: EdgeInsets.all(isDesktop ? 20 : 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Header: Title & New Customer Button
            if (isDesktop)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Gestión de Clientes & Cuentas por Cobrar (CxC)',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Directorio, límites de crédito, saldo deudor y control de abonos de ventas a crédito',
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await state.refreshCustomers();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Clientes y cuentas por cobrar actualizados con éxito'),
                            backgroundColor: AppTheme.accentGreen,
                            duration: Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.refresh, color: AppTheme.accentGreen, size: 18),
                    label: const Text('Actualizar', style: TextStyle(color: AppTheme.accentGreen, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppTheme.accentGreen),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: () => _openAddCustomerModal(),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Nuevo Cliente'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    ),
                  ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Gestión de Clientes',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        onPressed: () async {
                          await state.refreshCustomers();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Clientes y CxC actualizados'),
                                backgroundColor: AppTheme.accentGreen,
                                duration: Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.refresh, color: AppTheme.accentGreen, size: 20),
                        tooltip: 'Actualizar',
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _openAddCustomerModal(),
                        icon: const Icon(Icons.person_add_alt_1, size: 15),
                        label: const Text('Nuevo', style: TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Directorio, saldos deudores y control de abonos',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade400),
                  ),
                ],
              ),
            SizedBox(height: isDesktop ? 16 : 10),

            // Metric summary cards (Responsive: Row on desktop, horizontal scroll on mobile)
            _buildMetricCards(
              isDesktop: isDesktop,
              totalReceivableUSD: totalReceivableUSD,
              totalReceivableVES: totalReceivableVES,
              totalDebtorsCount: totalDebtorsCount,
              totalCustomersCount: customers.length,
              totalPaymentsCount: payments.length,
            ),
            SizedBox(height: isDesktop ? 16 : 10),

            // Search Bar & Tabs Header
            Container(
              decoration: BoxDecoration(
                color: AppTheme.surfaceDark,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderDark),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            decoration: InputDecoration(
                              hintText: 'Buscar por nombre, cédula o teléfono...',
                              prefixIcon: const Icon(Icons.search, size: 20),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      onPressed: () => _searchCtrl.clear(),
                                    )
                                  : null,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TabBar(
                    controller: _tabController,
                    indicatorColor: AppTheme.primaryBlue,
                    labelColor: AppTheme.primaryBlue,
                    unselectedLabelColor: AppTheme.textMuted,
                    isScrollable: !isDesktop,
                    tabAlignment: !isDesktop ? TabAlignment.start : null,
                    tabs: [
                      Tab(
                        icon: const Icon(Icons.folder_shared_outlined, size: 18),
                        text: 'Directorio (${filteredCustomers.length})',
                      ),
                      Tab(
                        icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
                        text: 'Cuentas por Cobrar (${debtorCustomers.length})',
                      ),
                      Tab(
                        icon: const Icon(Icons.history, size: 18),
                        text: 'Abonos (${payments.length})',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Tab Views
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: All Customers
                  _buildCustomerList(filteredCustomers, state),

                  // Tab 2: Debtors Only (CxC)
                  _buildCustomerList(debtorCustomers, state, isDebtorsOnly: true),

                  // Tab 3: Payments History
                  _buildPaymentsList(payments, state),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCards({
    required bool isDesktop,
    required double totalReceivableUSD,
    required double totalReceivableVES,
    required int totalDebtorsCount,
    required int totalCustomersCount,
    required int totalPaymentsCount,
  }) {
    final cards = [
      _buildSummaryCard(
        icon: Icons.pending_actions,
        iconColor: AppTheme.accentRed,
        title: 'Total por Cobrar (CxC)',
        value: CurrencyFormatter.formatUSD(totalReceivableUSD),
        valueColor: AppTheme.accentRed,
        subtitle: CurrencyFormatter.formatVES(totalReceivableVES),
        subtitleColor: AppTheme.textMuted,
        borderColor: AppTheme.accentRed.withValues(alpha: 0.4),
      ),
      _buildSummaryCard(
        icon: Icons.people_outline,
        iconColor: AppTheme.accentAmber,
        title: 'Clientes con Saldo Deudor',
        value: '$totalDebtorsCount clientes',
        valueColor: Colors.white,
        subtitle: 'De un total de $totalCustomersCount registrados',
        subtitleColor: AppTheme.textMuted,
        borderColor: AppTheme.accentAmber.withValues(alpha: 0.3),
      ),
      _buildSummaryCard(
        icon: Icons.groups,
        iconColor: AppTheme.primaryBlue,
        title: 'Total Clientes Registrados',
        value: '$totalCustomersCount',
        valueColor: Colors.white,
        subtitle: '$totalPaymentsCount abonos procesados',
        subtitleColor: AppTheme.accentGreen,
        borderColor: AppTheme.primaryBlue.withValues(alpha: 0.3),
      ),
    ];

    if (isDesktop) {
      return Row(
        children: cards
            .map((c) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: c,
                  ),
                ))
            .toList(),
      );
    } else {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: cards
              .map((c) => Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: SizedBox(width: 250, child: c),
                  ))
              .toList(),
        ),
      );
    }
  }

  Widget _buildSummaryCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    required Color valueColor,
    required String subtitle,
    required Color subtitleColor,
    required Color borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: valueColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 10, color: subtitleColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerList(List<Customer> list, AppState state, {bool isDebtorsOnly = false}) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isDebtorsOnly ? Icons.check_circle_outline : Icons.person_search_outlined,
              size: 56,
              color: isDebtorsOnly ? AppTheme.accentGreen : AppTheme.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              isDebtorsOnly
                  ? '¡Excelente! No hay clientes con cuentas por cobrar pendientes'
                  : 'No se encontraron clientes',
              style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600),
            ),
            if (!isDebtorsOnly) ...[
              const SizedBox(height: 6),
              const Text('Puedes registrar nuevos clientes con el botón superior.', style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
            ],
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (context, index) {
        final customer = list[index];
        final debtUSD = customer.currentDebtUSD;
        final debtVES = debtUSD * state.config.exchangeRateVES;

        return Card(
          color: AppTheme.surfaceDark,
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: customer.hasDebt ? AppTheme.accentRed.withValues(alpha: 0.3) : AppTheme.borderDark,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: customer.hasDebt
                      ? AppTheme.accentRed.withValues(alpha: 0.2)
                      : AppTheme.primaryBlue.withValues(alpha: 0.2),
                  child: Text(
                    customer.name.isNotEmpty ? customer.name[0].toUpperCase() : 'C',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: customer.hasDebt ? AppTheme.accentRed : AppTheme.primaryBlue,
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Name & Contact
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              customer.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.borderDark,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              customer.cedulaRif,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.accentAmber),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (customer.phone != null) ...[
                            const Icon(Icons.phone, size: 12, color: AppTheme.textMuted),
                            const SizedBox(width: 4),
                            Text(customer.phone!, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                            const SizedBox(width: 12),
                          ],
                          if (customer.email != null) ...[
                            const Icon(Icons.email, size: 12, color: AppTheme.textMuted),
                            const SizedBox(width: 4),
                            Text(customer.email!, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // Credit Limit & Available
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Límite de Crédito', style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                      Text(
                        CurrencyFormatter.formatUSD(customer.creditLimitUSD),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                      ),
                      Text(
                        'Disp: ${CurrencyFormatter.formatUSD(customer.availableCreditUSD)}',
                        style: const TextStyle(fontSize: 11, color: AppTheme.accentGreen),
                      ),
                    ],
                  ),
                ),

                // Current Debt
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saldo Deudor',
                        style: TextStyle(
                          fontSize: 11,
                          color: customer.hasDebt ? AppTheme.accentRed : AppTheme.textMuted,
                          fontWeight: customer.hasDebt ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      Text(
                        CurrencyFormatter.formatUSD(debtUSD),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: customer.hasDebt ? AppTheme.accentRed : Colors.white70,
                        ),
                      ),
                      if (customer.hasDebt)
                        Text(
                          CurrencyFormatter.formatVES(debtVES),
                          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                        ),
                    ],
                  ),
                ),

                // Action Buttons
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (customer.hasDebt)
                      ElevatedButton.icon(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (context) => CustomerPaymentModal(
                              customer: customer,
                              exchangeRate: state.config.exchangeRateVES,
                              cashierName: state.currentUser.name,
                              onPaymentCompleted: (payment) => state.recordCustomerPayment(payment),
                            ),
                          );
                        },
                        icon: const Icon(Icons.payments_outlined, size: 16),
                        label: const Text('Abonar'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Ver Estado de Cuenta / Historial',
                      icon: const Icon(Icons.receipt_long, color: AppTheme.primaryBlue, size: 20),
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => CustomerStatementDialog(customer: customer),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: 'Editar Datos',
                      icon: const Icon(Icons.edit_outlined, color: AppTheme.textMuted, size: 20),
                      onPressed: () => _openAddCustomerModal(customer),
                    ),
                    IconButton(
                      tooltip: 'Eliminar Cliente',
                      icon: const Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 20),
                      onPressed: () => _confirmDeleteCustomer(customer),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPaymentsList(List<dynamic> payments, AppState state) {
    if (payments.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_outlined, size: 48, color: AppTheme.textMuted),
            SizedBox(height: 12),
            Text('No hay registros de abonos o pagos recibidos', style: TextStyle(color: AppTheme.textMuted)),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: payments.length,
      separatorBuilder: (_, __) => const Divider(color: AppTheme.borderDark, height: 1),
      itemBuilder: (context, index) {
        final pay = payments[index];
        return Card(
          color: AppTheme.surfaceDark,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: AppTheme.borderDark),
          ),
          child: ListTile(
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.accentGreen.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.check_circle_outline, color: AppTheme.accentGreen),
            ),
            title: Row(
              children: [
                Text(
                  pay.customerName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.accentGreen.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    pay.paymentMethod,
                    style: const TextStyle(fontSize: 11, color: AppTheme.accentGreen, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            subtitle: Text(
              '${pay.createdAt.split("T").first} • Cajero: ${pay.cashierName} ${pay.referenceNumber != null ? "• Ref: ${pay.referenceNumber}" : ""}',
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  CurrencyFormatter.formatUSD(pay.amountUSD),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.accentGreen),
                ),
                Text(
                  CurrencyFormatter.formatVES(pay.amountVES),
                  style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
