import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../inventory/domain/entities/inventory_movement.dart';
import '../../../pos_billing/domain/entities/payment_line.dart';
import '../../../pos_billing/domain/entities/sale.dart';
import '../../../pos_billing/presentation/widgets/receipt_modal.dart';
import '../widgets/sale_details_modal.dart';

enum HistoryDateFilter {
  all,
  today,
  thisWeek,
  thisMonth,
  custom,
}

enum HistoryStatusFilter {
  all,
  active,
  voided,
  credit,
  cash,
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _voidReasonController = TextEditingController();

  String _searchQuery = '';
  HistoryDateFilter _dateFilter = HistoryDateFilter.all;
  HistoryStatusFilter _statusFilter = HistoryStatusFilter.all;
  DateTimeRange? _customDateRange;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    _voidReasonController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _customDateRange ??
          DateTimeRange(
            start: DateTime(now.year, now.month, now.day).subtract(const Duration(days: 7)),
            end: now,
          ),
      helpText: 'Seleccionar Rango de Fechas para Facturas',
      cancelText: 'Cancelar',
      confirmText: 'Aplicar Filtro',
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppTheme.primaryBlue,
              onPrimary: Colors.white,
              surface: Color(0xFF171E2E),
              onSurface: Colors.white,
            ), dialogTheme: DialogThemeData(backgroundColor: const Color(0xFF131826)),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _customDateRange = picked;
        _dateFilter = HistoryDateFilter.custom;
      });
    }
  }

  void _clearFilters() {
    setState(() {
      _searchCtrl.clear();
      _searchQuery = '';
      _dateFilter = HistoryDateFilter.all;
      _statusFilter = HistoryStatusFilter.all;
      _customDateRange = null;
    });
  }

  bool _isSaleInDateRange(Sale sale) {
    if (_dateFilter == HistoryDateFilter.all) return true;

    DateTime saleDate;
    try {
      saleDate = DateTime.parse(sale.createdAt);
    } catch (_) {
      return true;
    }

    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);

    switch (_dateFilter) {
      case HistoryDateFilter.today:
        return saleDate.isAfter(startOfToday.subtract(const Duration(seconds: 1))) &&
            saleDate.isBefore(endOfToday.add(const Duration(seconds: 1)));
      case HistoryDateFilter.thisWeek:
        final startOfWeek = startOfToday.subtract(Duration(days: now.weekday - 1));
        return saleDate.isAfter(startOfWeek.subtract(const Duration(seconds: 1))) &&
            saleDate.isBefore(endOfToday.add(const Duration(seconds: 1)));
      case HistoryDateFilter.thisMonth:
        final startOfMonth = DateTime(now.year, now.month, 1);
        return saleDate.isAfter(startOfMonth.subtract(const Duration(seconds: 1))) &&
            saleDate.isBefore(endOfToday.add(const Duration(seconds: 1)));
      case HistoryDateFilter.custom:
        if (_customDateRange == null) return true;
        final start = DateTime(_customDateRange!.start.year, _customDateRange!.start.month, _customDateRange!.start.day);
        final end = DateTime(_customDateRange!.end.year, _customDateRange!.end.month, _customDateRange!.end.day, 23, 59, 59);
        return saleDate.isAfter(start.subtract(const Duration(seconds: 1))) &&
            saleDate.isBefore(end.add(const Duration(seconds: 1)));
      case HistoryDateFilter.all:
        return true;
    }
  }

  bool _isSaleMatchingStatus(Sale sale) {
    switch (_statusFilter) {
      case HistoryStatusFilter.all:
        return true;
      case HistoryStatusFilter.active:
        return !sale.isVoided;
      case HistoryStatusFilter.voided:
        return sale.isVoided;
      case HistoryStatusFilter.credit:
        return sale.isCredit || sale.payments.any((p) => p.method == PaymentMethodType.credito);
      case HistoryStatusFilter.cash:
        return !sale.isCredit && !sale.payments.any((p) => p.method == PaymentMethodType.credito);
    }
  }

  bool _isSaleMatchingSearch(Sale sale) {
    if (_searchQuery.isEmpty) return true;

    final invoice = sale.invoiceNumber.toLowerCase();
    final customer = (sale.customerName ?? '').toLowerCase();
    final rif = (sale.customerRif ?? '').toLowerCase();
    final cashier = sale.cashierName.toLowerCase();
    final products = sale.items.map((i) => i.productName.toLowerCase()).join(' ');
    final references = sale.payments.map((p) => (p.referenceNumber ?? '').toLowerCase()).join(' ');

    return invoice.contains(_searchQuery) ||
        customer.contains(_searchQuery) ||
        rif.contains(_searchQuery) ||
        cashier.contains(_searchQuery) ||
        products.contains(_searchQuery) ||
        references.contains(_searchQuery);
  }

  void _showVoidDialog(BuildContext context, AppState state, String saleId) {
    _voidReasonController.clear();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF171E2E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppTheme.borderDark)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppTheme.accentRed, size: 22),
              SizedBox(width: 10),
              Text('Anular Factura de Venta', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Esta acción anulará la factura en el sistema y devolverá automáticamente la mercancía al inventario. Indique el motivo del descarte:',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _voidReasonController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Motivo de la Anulación *',
                  prefixIcon: Icon(Icons.comment_outlined),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white)),
            ),
            ElevatedButton(
              onPressed: () {
                if (_voidReasonController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Indique un motivo para la anulación'), backgroundColor: AppTheme.accentRed),
                  );
                  return;
                }
                state.voidSale(saleId, _voidReasonController.text.trim());
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Factura anulada y stock devuelto con éxito'), backgroundColor: AppTheme.accentGreen),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentRed),
              child: const Text('ANULAR FACTURA'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final rate = state.config.exchangeRateVES;
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    // Filter sales
    final filteredSales = state.sales.where((sale) {
      return _isSaleInDateRange(sale) && _isSaleMatchingStatus(sale) && _isSaleMatchingSearch(sale);
    }).toList();

    // Stats calculations for filtered view
    final totalFilteredUSD = filteredSales.where((s) => !s.isVoided).fold(0.0, (sum, s) => sum + s.totalUSD);
    final totalFilteredVES = totalFilteredUSD * rate;
    final totalVoidedCount = filteredSales.where((s) => s.isVoided).length;
    final totalCreditCount = filteredSales.where((s) => s.isCredit && !s.isVoided).length;

    Widget buildSalesTab() {
      return Column(
        children: [
          // ------------------------------------------------------------------
          // PANEL DE BÚSQUEDA Y FILTROS
          // ------------------------------------------------------------------
          Container(
            padding: EdgeInsets.all(isDesktop ? 16 : 12),
            decoration: BoxDecoration(
              color: const Color(0xFF171E2E),
              border: Border(bottom: BorderSide(color: AppTheme.borderDark.withValues(alpha: 0.8))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Fila 1: Barra de Búsqueda y Botón de Rango de Fecha
                Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText: 'Buscar por # Factura, Cliente, Cédula/RIF, Producto o Cajero...',
                          prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.primaryBlue),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () => _searchCtrl.clear(),
                                  tooltip: 'Limpiar búsqueda',
                                )
                              : null,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Botón Selector de Rango Personalizado
                    OutlinedButton.icon(
                      onPressed: _pickCustomDateRange,
                      icon: const Icon(Icons.date_range, size: 18, color: AppTheme.accentAmber),
                      label: Text(
                        _customDateRange != null && _dateFilter == HistoryDateFilter.custom
                            ? '${DateFormat('dd/MM').format(_customDateRange!.start)} - ${DateFormat('dd/MM/yy').format(_customDateRange!.end)}'
                            : (isDesktop ? 'Rango de Fecha' : 'Fechas'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: _customDateRange != null ? AppTheme.accentAmber : Colors.white,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        side: BorderSide(
                          color: _customDateRange != null ? AppTheme.accentAmber : AppTheme.borderDark,
                          width: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Botón de Actualizar / Refrescar
                    OutlinedButton.icon(
                      onPressed: () async {
                        await state.refreshSales();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Historial de ventas y bitácora actualizados con éxito'),
                              backgroundColor: AppTheme.accentGreen,
                              duration: Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.refresh, size: 18, color: AppTheme.accentGreen),
                      label: Text(
                        isDesktop ? 'Actualizar' : '',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppTheme.accentGreen),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 14 : 10, vertical: 12),
                        side: const BorderSide(color: AppTheme.accentGreen, width: 1.2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Fila 2: Chips de Rango de Fecha y Estados
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      // Filtros Rápidos de Fecha
                      const Text('Fecha: ', style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 4),
                      _buildDateChip('Todas', HistoryDateFilter.all),
                      const SizedBox(width: 4),
                      _buildDateChip('Hoy', HistoryDateFilter.today),
                      const SizedBox(width: 4),
                      _buildDateChip('Esta Semana', HistoryDateFilter.thisWeek),
                      const SizedBox(width: 4),
                      _buildDateChip('Este Mes', HistoryDateFilter.thisMonth),
                      if (_customDateRange != null) ...[
                        const SizedBox(width: 4),
                        _buildDateChip('Personalizado', HistoryDateFilter.custom),
                      ],

                      const SizedBox(width: 16),
                      Container(height: 18, width: 1, color: AppTheme.borderDark),
                      const SizedBox(width: 16),

                      // Filtros de Estado
                      const Text('Estado: ', style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 4),
                      _buildStatusChip('Todas', HistoryStatusFilter.all),
                      const SizedBox(width: 4),
                      _buildStatusChip('Activas', HistoryStatusFilter.active),
                      const SizedBox(width: 4),
                      _buildStatusChip('Anuladas', HistoryStatusFilter.voided),
                      const SizedBox(width: 4),
                      _buildStatusChip('A Crédito', HistoryStatusFilter.credit),
                      const SizedBox(width: 4),
                      _buildStatusChip('Contado', HistoryStatusFilter.cash),

                      if (_searchQuery.isNotEmpty || _dateFilter != HistoryDateFilter.all || _statusFilter != HistoryStatusFilter.all) ...[
                        const SizedBox(width: 12),
                        TextButton.icon(
                          onPressed: _clearFilters,
                          icon: const Icon(Icons.filter_alt_off, size: 15, color: AppTheme.accentRed),
                          label: const Text('Limpiar Filtros', style: TextStyle(fontSize: 11.5, color: AppTheme.accentRed, fontWeight: FontWeight.bold)),
                          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ------------------------------------------------------------------
          // BARRA RESUMEN DE VENTAS FILTRADAS
          // ------------------------------------------------------------------
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: const Color(0xFF131826),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.receipt_outlined, size: 16, color: AppTheme.textMuted),
                    const SizedBox(width: 6),
                    Text(
                      '${filteredSales.length} ${filteredSales.length == 1 ? 'factura encontrada' : 'facturas encontradas'}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70),
                    ),
                    if (totalCreditCount > 0) ...[
                      const SizedBox(width: 8),
                      Text('•  $totalCreditCount a crédito', style: const TextStyle(fontSize: 11.5, color: AppTheme.accentAmber)),
                    ],
                    if (totalVoidedCount > 0) ...[
                      const SizedBox(width: 8),
                      Text('•  $totalVoidedCount anuladas', style: const TextStyle(fontSize: 11.5, color: AppTheme.accentRed)),
                    ],
                  ],
                ),
                Row(
                  children: [
                    const Text('Total en Filtro: ', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                    Text(
                      '${CurrencyFormatter.formatUSD(totalFilteredUSD)} USD',
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppTheme.accentGreen, fontFamily: 'monospace'),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '(${CurrencyFormatter.formatVES(totalFilteredVES)})',
                      style: const TextStyle(fontSize: 11.5, color: AppTheme.accentAmber, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(color: AppTheme.borderDark, height: 1),

          // ------------------------------------------------------------------
          // LISTA DE FACTURAS
          // ------------------------------------------------------------------
          Expanded(
            child: filteredSales.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _searchQuery.isNotEmpty || _dateFilter != HistoryDateFilter.all
                                ? Icons.search_off
                                : Icons.receipt_long,
                            size: 48,
                            color: AppTheme.textMuted.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _searchQuery.isNotEmpty || _dateFilter != HistoryDateFilter.all
                                ? 'No se encontraron facturas con los filtros aplicados'
                                : 'No hay facturas registradas en el sistema',
                            style: const TextStyle(color: AppTheme.textMuted, fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Intenta seleccionar otro rango de fechas o cambiar el término de búsqueda.',
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                          ),
                          if (_searchQuery.isNotEmpty || _dateFilter != HistoryDateFilter.all || _statusFilter != HistoryStatusFilter.all) ...[
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: _clearFilters,
                              icon: const Icon(Icons.refresh, size: 16),
                              label: const Text('Mostrar Todas las Facturas'),
                              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filteredSales.length,
                    itemBuilder: (context, index) {
                      final sale = filteredSales[index];
                      final date = DateFormat('dd/MM/yyyy hh:mm a').format(DateTime.parse(sale.createdAt));
                      final isCredit = sale.isCredit || sale.payments.any((p) => p.method == PaymentMethodType.credito);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        color: sale.isVoided
                            ? AppTheme.accentRed.withValues(alpha: 0.05)
                            : (isCredit ? const Color(0xFF1B2030) : AppTheme.surfaceDark),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: sale.isVoided
                                ? AppTheme.accentRed.withValues(alpha: 0.35)
                                : (isCredit ? AppTheme.accentAmber.withValues(alpha: 0.35) : AppTheme.borderDark),
                            width: 1.2,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (ctx) => SaleDetailsModal(
                                sale: sale,
                                onVoidRequested: sale.isVoided
                                    ? null
                                    : () {
                                        Navigator.pop(ctx);
                                        _showVoidDialog(context, state, sale.id);
                                      },
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Row(
                              children: [
                                // Icono y Estado
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: sale.isVoided
                                        ? AppTheme.accentRed.withValues(alpha: 0.15)
                                        : (isCredit ? AppTheme.accentAmber.withValues(alpha: 0.15) : AppTheme.primaryBlue.withValues(alpha: 0.15)),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    sale.isVoided
                                        ? Icons.cancel_outlined
                                        : (isCredit ? Icons.assignment_turned_in_outlined : Icons.receipt_long),
                                    color: sale.isVoided
                                        ? AppTheme.accentRed
                                        : (isCredit ? AppTheme.accentAmber : AppTheme.primaryBlue),
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 14),

                                // Información de la Factura
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            sale.invoiceNumber,
                                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white),
                                          ),
                                          const SizedBox(width: 8),
                                          if (sale.isVoided)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                              decoration: BoxDecoration(color: AppTheme.accentRed.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
                                              child: const Text('ANULADA', style: TextStyle(color: AppTheme.accentRed, fontSize: 9.5, fontWeight: FontWeight.w900)),
                                            )
                                          else if (isCredit)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                              decoration: BoxDecoration(color: AppTheme.accentAmber.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
                                              child: const Text('A CRÉDITO', style: TextStyle(color: AppTheme.accentAmber, fontSize: 9.5, fontWeight: FontWeight.w900)),
                                            )
                                          else
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                              decoration: BoxDecoration(color: AppTheme.accentGreen.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
                                              child: const Text('ACTIVA', style: TextStyle(color: AppTheme.accentGreen, fontSize: 9.5, fontWeight: FontWeight.w900)),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          const Icon(Icons.person_outline, size: 14, color: AppTheme.textMuted),
                                          const SizedBox(width: 4),
                                          Text(
                                            sale.customerName?.isNotEmpty == true ? sale.customerName! : 'Consumidor Final',
                                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white70),
                                          ),
                                          if (sale.customerRif != null && sale.customerRif!.isNotEmpty) ...[
                                            const SizedBox(width: 6),
                                            Text('(${sale.customerRif})', style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Fecha: $date  •  Cajero: ${sale.cashierName}  •  ${sale.items.length} ${sale.items.length == 1 ? 'artículo' : 'artículos'}',
                                        style: const TextStyle(color: AppTheme.textMuted, fontSize: 11.5),
                                      ),
                                      if (sale.isVoided && sale.voidReason != null)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 3),
                                          child: Text('Motivo: "${sale.voidReason}"', style: const TextStyle(color: AppTheme.accentRed, fontSize: 11, fontStyle: FontStyle.italic)),
                                        ),
                                    ],
                                  ),
                                ),

                                // Monto Total y Menú de Acciones
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      CurrencyFormatter.formatUSD(sale.totalUSD),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                        color: sale.isVoided
                                            ? AppTheme.textMuted
                                            : (isCredit ? AppTheme.accentAmber : AppTheme.accentGreen),
                                        fontFamily: 'monospace',
                                        decoration: sale.isVoided ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                    Text(
                                      CurrencyFormatter.formatVES(sale.totalVES),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: sale.isVoided ? AppTheme.textMuted : AppTheme.accentAmber,
                                        fontFamily: 'monospace',
                                        decoration: sale.isVoided ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 8),

                                PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert, color: AppTheme.textMuted),
                                  color: const Color(0xFF171E2E),
                                  onSelected: (val) {
                                    if (val == 'detalles') {
                                      showDialog(
                                        context: context,
                                        builder: (ctx) => SaleDetailsModal(
                                          sale: sale,
                                          onVoidRequested: sale.isVoided
                                              ? null
                                              : () {
                                                  Navigator.pop(ctx);
                                                  _showVoidDialog(context, state, sale.id);
                                                },
                                        ),
                                      );
                                    } else if (val == 'ticket') {
                                      showDialog(context: context, builder: (context) => ReceiptModal(sale: sale));
                                    } else if (val == 'anular') {
                                      _showVoidDialog(context, state, sale.id);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(
                                      value: 'detalles',
                                      child: Row(
                                        children: [
                                          Icon(Icons.receipt_long, size: 16, color: AppTheme.primaryBlue),
                                          SizedBox(width: 8),
                                          Text('Ver Detalles'),
                                        ],
                                      ),
                                    ),
                                    const PopupMenuItem(
                                      value: 'ticket',
                                      child: Row(
                                        children: [
                                          Icon(Icons.print_outlined, size: 16, color: AppTheme.textMuted),
                                          SizedBox(width: 8),
                                          Text('Ver Ticket'),
                                        ],
                                      ),
                                    ),
                                    if (!sale.isVoided)
                                      const PopupMenuItem(
                                        value: 'anular',
                                        child: Row(
                                          children: [
                                            Icon(Icons.cancel_outlined, size: 16, color: AppTheme.accentRed),
                                            SizedBox(width: 8),
                                            Text('Anular Factura', style: TextStyle(color: AppTheme.accentRed)),
                                          ],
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
                  ),
          ),
        ],
      );
    }

    Widget buildMovementsTab() {
      return state.movements.isEmpty
          ? const Center(
              child: Text('No hay movimientos registrados', style: TextStyle(color: AppTheme.textMuted)),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: state.movements.length,
              itemBuilder: (context, index) {
                final mov = state.movements[index];
                final date = DateFormat('dd/MM/yyyy hh:mm a').format(DateTime.parse(mov.timestamp));

                final isAdd = mov.type == MovementType.entradaEmpaque || mov.type == MovementType.anulacionVenta;
                final isMerma = mov.type == MovementType.retiroMerma ||
                    mov.type == MovementType.retiroVencimiento ||
                    mov.type == MovementType.retiroPerdida ||
                    mov.type == MovementType.retiroUsoInterno;
                final isCxC = mov.type == MovementType.creditoCliente;
                final isAbono = mov.type == MovementType.abonoCliente;
                final isCxP = mov.type == MovementType.pagoProveedor;

                IconData iconData = Icons.swap_horiz;
                Color color = AppTheme.primaryBlue;
                String badgeText = '-${mov.quantityUnits} un.';

                if (isAdd) {
                  iconData = Icons.arrow_upward;
                  color = AppTheme.accentGreen;
                  badgeText = '+${mov.quantityUnits} un.';
                } else if (isMerma) {
                  iconData = Icons.arrow_downward;
                  color = AppTheme.accentRed;
                  badgeText = '-${mov.quantityUnits} un.';
                } else if (isCxC) {
                  iconData = Icons.account_balance_wallet_outlined;
                  color = AppTheme.accentAmber;
                  badgeText = CurrencyFormatter.formatUSD(mov.totalCostUSD ?? 0.0);
                } else if (isAbono) {
                  iconData = Icons.payments_outlined;
                  color = AppTheme.accentGreen;
                  badgeText = '+${CurrencyFormatter.formatUSD(mov.totalCostUSD ?? 0.0)}';
                } else if (isCxP) {
                  iconData = Icons.local_shipping_outlined;
                  color = Colors.purpleAccent;
                  badgeText = '-${CurrencyFormatter.formatUSD(mov.totalCostUSD ?? 0.0)}';
                } else {
                  iconData = Icons.shopping_bag_outlined;
                  color = AppTheme.primaryBlue;
                  badgeText = '-${mov.quantityUnits} un.';
                }

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  color: AppTheme.surfaceDark,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: color.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: color.withValues(alpha: 0.15),
                              child: Icon(
                                iconData,
                                color: color,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    mov.productName,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          mov.type.displayName.toUpperCase(),
                                          style: TextStyle(
                                            color: color,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        date,
                                        style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: color.withValues(alpha: 0.3)),
                              ),
                              child: Text(
                                badgeText,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  color: color,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryDark,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.borderDark),
                          ),
                          child: Column(
                            children: [
                              Wrap(
                                spacing: 16,
                                runSpacing: 8,
                                children: [
                                  if (mov.packageCount != null && mov.unitsPerPackage != null)
                                    _buildMetricChip(
                                      icon: Icons.inventory_2_outlined,
                                      label: 'Empaques Registrados',
                                      value: '${mov.packageCount} emp. x ${mov.unitsPerPackage} un.',
                                      valueColor: Colors.white,
                                    ),
                                  if (mov.packageCostUSD != null && mov.packageCostUSD! > 0)
                                    _buildMetricChip(
                                      icon: Icons.attach_money,
                                      label: 'Costo x Empaque',
                                      value: CurrencyFormatter.formatUSD(mov.packageCostUSD!),
                                      valueColor: AppTheme.accentAmber,
                                    ),
                                  if (mov.unitCostUSD != null && mov.unitCostUSD! > 0)
                                    _buildMetricChip(
                                      icon: Icons.sell_outlined,
                                      label: 'Costo Unitario',
                                      value: CurrencyFormatter.formatUSD(mov.unitCostUSD!),
                                      valueColor: AppTheme.accentAmber,
                                    ),
                                  if (mov.unitPriceUSD != null && mov.unitPriceUSD! > 0)
                                    _buildMetricChip(
                                      icon: Icons.price_check,
                                      label: 'Precio Venta',
                                      value: CurrencyFormatter.formatUSD(mov.unitPriceUSD!),
                                      valueColor: AppTheme.primaryBlue,
                                    ),
                                  if (mov.totalCostUSD != null && mov.totalCostUSD! > 0)
                                    _buildMetricChip(
                                      icon: Icons.account_balance_wallet_outlined,
                                      label: 'Valor Total Operación',
                                      value: '${CurrencyFormatter.formatUSD(mov.totalCostUSD!)} (${CurrencyFormatter.formatVES(mov.totalCostUSD! * rate)})',
                                      valueColor: AppTheme.accentGreen,
                                    ),
                                  if (mov.previousStock != null && mov.newStock != null)
                                    _buildMetricChip(
                                      icon: Icons.swap_horiz,
                                      label: 'Transición Stock',
                                      value: '${mov.previousStock} un. ➔ ${mov.newStock} un.',
                                      valueColor: Colors.white,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Detalle: ${mov.reason}',
                                style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.person_outline, size: 13, color: AppTheme.textMuted),
                                const SizedBox(width: 4),
                                Text(
                                  mov.userName,
                                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ],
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

    return Scaffold(
      appBar: TabBar(
        controller: _tabController,
        isScrollable: MediaQuery.of(context).size.width < 500,
        labelColor: AppTheme.primaryBlue,
        unselectedLabelColor: AppTheme.textMuted,
        indicatorColor: AppTheme.primaryBlue,
        tabs: const [
          Tab(icon: Icon(Icons.receipt_long), text: 'Historial de Ventas'),
          Tab(icon: Icon(Icons.sync_alt), text: 'Bitácora de Auditoría'),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          buildSalesTab(),
          buildMovementsTab(),
        ],
      ),
    );
  }

  Widget _buildDateChip(String label, HistoryDateFilter filter) {
    final isSelected = _dateFilter == filter;
    return FilterChip(
      selected: isSelected,
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 11,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? Colors.white : AppTheme.textMuted,
      ),
      backgroundColor: const Color(0xFF131826),
      selectedColor: AppTheme.primaryBlue,
      checkmarkColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
      visualDensity: VisualDensity.compact,
      side: BorderSide(color: isSelected ? AppTheme.primaryBlue : AppTheme.borderDark),
      onSelected: (_) {
        setState(() {
          _dateFilter = filter;
          if (filter != HistoryDateFilter.custom) {
            _customDateRange = null;
          }
        });
      },
    );
  }

  Widget _buildStatusChip(String label, HistoryStatusFilter filter) {
    final isSelected = _statusFilter == filter;
    return FilterChip(
      selected: isSelected,
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 11,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? Colors.white : AppTheme.textMuted,
      ),
      backgroundColor: const Color(0xFF131826),
      selectedColor: AppTheme.accentGreen,
      checkmarkColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
      visualDensity: VisualDensity.compact,
      side: BorderSide(color: isSelected ? AppTheme.accentGreen : AppTheme.borderDark),
      onSelected: (_) {
        setState(() => _statusFilter = filter);
      },
    );
  }

  Widget _buildMetricChip({
    required IconData icon,
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppTheme.textMuted),
        const SizedBox(width: 4),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 9, fontWeight: FontWeight.w500),
            ),
            Text(
              value,
              style: TextStyle(color: valueColor, fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
            ),
          ],
        ),
      ],
    );
  }
}
