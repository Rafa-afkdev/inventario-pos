import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../cash_register/presentation/widgets/cash_closure_history_modal.dart';
import '../../../cash_register/presentation/widgets/cash_closure_modal.dart';
import '../../../inventory/domain/entities/inventory_movement.dart';
import '../../../pos_billing/domain/entities/payment_line.dart';
import '../services/reports_pdf_service.dart';
import '../widgets/report_preview_modal.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Sales PDF Filters
  String _salesDateFilter = 'today'; // 'today', 'week', 'month', 'all', 'custom'
  String _salesStatusFilter = 'all'; // 'all', 'active', 'voided', 'credit'
  DateTimeRange? _salesCustomRange;

  // Inventory PDF Filters
  String _inventoryCategoryFilter = 'TODAS';

  // Low Stock PDF Filters
  int _lowStockThreshold = 5;

  // Movements PDF Filters
  final String _movementsDateFilter = 'all';
  String _movementsTypeFilter = 'all';
  DateTimeRange? _movementsCustomRange;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // --------------------------------------------------------------------------
  // PDF GENERATION ACTION LAUNCHERS
  // --------------------------------------------------------------------------

  void _openSalesPdf(AppState state) {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final filteredSales = state.sales.where((s) {
      // Date filter
      DateTime sDate;
      try {
        sDate = DateTime.parse(s.createdAt);
      } catch (_) {
        sDate = now;
      }

      bool matchesDate = true;
      if (_salesDateFilter == 'today') {
        matchesDate = sDate.isAfter(startOfToday.subtract(const Duration(seconds: 1))) &&
            sDate.isBefore(endOfToday.add(const Duration(seconds: 1)));
      } else if (_salesDateFilter == 'week') {
        final startOfWeek = startOfToday.subtract(Duration(days: now.weekday - 1));
        matchesDate = sDate.isAfter(startOfWeek.subtract(const Duration(seconds: 1))) &&
            sDate.isBefore(endOfToday.add(const Duration(seconds: 1)));
      } else if (_salesDateFilter == 'month') {
        final startOfMonth = DateTime(now.year, now.month, 1);
        matchesDate = sDate.isAfter(startOfMonth.subtract(const Duration(seconds: 1))) &&
            sDate.isBefore(endOfToday.add(const Duration(seconds: 1)));
      } else if (_salesDateFilter == 'custom' && _salesCustomRange != null) {
        final start = DateTime(_salesCustomRange!.start.year, _salesCustomRange!.start.month, _salesCustomRange!.start.day);
        final end = DateTime(_salesCustomRange!.end.year, _salesCustomRange!.end.month, _salesCustomRange!.end.day, 23, 59, 59);
        matchesDate = sDate.isAfter(start.subtract(const Duration(seconds: 1))) &&
            sDate.isBefore(end.add(const Duration(seconds: 1)));
      }

      // Status filter
      bool matchesStatus = true;
      if (_salesStatusFilter == 'active') {
        matchesStatus = !s.isVoided;
      } else if (_salesStatusFilter == 'voided') {
        matchesStatus = s.isVoided;
      } else if (_salesStatusFilter == 'credit') {
        matchesStatus = s.isCredit || s.payments.any((p) => p.method == PaymentMethodType.credito);
      }

      return matchesDate && matchesStatus;
    }).toList();

    String periodText = 'Hoy (${DateFormat('dd/MM/yyyy').format(now)})';
    if (_salesDateFilter == 'week') periodText = 'Esta Semana';
    if (_salesDateFilter == 'month') periodText = 'Este Mes (${DateFormat('MMMM yyyy').format(now)})';
    if (_salesDateFilter == 'all') periodText = 'Todo el Historial';
    if (_salesDateFilter == 'custom' && _salesCustomRange != null) {
      periodText = '${DateFormat('dd/MM/yy').format(_salesCustomRange!.start)} al ${DateFormat('dd/MM/yy').format(_salesCustomRange!.end)}';
    }

    String statusText = 'Todas las Facturas';
    if (_salesStatusFilter == 'active') statusText = 'Solo Activas';
    if (_salesStatusFilter == 'voided') statusText = 'Solo Anuladas';
    if (_salesStatusFilter == 'credit') statusText = 'Solo Ventas a Crédito';

    showDialog(
      context: context,
      builder: (_) => ReportPreviewModal(
        title: 'Reporte de Ventas y Facturación',
        subtitle: 'Período: $periodText | Estado: $statusText (${filteredSales.length} facturas)',
        filename: 'reporte_ventas_${DateFormat('yyyyMMdd_HHmm').format(now)}.pdf',
        buildPdf: () => ReportsPdfService.generateSalesReportPdf(
          sales: filteredSales,
          config: state.config,
          filterPeriod: periodText,
          filterStatus: statusText,
        ),
      ),
    );
  }

  void _openInventoryPdf(AppState state) {
    final filteredProds = state.products.where((p) {
      if (_inventoryCategoryFilter == 'TODAS') return true;
      return p.category.toLowerCase() == _inventoryCategoryFilter.toLowerCase();
    }).toList();

    final now = DateTime.now();
    showDialog(
      context: context,
      builder: (_) => ReportPreviewModal(
        title: 'Reporte General de Inventario y Valorización',
        subtitle: 'Categoría: $_inventoryCategoryFilter | Total: ${filteredProds.length} productos',
        filename: 'reporte_inventario_${DateFormat('yyyyMMdd_HHmm').format(now)}.pdf',
        buildPdf: () => ReportsPdfService.generateInventoryPdf(
          products: filteredProds,
          config: state.config,
          categoryFilter: _inventoryCategoryFilter,
        ),
      ),
    );
  }

  void _openLowStockPdf(AppState state) {
    final now = DateTime.now();
    final count = state.products.where((p) => p.totalUnitsStock <= _lowStockThreshold).length;

    showDialog(
      context: context,
      builder: (_) => ReportPreviewModal(
        title: 'Reporte de Inventario Bajo Stock & Reposición Urgente',
        subtitle: 'Criterio: Existencia <= $_lowStockThreshold unidades ($count productos críticos)',
        filename: 'reporte_bajo_stock_${DateFormat('yyyyMMdd_HHmm').format(now)}.pdf',
        buildPdf: () => ReportsPdfService.generateLowStockPdf(
          products: state.products,
          config: state.config,
          threshold: _lowStockThreshold,
        ),
      ),
    );
  }

  void _openMovementsPdf(AppState state) {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final filteredMovs = state.movements.where((m) {
      DateTime mDate;
      try {
        mDate = DateTime.parse(m.timestamp);
      } catch (_) {
        mDate = now;
      }

      bool matchesDate = true;
      if (_movementsDateFilter == 'today') {
        matchesDate = mDate.isAfter(startOfToday.subtract(const Duration(seconds: 1))) &&
            mDate.isBefore(endOfToday.add(const Duration(seconds: 1)));
      } else if (_movementsDateFilter == 'week') {
        final startOfWeek = startOfToday.subtract(Duration(days: now.weekday - 1));
        matchesDate = mDate.isAfter(startOfWeek.subtract(const Duration(seconds: 1))) &&
            mDate.isBefore(endOfToday.add(const Duration(seconds: 1)));
      } else if (_movementsDateFilter == 'month') {
        final startOfMonth = DateTime(now.year, now.month, 1);
        matchesDate = mDate.isAfter(startOfMonth.subtract(const Duration(seconds: 1))) &&
            mDate.isBefore(endOfToday.add(const Duration(seconds: 1)));
      } else if (_movementsDateFilter == 'custom' && _movementsCustomRange != null) {
        final start = DateTime(_movementsCustomRange!.start.year, _movementsCustomRange!.start.month, _movementsCustomRange!.start.day);
        final end = DateTime(_movementsCustomRange!.end.year, _movementsCustomRange!.end.month, _movementsCustomRange!.end.day, 23, 59, 59);
        matchesDate = mDate.isAfter(start.subtract(const Duration(seconds: 1))) &&
            mDate.isBefore(end.add(const Duration(seconds: 1)));
      }

      bool matchesType = true;
      if (_movementsTypeFilter == 'entradas') {
        matchesType = m.type == MovementType.entradaEmpaque;
      } else if (_movementsTypeFilter == 'ventas') {
        matchesType = m.type == MovementType.venta || m.type == MovementType.creditoCliente;
      } else if (_movementsTypeFilter == 'mermas') {
        matchesType = m.type == MovementType.retiroMerma ||
            m.type == MovementType.retiroVencimiento ||
            m.type == MovementType.retiroPerdida ||
            m.type == MovementType.retiroUsoInterno;
      }

      return matchesDate && matchesType;
    }).toList();

    String periodText = 'Todo el Historial';
    if (_movementsDateFilter == 'today') periodText = 'Hoy';
    if (_movementsDateFilter == 'week') periodText = 'Esta Semana';
    if (_movementsDateFilter == 'month') periodText = 'Este Mes';
    if (_movementsDateFilter == 'custom' && _movementsCustomRange != null) {
      periodText = '${DateFormat('dd/MM/yy').format(_movementsCustomRange!.start)} al ${DateFormat('dd/MM/yy').format(_movementsCustomRange!.end)}';
    }

    String typeText = 'Todos los Movimientos';
    if (_movementsTypeFilter == 'entradas') typeText = 'Solo Entradas';
    if (_movementsTypeFilter == 'ventas') typeText = 'Solo Despachos / Ventas';
    if (_movementsTypeFilter == 'mermas') typeText = 'Solo Mermas y Ajustes';

    showDialog(
      context: context,
      builder: (_) => ReportPreviewModal(
        title: 'Reporte de Movimientos de Inventario (Kardex)',
        subtitle: 'Período: $periodText | Tipo: $typeText (${filteredMovs.length} operaciones)',
        filename: 'reporte_kardex_${DateFormat('yyyyMMdd_HHmm').format(now)}.pdf',
        buildPdf: () => ReportsPdfService.generateMovementsPdf(
          movements: filteredMovs,
          config: state.config,
          filterPeriod: periodText,
          filterType: typeText,
        ),
      ),
    );
  }

  void _openCategoriesPdf(AppState state) {
    final now = DateTime.now();
    showDialog(
      context: context,
      builder: (_) => ReportPreviewModal(
        title: 'Reporte de Categorías y Estructura de Catálogo',
        subtitle: 'Total Categorías: ${state.categories.length} | Total Productos: ${state.products.length}',
        filename: 'reporte_categorias_${DateFormat('yyyyMMdd_HHmm').format(now)}.pdf',
        buildPdf: () => ReportsPdfService.generateCategoriesPdf(
          categories: state.categories,
          products: state.products,
          config: state.config,
        ),
      ),
    );
  }

  void _openCustomersPdf(AppState state) {
    final now = DateTime.now();
    final debtorsCount = state.customers.where((c) => c.hasDebt).length;

    showDialog(
      context: context,
      builder: (_) => ReportPreviewModal(
        title: 'Reporte de Clientes y Cuentas por Cobrar (CxC)',
        subtitle: 'Total Clientes: ${state.customers.length} | Con Deuda Activa: $debtorsCount',
        filename: 'reporte_clientes_cxc_${DateFormat('yyyyMMdd_HHmm').format(now)}.pdf',
        buildPdf: () => ReportsPdfService.generateCustomersPdf(
          customers: state.customers,
          config: state.config,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 900;
    final isTablet = MediaQuery.of(context).size.width >= 600 && MediaQuery.of(context).size.width < 900;

    return Scaffold(
      backgroundColor: AppTheme.backgroundDark,
      appBar: AppBar(
        backgroundColor: const Color(0xFF131826),
        title: Row(
          children: [
            const Icon(Icons.analytics, color: AppTheme.primaryBlue, size: 22),
            const SizedBox(width: 10),
            const Text('Centro de Reportes & Estadísticas', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: () async {
                await state.refreshAllData();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Datos y reportes actualizados desde la base de datos'),
                      backgroundColor: AppTheme.accentGreen,
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.refresh, color: AppTheme.accentGreen, size: 16),
              label: Text(isDesktop ? 'Actualizar Datos' : '', style: const TextStyle(color: AppTheme.accentGreen, fontWeight: FontWeight.bold, fontSize: 12)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppTheme.accentGreen),
                padding: EdgeInsets.symmetric(horizontal: isDesktop ? 12 : 8, vertical: 8),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: () => showDialog(context: context, builder: (_) => const CashClosureModal()),
              icon: const Icon(Icons.point_of_sale, size: 16),
              label: Text(isDesktop ? 'Arqueo de Caja' : 'Arqueo', style: const TextStyle(fontSize: 12)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => showDialog(context: context, builder: (_) => const CashClosureHistoryModal()),
              icon: const Icon(Icons.history, size: 16),
              label: Text(isDesktop ? 'Historial Cierres' : 'Cierres', style: const TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
            ),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primaryBlue,
          unselectedLabelColor: AppTheme.textMuted,
          indicatorColor: AppTheme.primaryBlue,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard_outlined), text: 'Estadísticas & Métricas en Vivo'),
            Tab(icon: Icon(Icons.picture_as_pdf), text: 'Generador de Reportes PDF'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildLiveStatsTab(state, isDesktop, isTablet),
          _buildPdfGeneratorTab(state, isDesktop),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // TAB 1: ESTADÍSTICAS & MÉTRICAS EN VIVO
  // --------------------------------------------------------------------------
  Widget _buildLiveStatsTab(AppState state, bool isDesktop, bool isTablet) {
    final activeSales = state.sales.where((s) => !s.isVoided).toList();
    final totalRevenueUSD = activeSales.fold<double>(0.0, (acc, s) => acc + s.totalUSD);
    final totalRevenueVES = totalRevenueUSD * state.config.exchangeRateVES;

    final totalPendingSuppliersUSD = state.purchases
        .where((p) => p.isCredit && p.pendingAmountUSD > 0.01)
        .fold<double>(0.0, (acc, p) => acc + p.pendingAmountUSD);

    final totalPendingCustomersUSD = state.customers.fold<double>(0.0, (acc, c) => acc + c.currentDebtUSD);
    final customersWithDebtCount = state.customers.where((c) => c.currentDebtUSD > 0.01).length;

    // Top selling products ranking
    final Map<String, _ProductSalesData> productSalesMap = {};
    for (final sale in activeSales) {
      for (final item in sale.items) {
        if (!productSalesMap.containsKey(item.productId)) {
          productSalesMap[item.productId] = _ProductSalesData(
            name: item.productName,
            units: 0,
            revenueUSD: 0,
          );
        }
        final existing = productSalesMap[item.productId]!;
        productSalesMap[item.productId] = _ProductSalesData(
          name: existing.name,
          units: existing.units + item.quantity,
          revenueUSD: existing.revenueUSD + item.subtotalUSD,
        );
      }
    }

    final topProductsList = productSalesMap.values.toList()..sort((a, b) => b.units.compareTo(a.units));
    final top7Products = topProductsList.take(7).toList();
    final leaderProduct = top7Products.isNotEmpty ? top7Products.first : null;

    // Payments methods distribution
    final Map<PaymentMethodType, double> paymentMethodsUSD = {
      PaymentMethodType.efectivoUSD: 0,
      PaymentMethodType.efectivoVES: 0,
      PaymentMethodType.pagoMovil: 0,
      PaymentMethodType.puntoVenta: 0,
      PaymentMethodType.biopago: 0,
      PaymentMethodType.credito: 0,
    };

    for (final sale in activeSales) {
      for (final pay in sale.payments) {
        paymentMethodsUSD[pay.method] = (paymentMethodsUSD[pay.method] ?? 0) + pay.amountUSD;
      }
    }

    final customerAbonosTotalUSD = state.customerPayments.fold(0.0, (sum, p) => sum + p.amountUSD);

    return SingleChildScrollView(
      padding: EdgeInsets.all(isDesktop ? 20 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // KPI Grid
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: isDesktop ? 6 : (isTablet ? 3 : 2),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: isDesktop ? 1.35 : (isTablet ? 1.35 : 1.15),
            children: [
              _buildKPICard('TOTAL VENTAS (\$)', CurrencyFormatter.formatUSD(totalRevenueUSD), 'Facturación acumulada', Icons.attach_money, AppTheme.accentGreen),
              _buildKPICard('TOTAL VENTAS (VES)', CurrencyFormatter.formatVES(totalRevenueVES), 'Tasa: ${state.config.exchangeRateVES.toStringAsFixed(2)} Bs', Icons.trending_up, AppTheme.accentAmber),
              _buildKPICard('POR PAGAR PROVEEDORES', CurrencyFormatter.formatUSD(totalPendingSuppliersUSD), 'Cuentas por Pagar (CxP)', Icons.local_shipping_outlined, totalPendingSuppliersUSD > 0 ? AppTheme.accentRed : AppTheme.accentGreen),
              _buildKPICard('POR COBRAR CLIENTES', CurrencyFormatter.formatUSD(totalPendingCustomersUSD), '$customersWithDebtCount clientes con deuda', Icons.people_outline, totalPendingCustomersUSD > 0 ? AppTheme.accentAmber : AppTheme.accentGreen),
              _buildKPICard('FACTURAS ACTIVAS', '${activeSales.length}', 'Operaciones procesadas', Icons.receipt_long, AppTheme.primaryBlue),
              _buildKPICard('PRODUCTO LÍDER', leaderProduct != null ? leaderProduct.name : 'Sin ventas', leaderProduct != null ? '${leaderProduct.units} un. vendidas' : 'Catálogo sin movimientos', Icons.emoji_events, Colors.amber),
            ],
          ),
          const SizedBox(height: 16),

          // Two-column section on desktop: Top Products + Payment Methods Breakdown
          if (isDesktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: _buildTopProductsCard(top7Products)),
                const SizedBox(width: 14),
                Expanded(flex: 5, child: _buildPaymentMethodsCard(paymentMethodsUSD, customerAbonosTotalUSD, state.config.exchangeRateVES)),
              ],
            )
          else ...[
            _buildTopProductsCard(top7Products),
            const SizedBox(height: 14),
            _buildPaymentMethodsCard(paymentMethodsUSD, customerAbonosTotalUSD, state.config.exchangeRateVES),
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // TAB 2: GENERADOR DE REPORTES EN PDF
  // --------------------------------------------------------------------------
  Widget _buildPdfGeneratorTab(AppState state, bool isDesktop) {
    final now = DateTime.now();
    final categories = ['TODAS', ...state.categories.map((c) => c.name)];

    return SingleChildScrollView(
      padding: EdgeInsets.all(isDesktop ? 20 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner Informativo
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.primaryBlue.withValues(alpha: 0.4), width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.picture_as_pdf, color: AppTheme.primaryBlue, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CENTRO DE GENERACIÓN & EXPORTACIÓN DE REPORTES EN PDF',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Genera documentos oficiales con membrete fiscal de la empresa, numeración, desglose en USD y VES a tasa oficial BCV (${state.config.exchangeRateVES.toStringAsFixed(2)} Bs/\$), listos para imprimir o guardar.',
                        style: const TextStyle(fontSize: 12.5, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Grid of 6 Report Generators
          LayoutBuilder(
            builder: (context, constraints) {
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  // 1. Reporte de Ventas
                  _buildReportCard(
                    width: constraints.maxWidth >= 950 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth,
                    icon: Icons.receipt_long,
                    iconColor: AppTheme.accentGreen,
                    title: '1. Reporte de Ventas & Facturación',
                    description: 'Detalle de facturas emitidas, desglose por métodos de pago, totales recaudados en \$ y Bs.',
                    filterControls: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Período de Facturación:', style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildChoiceChip('Hoy', _salesDateFilter == 'today', () => setState(() => _salesDateFilter = 'today')),
                              const SizedBox(width: 6),
                              _buildChoiceChip('Esta Semana', _salesDateFilter == 'week', () => setState(() => _salesDateFilter = 'week')),
                              const SizedBox(width: 6),
                              _buildChoiceChip('Este Mes', _salesDateFilter == 'month', () => setState(() => _salesDateFilter = 'month')),
                              const SizedBox(width: 6),
                              _buildChoiceChip('Todo', _salesDateFilter == 'all', () => setState(() => _salesDateFilter = 'all')),
                              const SizedBox(width: 6),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final picked = await showDateRangePicker(
                                    context: context,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(now.year + 2),
                                    initialDateRange: _salesCustomRange ?? DateTimeRange(start: now.subtract(const Duration(days: 7)), end: now),
                                  );
                                  if (picked != null) {
                                    setState(() {
                                      _salesCustomRange = picked;
                                      _salesDateFilter = 'custom';
                                    });
                                  }
                                },
                                icon: const Icon(Icons.date_range, size: 14, color: AppTheme.accentAmber),
                                label: Text(
                                  _salesDateFilter == 'custom' && _salesCustomRange != null
                                      ? '${DateFormat('dd/MM').format(_salesCustomRange!.start)} - ${DateFormat('dd/MM').format(_salesCustomRange!.end)}'
                                      : 'Rango',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text('Estado de Factura:', style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildChoiceChip('Todas', _salesStatusFilter == 'all', () => setState(() => _salesStatusFilter = 'all')),
                              const SizedBox(width: 6),
                              _buildChoiceChip('Activas', _salesStatusFilter == 'active', () => setState(() => _salesStatusFilter = 'active')),
                              const SizedBox(width: 6),
                              _buildChoiceChip('Anuladas', _salesStatusFilter == 'voided', () => setState(() => _salesStatusFilter = 'voided')),
                              const SizedBox(width: 6),
                              _buildChoiceChip('Crédito', _salesStatusFilter == 'credit', () => setState(() => _salesStatusFilter = 'credit')),
                            ],
                          ),
                        ),
                      ],
                    ),
                    onGenerate: () => _openSalesPdf(state),
                  ),

                  // 2. Reporte de Inventario Total
                  _buildReportCard(
                    width: constraints.maxWidth >= 950 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth,
                    icon: Icons.inventory_2_outlined,
                    iconColor: AppTheme.primaryBlue,
                    title: '2. Reporte de Inventario & Valorización',
                    description: 'Existencias físicas, costo unitario, precio de venta, capital total invertido y valor de venta.',
                    filterControls: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Filtrar por Categoría:', style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: _inventoryCategoryFilter,
                          isDense: true,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            fillColor: const Color(0xFF131826),
                            filled: true,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          dropdownColor: const Color(0xFF171E2E),
                          items: categories.map((cat) => DropdownMenuItem(value: cat, child: Text(cat, style: const TextStyle(fontSize: 12)))).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _inventoryCategoryFilter = val);
                          },
                        ),
                      ],
                    ),
                    onGenerate: () => _openInventoryPdf(state),
                  ),

                  // 3. Reporte de Inventario Bajo Stock
                  _buildReportCard(
                    width: constraints.maxWidth >= 950 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth,
                    icon: Icons.warning_amber_rounded,
                    iconColor: AppTheme.accentRed,
                    title: '3. Reporte de Inventario Bajo Stock & Reposición',
                    description: 'Productos con existencias en punto crítico o agotadas, con cálculo del costo estimado de reposición.',
                    filterControls: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Umbral de Stock Mínimo:', style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                            Text('<= $_lowStockThreshold unidades', style: const TextStyle(fontSize: 11, color: AppTheme.accentRed, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            for (final thresh in [3, 5, 10, 15, 20]) ...[
                              _buildChoiceChip('$thresh un.', _lowStockThreshold == thresh, () => setState(() => _lowStockThreshold = thresh)),
                              const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ],
                    ),
                    onGenerate: () => _openLowStockPdf(state),
                  ),

                  // 4. Reporte de Movimientos / Kardex
                  _buildReportCard(
                    width: constraints.maxWidth >= 950 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth,
                    icon: Icons.sync_alt,
                    iconColor: Colors.purpleAccent,
                    title: '4. Reporte de Movimientos de Inventario (Kardex)',
                    description: 'Bitácora y trazabilidad de ingresos de mercancía por empaque, ventas POS, mermas y ajustes.',
                    filterControls: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Tipo de Operación:', style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildChoiceChip('Todos', _movementsTypeFilter == 'all', () => setState(() => _movementsTypeFilter = 'all')),
                              const SizedBox(width: 6),
                              _buildChoiceChip('Entradas', _movementsTypeFilter == 'entradas', () => setState(() => _movementsTypeFilter = 'entradas')),
                              const SizedBox(width: 6),
                              _buildChoiceChip('Ventas', _movementsTypeFilter == 'ventas', () => setState(() => _movementsTypeFilter = 'ventas')),
                              const SizedBox(width: 6),
                              _buildChoiceChip('Mermas', _movementsTypeFilter == 'mermas', () => setState(() => _movementsTypeFilter = 'mermas')),
                            ],
                          ),
                        ),
                      ],
                    ),
                    onGenerate: () => _openMovementsPdf(state),
                  ),

                  // 5. Reporte de Categorías
                  _buildReportCard(
                    width: constraints.maxWidth >= 950 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth,
                    icon: Icons.category_outlined,
                    iconColor: AppTheme.accentAmber,
                    title: '5. Reporte de Categorías & Departamentos',
                    description: 'Estructura general de departamentos, cantidad de productos asociados, existencias y valorización.',
                    filterControls: Text(
                      'Genera el catálogo completo con ${state.categories.length} categorías y ${state.products.length} productos registrados.',
                      style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                    ),
                    onGenerate: () => _openCategoriesPdf(state),
                  ),

                  // 6. Reporte de Clientes y CxC
                  _buildReportCard(
                    width: constraints.maxWidth >= 950 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth,
                    icon: Icons.people_alt_outlined,
                    iconColor: secondaryColor,
                    title: '6. Reporte de Clientes & Cuentas por Cobrar (CxC)',
                    description: 'Directorio comercial de clientes, límites de crédito asignados, saldo deudor pendiente y estado de cartera.',
                    filterControls: Text(
                      'Auditoría consolidada para ${state.customers.length} clientes registrados (${state.customers.where((c) => c.hasDebt).length} con saldo deudor).',
                      style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                    ),
                    onGenerate: () => _openCustomersPdf(state),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // WIDGET BUILDERS
  // --------------------------------------------------------------------------
  static const Color secondaryColor = Color(0xFF0D9488);

  Widget _buildReportCard({
    required double width,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String description,
    required Widget filterControls,
    required VoidCallback onGenerate,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF171E2E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderDark, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: Colors.white)),
                    const SizedBox(height: 3),
                    Text(description, style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF111624),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.borderDark.withValues(alpha: 0.6)),
            ),
            child: filterControls,
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ElevatedButton.icon(
                onPressed: onGenerate,
                icon: const Icon(Icons.picture_as_pdf, size: 16),
                label: const Text('GENERAR REPORTE EN PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChoiceChip(String label, bool isSelected, VoidCallback onSelect) {
    return InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryBlue : const Color(0xFF131826),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: isSelected ? AppTheme.primaryBlue : AppTheme.borderDark),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? Colors.white : AppTheme.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildKPICard(String title, String value, String subtitle, IconData icon, Color color) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withValues(alpha: 0.25), width: 1.2),
      ),
      color: AppTheme.surfaceDark,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 10, color: AppTheme.textMuted, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(icon, size: 16, color: color),
              ],
            ),
            Text(
              value,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color, fontFamily: 'monospace'),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 9.5, color: AppTheme.textMuted),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopProductsCard(List<_ProductSalesData> topProducts) {
    final maxUnits = topProducts.isNotEmpty ? topProducts.first.units : 1;
    return Card(
      color: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.borderDark),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Top Productos Más Vendidos (Proporción)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 3),
            const Text('Basado en unidades despachadas en facturas activas.', style: TextStyle(color: AppTheme.textMuted, fontSize: 11)),
            const SizedBox(height: 14),
            if (topProducts.isEmpty)
              const SizedBox(
                height: 160,
                child: Center(child: Text('No hay ventas registradas aún.', style: TextStyle(color: AppTheme.textMuted))),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: topProducts.length,
                itemBuilder: (context, index) {
                  final item = topProducts[index];
                  final proportion = (item.units / maxUnits).clamp(0.0, 1.0);
                  final barColor = Colors.primaries[index % Colors.primaries.length];

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '#${index + 1} ${item.name}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${item.units} un. (${CurrencyFormatter.formatUSD(item.revenueUSD)})',
                              style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace', fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: proportion,
                            minHeight: 8,
                            backgroundColor: AppTheme.primaryDark,
                            valueColor: AlwaysStoppedAnimation<Color>(barColor),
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
    );
  }

  Widget _buildPaymentMethodsCard(Map<PaymentMethodType, double> methods, double abonosTotalUSD, double rate) {
    return Card(
      color: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.borderDark),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Distribución por Métodos de Pago & Cobranzas', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 3),
            const Text('Montos recaudados en caja y estado de cartera a crédito.', style: TextStyle(color: AppTheme.textMuted, fontSize: 11)),
            const SizedBox(height: 14),
            _buildMethodRow(Icons.attach_money, 'Efectivo USD (\$)', methods[PaymentMethodType.efectivoUSD] ?? 0.0, rate, AppTheme.accentGreen),
            _buildMethodRow(Icons.currency_bitcoin, 'USDT / Crypto (Binance P2P)', 0.0, rate, Colors.orange),
            _buildMethodRow(Icons.money, 'Efectivo VES (Bs)', methods[PaymentMethodType.efectivoVES] ?? 0.0, rate, AppTheme.accentAmber),
            _buildMethodRow(Icons.phone_android, 'Pago Móvil (Bs)', methods[PaymentMethodType.pagoMovil] ?? 0.0, rate, AppTheme.primaryBlue),
            _buildMethodRow(Icons.credit_card, 'Punto de Venta (Bs)', methods[PaymentMethodType.puntoVenta] ?? 0.0, rate, Colors.purpleAccent),
            _buildMethodRow(Icons.fingerprint, 'BioPago (Bs)', methods[PaymentMethodType.biopago] ?? 0.0, rate, Colors.teal),
            _buildMethodRow(Icons.receipt_outlined, 'Crédito Pendiente por Cobrar (CxC)', methods[PaymentMethodType.credito] ?? 0.0, rate, AppTheme.accentAmber),
            _buildMethodRow(Icons.payments, 'Abonos Recaudados de Clientes (CxC)', abonosTotalUSD, rate, AppTheme.accentGreen),
          ],
        ),
      ),
    );
  }

  Widget _buildMethodRow(IconData icon, String name, double amountUSD, double rate, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                Text(
                  'Equiv. ${CurrencyFormatter.formatVES(amountUSD * rate)}',
                  style: const TextStyle(fontSize: 10, color: AppTheme.textMuted, fontFamily: 'monospace'),
                ),
              ],
            ),
          ),
          Text(
            CurrencyFormatter.formatUSD(amountUSD),
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: color, fontFamily: 'monospace'),
          ),
        ],
      ),
    );
  }
}

class _ProductSalesData {
  final String name;
  final int units;
  final double revenueUSD;

  _ProductSalesData({
    required this.name,
    required this.units,
    required this.revenueUSD,
  });
}
