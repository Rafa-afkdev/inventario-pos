import 'package:flutter/material.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../main.dart';
import '../../../suppliers/domain/entities/supplier.dart';
import '../../../suppliers/presentation/widgets/add_supplier_modal.dart';
import '../../domain/entities/purchase_invoice.dart';
import '../widgets/add_purchase_modal.dart';
import '../widgets/supplier_payment_modal.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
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

  void _openAddPurchaseModal() {
    final state = AppStateProvider.of(context);
    showDialog(
      context: context,
      builder: (context) => AddPurchaseModal(
        onSave: (invoice) => state.savePurchaseInvoice(invoice),
      ),
    );
  }

  void _openAddSupplierModal([Supplier? supplier]) {
    final state = AppStateProvider.of(context);
    showDialog(
      context: context,
      builder: (context) => AddSupplierModal(
        supplierToEdit: supplier,
        onSave: (s) => state.saveSupplier(s),
      ),
    );
  }

  void _confirmDeleteSupplier(Supplier supplier) {
    final state = AppStateProvider.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        title: const Text('Eliminar Proveedor'),
        content: Text('¿Deseas eliminar al proveedor "${supplier.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              state.deleteSupplier(supplier);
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
    final purchases = state.purchases;
    final suppliers = state.suppliers;
    final supplierPayments = state.supplierPayments;

    // Filter purchases
    final filteredPurchases = purchases.where((p) {
      if (_searchQuery.isEmpty) return true;
      return p.invoiceNumber.toLowerCase().contains(_searchQuery) ||
          p.supplierName.toLowerCase().contains(_searchQuery) ||
          p.supplierRif.toLowerCase().contains(_searchQuery);
    }).toList();

    // Accounts payable only (pending credit purchases)
    final pendingPayables = filteredPurchases.where((p) => p.isCredit && p.pendingAmountUSD > 0.01).toList();

    // Filter suppliers
    final filteredSuppliers = suppliers.where((s) {
      if (_searchQuery.isEmpty) return true;
      return s.name.toLowerCase().contains(_searchQuery) ||
          s.rif.toLowerCase().contains(_searchQuery) ||
          (s.contactPerson != null && s.contactPerson!.toLowerCase().contains(_searchQuery));
    }).toList();

    // Metrics
    final totalPayableUSD = purchases.where((p) => p.isCredit).fold(0.0, (sum, p) => sum + p.pendingAmountUSD);
    final totalPayableVES = totalPayableUSD * state.config.exchangeRateVES;
    final overdueCount = purchases.where((p) => p.isOverdue).length;

    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: AppTheme.backgroundDark,
      body: Padding(
        padding: EdgeInsets.all(isDesktop ? 20 : 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Header & Action Buttons
            if (isDesktop)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Proveedores, Compras & Cuentas por Pagar (CxP)',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Registro de facturas de mercancía, ingreso de existencias y control de pagos a crédito',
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
                            content: Text('Proveedores y compras actualizados desde la base de datos'),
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
                  OutlinedButton.icon(
                    onPressed: () => _openAddSupplierModal(),
                    icon: const Icon(Icons.business),
                    label: const Text('Nuevo Proveedor'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () => _openAddPurchaseModal(),
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Registrar Factura de Compra'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentAmber,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      textStyle: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Proveedores & Compras (CxP)',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Facturas de mercancía y control de cuentas por pagar',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade400),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      IconButton(
                        onPressed: () async {
                          await state.refreshCustomers();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Proveedores y CxP actualizados'),
                                backgroundColor: AppTheme.accentGreen,
                                duration: Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.refresh, color: AppTheme.accentGreen, size: 20),
                        tooltip: 'Actualizar',
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _openAddSupplierModal(),
                        icon: const Icon(Icons.business, size: 15),
                        label: const Text('Proveedor', style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _openAddPurchaseModal(),
                        icon: const Icon(Icons.add_shopping_cart, size: 15),
                        label: const Text('Nueva Compra', style: TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentAmber,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          textStyle: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            SizedBox(height: isDesktop ? 16 : 10),

            // Summary metrics cards
            _buildMetricCards(
              isDesktop: isDesktop,
              totalPayableUSD: totalPayableUSD,
              totalPayableVES: totalPayableVES,
              overdueCount: overdueCount,
              pendingPayablesCount: pendingPayables.length,
              suppliersCount: suppliers.length,
              purchasesCount: purchases.length,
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
                              hintText: 'Buscar por factura, proveedor o RIF...',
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
                    indicatorColor: AppTheme.accentAmber,
                    labelColor: AppTheme.accentAmber,
                    unselectedLabelColor: AppTheme.textMuted,
                    isScrollable: !isDesktop,
                    tabAlignment: !isDesktop ? TabAlignment.start : null,
                    tabs: [
                      Tab(
                        icon: const Icon(Icons.receipt_long_outlined, size: 18),
                        text: 'Facturas (${filteredPurchases.length})',
                      ),
                      Tab(
                        icon: const Icon(Icons.pending_actions, size: 18),
                        text: 'Cuentas por Pagar (${pendingPayables.length})',
                      ),
                      Tab(
                        icon: const Icon(Icons.storefront_outlined, size: 18),
                        text: 'Proveedores (${filteredSuppliers.length})',
                      ),
                      Tab(
                        icon: const Icon(Icons.history, size: 18),
                        text: 'Pagos (${supplierPayments.length})',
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
                  // Tab 1: All Purchases
                  _buildPurchasesList(filteredPurchases, state),

                  // Tab 2: Pending Payables only (CxP)
                  _buildPurchasesList(pendingPayables, state, isPayablesOnly: true),

                  // Tab 3: Suppliers Directory
                  _buildSuppliersList(filteredSuppliers, state),

                  // Tab 4: Supplier Payments History
                  _buildPaymentsList(supplierPayments, state),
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
    required double totalPayableUSD,
    required double totalPayableVES,
    required int overdueCount,
    required int pendingPayablesCount,
    required int suppliersCount,
    required int purchasesCount,
  }) {
    final cards = [
      _buildSummaryCard(
        icon: Icons.account_balance_wallet,
        iconColor: AppTheme.accentAmber,
        title: 'Total por Pagar (CxP)',
        value: CurrencyFormatter.formatUSD(totalPayableUSD),
        valueColor: AppTheme.accentAmber,
        subtitle: CurrencyFormatter.formatVES(totalPayableVES),
        subtitleColor: AppTheme.textMuted,
        borderColor: AppTheme.accentAmber.withValues(alpha: 0.4),
      ),
      _buildSummaryCard(
        icon: overdueCount > 0 ? Icons.warning_amber_rounded : Icons.pending_actions,
        iconColor: overdueCount > 0 ? AppTheme.accentRed : AppTheme.primaryBlue,
        title: 'Facturas a Crédito Pendientes',
        value: '$pendingPayablesCount facturas',
        valueColor: Colors.white,
        subtitle: overdueCount > 0 ? '¡$overdueCount facturas vencidas!' : 'Todas al día',
        subtitleColor: overdueCount > 0 ? AppTheme.accentRed : AppTheme.accentGreen,
        borderColor: overdueCount > 0 ? AppTheme.accentRed.withValues(alpha: 0.4) : AppTheme.borderDark,
      ),
      _buildSummaryCard(
        icon: Icons.local_shipping,
        iconColor: AppTheme.primaryBlue,
        title: 'Proveedores Registrados',
        value: '$suppliersCount',
        valueColor: Colors.white,
        subtitle: '$purchasesCount compras procesadas',
        subtitleColor: AppTheme.textMuted,
        borderColor: AppTheme.borderDark,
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

  Widget _buildPurchasesList(List<PurchaseInvoice> list, AppState state, {bool isPayablesOnly = false}) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isPayablesOnly ? Icons.check_circle_outline : Icons.shopping_bag_outlined,
              size: 56,
              color: isPayablesOnly ? AppTheme.accentGreen : AppTheme.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              isPayablesOnly
                  ? '¡Excelente! No hay cuentas por pagar a proveedores pendientes'
                  : 'No se encontraron facturas de compra',
              style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (context, index) {
        final invoice = list[index];
        final isCreditPending = invoice.isCredit && invoice.pendingAmountUSD > 0.01;

        return Card(
          color: AppTheme.surfaceDark,
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: invoice.isOverdue
                  ? AppTheme.accentRed.withValues(alpha: 0.5)
                  : isCreditPending
                      ? AppTheme.accentAmber.withValues(alpha: 0.4)
                      : AppTheme.borderDark,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (invoice.isCredit ? AppTheme.accentAmber : AppTheme.primaryBlue).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    invoice.isCredit ? Icons.credit_card : Icons.receipt,
                    color: invoice.isCredit ? AppTheme.accentAmber : AppTheme.primaryBlue,
                  ),
                ),
                const SizedBox(width: 14),

                // Invoice Info & Supplier
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Factura ${invoice.invoiceNumber}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: invoice.isCredit ? AppTheme.accentAmber.withValues(alpha: 0.2) : AppTheme.primaryBlue.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              invoice.isCredit ? 'A CRÉDITO' : 'DE CONTADO',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: invoice.isCredit ? AppTheme.accentAmber : AppTheme.primaryBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Proveedor: ${invoice.supplierName} (${invoice.supplierRif})',
                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                      Text(
                        'Fecha: ${invoice.createdAt.split("T").first} • ${invoice.items.length} productos ingresados',
                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),

                // Due Date (if credit)
                if (invoice.isCredit)
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Vencimiento Crédito:', style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                        Text(
                          invoice.dueDate != null ? invoice.dueDate!.split("T").first : 'No definida',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: invoice.isOverdue ? AppTheme.accentRed : Colors.white,
                          ),
                        ),
                        if (invoice.isOverdue)
                          const Text('¡VENCIDA!', style: TextStyle(color: AppTheme.accentRed, fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),

                // Amount and Pending
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isCreditPending ? 'Saldo Pendiente:' : 'Total Compra:',
                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                      ),
                      Text(
                        CurrencyFormatter.formatUSD(isCreditPending ? invoice.pendingAmountUSD : invoice.totalUSD),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: isCreditPending ? AppTheme.accentAmber : AppTheme.accentGreen,
                        ),
                      ),
                      Text(
                        'Total: ${CurrencyFormatter.formatUSD(invoice.totalUSD)}',
                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),

                // Action Button (Pagar)
                if (isCreditPending)
                  ElevatedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => SupplierPaymentModal(
                          purchase: invoice,
                          exchangeRate: state.config.exchangeRateVES,
                          userName: state.currentUser.name,
                          onPaymentCompleted: (payment) => state.recordSupplierPayment(payment),
                        ),
                      );
                    },
                    icon: const Icon(Icons.payment, size: 16),
                    label: const Text('Pagar'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentAmber,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSuppliersList(List<Supplier> list, AppState state) {
    if (list.isEmpty) {
      return const Center(
        child: Text('No hay proveedores registrados', style: TextStyle(color: AppTheme.textMuted)),
      );
    }

    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (context, index) {
        final supp = list[index];

        return Card(
          color: AppTheme.surfaceDark,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: AppTheme.borderDark),
          ),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.surfaceDark,
              child: Icon(Icons.business, color: AppTheme.accentAmber),
            ),
            title: Row(
              children: [
                Text(supp.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: AppTheme.borderDark, borderRadius: BorderRadius.circular(4)),
                  child: Text(supp.rif, style: const TextStyle(fontSize: 11, color: AppTheme.accentAmber, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            subtitle: Text(
              '${supp.contactPerson != null ? "Contacto: ${supp.contactPerson} • " : ""}${supp.phone != null ? "Tel: ${supp.phone} • " : ""}${supp.email ?? ""}',
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, color: AppTheme.textMuted, size: 18),
                  onPressed: () => _openAddSupplierModal(supp),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 18),
                  onPressed: () => _confirmDeleteSupplier(supp),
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
        child: Text('No hay pagos a proveedores registrados', style: TextStyle(color: AppTheme.textMuted)),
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
                color: AppTheme.accentAmber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.check_circle_outline, color: AppTheme.accentAmber),
            ),
            title: Row(
              children: [
                Text(
                  pay.supplierName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.accentAmber.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Factura: ${pay.invoiceNumber}',
                    style: const TextStyle(fontSize: 11, color: AppTheme.accentAmber, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            subtitle: Text(
              '${pay.createdAt.split("T").first} • ${pay.paymentMethod} ${pay.referenceNumber != null ? "• Ref: ${pay.referenceNumber}" : ""}',
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  CurrencyFormatter.formatUSD(pay.amountUSD),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.accentAmber),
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
