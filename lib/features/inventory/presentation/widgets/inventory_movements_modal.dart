import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/inventory_movement.dart';

class InventoryMovementsModal extends StatefulWidget {
  final String? initialProductId;

  const InventoryMovementsModal({super.key, this.initialProductId});

  @override
  State<InventoryMovementsModal> createState() => _InventoryMovementsModalState();
}

class _InventoryMovementsModalState extends State<InventoryMovementsModal> {
  String? _selectedProductId;
  String _selectedTypeFilter = 'TODOS';
  String _searchTerm = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedProductId = widget.initialProductId;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final rate = state.config.exchangeRateVES;
    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 800;

    // Filter movements list (strictly physical inventory product movements)
    final filteredMovements = state.movements.where((mov) {
      // 0. Filter out financial transactions (abonos / pagos)
      if (mov.type == MovementType.abonoCliente || mov.type == MovementType.pagoProveedor) {
        return false;
      }

      // 1. Filter by product
      if (_selectedProductId != null && _selectedProductId!.isNotEmpty && _selectedProductId != 'TODOS') {
        if (mov.productId != _selectedProductId) return false;
      }

      // 2. Filter by type
      if (_selectedTypeFilter != 'TODOS') {
        if (_selectedTypeFilter == 'ENTRADAS' &&
            mov.type != MovementType.entradaEmpaque &&
            mov.type != MovementType.anulacionVenta) {
          return false;
        }
        if (_selectedTypeFilter == 'VENTAS' &&
            mov.type != MovementType.venta &&
            mov.type != MovementType.creditoCliente) {
          return false;
        }
        if (_selectedTypeFilter == 'MERMAS' &&
            mov.type != MovementType.retiroMerma &&
            mov.type != MovementType.retiroVencimiento &&
            mov.type != MovementType.retiroPerdida &&
            mov.type != MovementType.retiroUsoInterno) {
          return false;
        }
      }

      // 3. Filter by search text
      if (_searchTerm.trim().isNotEmpty) {
        final q = _searchTerm.toLowerCase().trim();
        final matchesName = mov.productName.toLowerCase().contains(q);
        final matchesReason = mov.reason.toLowerCase().contains(q);
        final matchesUser = mov.userName.toLowerCase().contains(q);
        final matchesType = mov.type.displayName.toLowerCase().contains(q);
        if (!matchesName && !matchesReason && !matchesUser && !matchesType) {
          return false;
        }
      }

      return true;
    }).toList();

    // Summary calculations
    int totalEntriesUnits = 0;
    int totalExitsUnits = 0;
    int totalWasteUnits = 0;
    double totalEntriesCostUSD = 0.0;
    double totalExitsCostUSD = 0.0;

    for (final m in filteredMovements) {
      final qty = m.quantityUnits;
      final cost = m.totalCostUSD ?? (qty * (m.unitCostUSD ?? 0.0));

      if (m.type == MovementType.entradaEmpaque || m.type == MovementType.anulacionVenta) {
        totalEntriesUnits += qty;
        totalEntriesCostUSD += cost;
      } else if (m.type == MovementType.retiroMerma ||
          m.type == MovementType.retiroVencimiento ||
          m.type == MovementType.retiroPerdida ||
          m.type == MovementType.retiroUsoInterno) {
        totalWasteUnits += qty;
        totalExitsUnits += qty;
        totalExitsCostUSD += cost;
      } else if (m.type == MovementType.venta || m.type == MovementType.creditoCliente) {
        totalExitsUnits += qty;
        totalExitsCostUSD += cost;
      }
    }

    return Dialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderDark, width: 1.5),
      ),
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 8 : 24,
        vertical: isMobile ? 12 : 24,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isMobile ? double.infinity : 1380,
          maxHeight: screenSize.height * 0.92,
        ),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 14 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. DIALOG HEADER (Spacious & Scaled)
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.history, color: AppTheme.primaryBlue, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Historial de Movimientos de Inventario (Kardex)',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: isMobile ? 16 : 20, color: Colors.white),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Auditoría y trazabilidad completa de entradas, ventas, mermas y ajustes de stock',
                          style: TextStyle(color: AppTheme.textMuted, fontSize: isMobile ? 11 : 13),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: AppTheme.textMuted, size: 22),
                    tooltip: 'Cerrar',
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // 2. KPI SUMMARY CARDS (Responsive Grid/Row)
              if (isMobile)
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: (screenSize.width - 48 - 10) / 2,
                      child: _buildKPICard(
                        title: 'ENTRADAS',
                        value: '+$totalEntriesUnits un.',
                        subvalue: CurrencyFormatter.formatUSD(totalEntriesCostUSD),
                        color: AppTheme.accentGreen,
                        icon: Icons.arrow_upward,
                        isMobile: true,
                      ),
                    ),
                    SizedBox(
                      width: (screenSize.width - 48 - 10) / 2,
                      child: _buildKPICard(
                        title: 'SALIDAS TOTALES',
                        value: '-$totalExitsUnits un.',
                        subvalue: CurrencyFormatter.formatUSD(totalExitsCostUSD),
                        color: AppTheme.primaryBlue,
                        icon: Icons.arrow_downward,
                        isMobile: true,
                      ),
                    ),
                    SizedBox(
                      width: (screenSize.width - 48 - 10) / 2,
                      child: _buildKPICard(
                        title: 'MERMAS / DESCARTE',
                        value: '-$totalWasteUnits un.',
                        subvalue: 'Pérdidas',
                        color: AppTheme.accentRed,
                        icon: Icons.remove_circle_outline,
                        isMobile: true,
                      ),
                    ),
                    SizedBox(
                      width: (screenSize.width - 48 - 10) / 2,
                      child: _buildKPICard(
                        title: 'MOVIMIENTOS',
                        value: '${filteredMovements.length}',
                        subvalue: 'Registrados',
                        color: AppTheme.accentAmber,
                        icon: Icons.receipt_long_outlined,
                        isMobile: true,
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _buildKPICard(
                        title: 'ENTRADAS TOTALES',
                        value: '+$totalEntriesUnits un.',
                        subvalue: CurrencyFormatter.formatUSD(totalEntriesCostUSD),
                        color: AppTheme.accentGreen,
                        icon: Icons.arrow_upward,
                        isMobile: false,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildKPICard(
                        title: 'SALIDAS (VENTAS + MERMA)',
                        value: '-$totalExitsUnits un.',
                        subvalue: CurrencyFormatter.formatUSD(totalExitsCostUSD),
                        color: AppTheme.primaryBlue,
                        icon: Icons.arrow_downward,
                        isMobile: false,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildKPICard(
                        title: 'MERMAS Y DESCARTE',
                        value: '-$totalWasteUnits un.',
                        subvalue: 'Pérdidas / Uso Interno',
                        color: AppTheme.accentRed,
                        icon: Icons.remove_circle_outline,
                        isMobile: false,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildKPICard(
                        title: 'REGISTROS AUDITADOS',
                        value: '${filteredMovements.length}',
                        subvalue: 'Transacciones',
                        color: AppTheme.accentAmber,
                        icon: Icons.receipt_long_outlined,
                        isMobile: false,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),

              // 3. FILTERS BAR (Responsive Stack/Row)
              Container(
                padding: EdgeInsets.all(isMobile ? 10 : 14),
                decoration: BoxDecoration(
                  color: AppTheme.primaryDark,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderDark),
                ),
                child: isMobile
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _searchController,
                            style: const TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'Buscar por producto, motivo...',
                              prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.primaryBlue),
                              suffixIcon: _searchTerm.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 16),
                                      onPressed: () {
                                        setState(() {
                                          _searchController.clear();
                                          _searchTerm = '';
                                        });
                                      },
                                    )
                                  : null,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            ),
                            onChanged: (val) => setState(() => _searchTerm = val),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                flex: 6,
                                child: DropdownButtonFormField<String>(
                                  initialValue: _selectedProductId ?? 'TODOS',
                                  isExpanded: true,
                                  dropdownColor: AppTheme.surfaceDark,
                                  decoration: const InputDecoration(
                                    labelText: 'Producto',
                                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  ),
                                  items: [
                                    const DropdownMenuItem<String>(
                                      value: 'TODOS',
                                      child: Text('Todos los Productos', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                    ),
                                    ...state.products.map((p) {
                                      return DropdownMenuItem<String>(
                                        value: p.id,
                                        child: Text(p.name, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                                      );
                                    }),
                                  ],
                                  onChanged: (val) {
                                    setState(() => _selectedProductId = (val == 'TODOS') ? null : val);
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 4,
                                child: DropdownButtonFormField<String>(
                                  initialValue: _selectedTypeFilter,
                                  isExpanded: true,
                                  dropdownColor: AppTheme.surfaceDark,
                                  decoration: const InputDecoration(
                                    labelText: 'Tipo',
                                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  ),
                                  items: const [
                                    DropdownMenuItem(value: 'TODOS', child: Text('Todos', style: TextStyle(fontSize: 12))),
                                    DropdownMenuItem(value: 'ENTRADAS', child: Text('Entradas', style: TextStyle(fontSize: 12))),
                                    DropdownMenuItem(value: 'VENTAS', child: Text('Ventas', style: TextStyle(fontSize: 12))),
                                    DropdownMenuItem(value: 'MERMAS', child: Text('Mermas', style: TextStyle(fontSize: 12))),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) setState(() => _selectedTypeFilter = val);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          // Search Input
                          Expanded(
                            flex: 5,
                            child: TextField(
                              controller: _searchController,
                              style: const TextStyle(fontSize: 14),
                              decoration: InputDecoration(
                                hintText: 'Buscar por producto, código, motivo o usuario...',
                                prefixIcon: const Icon(Icons.search, size: 22, color: AppTheme.primaryBlue),
                                suffixIcon: _searchTerm.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear, size: 18),
                                        onPressed: () {
                                          setState(() {
                                            _searchController.clear();
                                            _searchTerm = '';
                                          });
                                        },
                                      )
                                    : null,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              ),
                              onChanged: (val) => setState(() => _searchTerm = val),
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Product Filter Dropdown
                          Expanded(
                            flex: 4,
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedProductId ?? 'TODOS',
                              isExpanded: true,
                              dropdownColor: AppTheme.surfaceDark,
                              decoration: const InputDecoration(
                                labelText: 'Filtrar por Producto',
                                prefixIcon: Icon(Icons.inventory_2_outlined, size: 20, color: AppTheme.primaryBlue),
                                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              ),
                              items: [
                                const DropdownMenuItem<String>(
                                  value: 'TODOS',
                                  child: Text('Todos los Productos', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                                ),
                                ...state.products.map((p) {
                                  return DropdownMenuItem<String>(
                                    value: p.id,
                                    child: Text(
                                      '${p.name} (${p.code})',
                                      style: const TextStyle(fontSize: 13),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }),
                              ],
                              onChanged: (val) {
                                setState(() => _selectedProductId = (val == 'TODOS') ? null : val);
                              },
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Type Filter Dropdown
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedTypeFilter,
                              isExpanded: true,
                              dropdownColor: AppTheme.surfaceDark,
                              decoration: const InputDecoration(
                                labelText: 'Tipo Movimiento',
                                prefixIcon: Icon(Icons.filter_list, size: 20, color: AppTheme.primaryBlue),
                                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'TODOS', child: Text('Todos los Tipos', style: TextStyle(fontSize: 13.5))),
                                DropdownMenuItem(value: 'ENTRADAS', child: Text('Entradas / Compras', style: TextStyle(fontSize: 13.5))),
                                DropdownMenuItem(value: 'VENTAS', child: Text('Ventas POS', style: TextStyle(fontSize: 13.5))),
                                DropdownMenuItem(value: 'MERMAS', child: Text('Mermas / Ajustes', style: TextStyle(fontSize: 13.5))),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedTypeFilter = val);
                              },
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 16),

              // 4. MOVEMENTS TABLE (DESKTOP) OR CARD LIST (MOBILE)
              Expanded(
                child: filteredMovements.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inbox_outlined, size: 52, color: AppTheme.textMuted.withValues(alpha: 0.5)),
                            const SizedBox(height: 12),
                            const Text(
                              'No se encontraron movimientos de inventario con los filtros seleccionados.',
                              style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
                            ),
                          ],
                        ),
                      )
                    : isMobile
                        ? _buildMobileMovementList(filteredMovements, rate)
                        : _buildDesktopMovementTable(filteredMovements, rate),
              ),
              const SizedBox(height: 14),

              // 5. FOOTER CLOSE BUTTON
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Cerrar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // DESKTOP DATATABLE VIEW (Enlarged & Scrollable)
  Widget _buildDesktopMovementTable(List<InventoryMovement> filteredMovements, double rate) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.primaryDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderDark),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(AppTheme.surfaceDark),
              headingRowHeight: 48,
              dataRowMinHeight: 56,
              dataRowMaxHeight: 64,
              columnSpacing: 24,
              columns: const [
                DataColumn(label: Text('FECHA / HORA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('PRODUCTO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('TIPO MOVIMIENTO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('CANTIDAD', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('EVOLUCIÓN STOCK', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('VALOR TOTAL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('RESPONSABLE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('MOTIVO / DETALLE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
              ],
              rows: filteredMovements.map((mov) {
                final date = DateFormat('dd/MM/yy hh:mm a').format(DateTime.parse(mov.timestamp));

                final isAdd = mov.type == MovementType.entradaEmpaque || mov.type == MovementType.anulacionVenta;
                final isMerma = mov.type == MovementType.retiroMerma ||
                    mov.type == MovementType.retiroVencimiento ||
                    mov.type == MovementType.retiroPerdida ||
                    mov.type == MovementType.retiroUsoInterno;

                Color badgeColor = AppTheme.primaryBlue;
                String qtyPrefix = '-';

                if (isAdd) {
                  badgeColor = AppTheme.accentGreen;
                  qtyPrefix = '+';
                } else if (isMerma) {
                  badgeColor = AppTheme.accentRed;
                  qtyPrefix = '-';
                }

                final totalCost = mov.totalCostUSD ?? (mov.quantityUnits * (mov.unitCostUSD ?? 0.0));
                final totalVES = totalCost * rate;

                return DataRow(
                  cells: [
                    // 1. FECHA
                    DataCell(
                      Text(date, style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: Colors.white70)),
                    ),
                    // 2. PRODUCTO
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 240),
                        child: Text(
                          mov.productName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    // 3. TIPO MOVIMIENTO
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          mov.type.displayName,
                          style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    // 4. CANTIDAD
                    DataCell(
                      Text(
                        '$qtyPrefix${mov.quantityUnits} un.',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: badgeColor,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    // 5. EVOLUCIÓN STOCK
                    DataCell(
                      mov.previousStock != null && mov.newStock != null
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${mov.previousStock} un.',
                                  style: const TextStyle(fontSize: 12, color: AppTheme.textMuted, fontFamily: 'monospace'),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.arrow_forward, size: 14, color: AppTheme.textMuted),
                                const SizedBox(width: 6),
                                Text(
                                  '${mov.newStock} un.',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'monospace'),
                                ),
                              ],
                            )
                          : const Text('—', style: TextStyle(color: AppTheme.textMuted)),
                    ),
                    // 6. VALOR TOTAL
                    DataCell(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            CurrencyFormatter.formatUSD(totalCost),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white, fontFamily: 'monospace'),
                          ),
                          Text(
                            CurrencyFormatter.formatVES(totalVES),
                            style: const TextStyle(fontSize: 10, color: AppTheme.textMuted, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                    ),
                    // 7. RESPONSABLE
                    DataCell(
                      Text(
                        mov.userName.isNotEmpty ? mov.userName : 'Admin',
                        style: const TextStyle(fontSize: 12.5, color: Colors.white70),
                      ),
                    ),
                    // 8. MOTIVO / DETALLE
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: Text(
                          mov.reason,
                          style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  // MOBILE CARD LIST VIEW
  Widget _buildMobileMovementList(List<InventoryMovement> filteredMovements, double rate) {
    return ListView.separated(
      itemCount: filteredMovements.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final mov = filteredMovements[index];
        final date = DateFormat('dd/MM/yy hh:mm a').format(DateTime.parse(mov.timestamp));

        final isAdd = mov.type == MovementType.entradaEmpaque || mov.type == MovementType.anulacionVenta;
        final isMerma = mov.type == MovementType.retiroMerma ||
            mov.type == MovementType.retiroVencimiento ||
            mov.type == MovementType.retiroPerdida ||
            mov.type == MovementType.retiroUsoInterno;

        Color badgeColor = AppTheme.primaryBlue;
        String qtyPrefix = '-';

        if (isAdd) {
          badgeColor = AppTheme.accentGreen;
          qtyPrefix = '+';
        } else if (isMerma) {
          badgeColor = AppTheme.accentRed;
          qtyPrefix = '-';
        }

        final totalCost = mov.totalCostUSD ?? (mov.quantityUnits * (mov.unitCostUSD ?? 0.0));
        final totalVES = totalCost * rate;

        return Card(
          color: AppTheme.primaryDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: badgeColor.withValues(alpha: 0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Name + Quantity
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        mov.productName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$qtyPrefix${mov.quantityUnits} un.',
                        style: TextStyle(color: badgeColor, fontWeight: FontWeight.bold, fontSize: 13, fontFamily: 'monospace'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Middle Row: Type badge + Stock evolution
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        mov.type.displayName,
                        style: TextStyle(color: badgeColor, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (mov.previousStock != null && mov.newStock != null)
                      Text(
                        'Stock: ${mov.previousStock} ➔ ${mov.newStock} un.',
                        style: const TextStyle(color: AppTheme.textMuted, fontSize: 11, fontFamily: 'monospace'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),

                // Bottom Row: Date, Amount & Reason
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(date, style: const TextStyle(color: AppTheme.textMuted, fontSize: 11)),
                    Text(
                      '${CurrencyFormatter.formatUSD(totalCost)} (${CurrencyFormatter.formatVES(totalVES)})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, fontFamily: 'monospace'),
                    ),
                  ],
                ),
                if (mov.reason.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Motivo: ${mov.reason}',
                    style: const TextStyle(color: AppTheme.textMuted, fontSize: 11, fontStyle: FontStyle.italic),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildKPICard({
    required String title,
    required String value,
    required String subvalue,
    required Color color,
    required IconData icon,
    required bool isMobile,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 16, vertical: isMobile ? 10 : 14),
      decoration: BoxDecoration(
        color: AppTheme.primaryDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: isMobile ? 16 : 20,
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(icon, color: color, size: isMobile ? 18 : 22),
          ),
          SizedBox(width: isMobile ? 8 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: AppTheme.textMuted, fontSize: isMobile ? 9.5 : 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(value, style: TextStyle(color: color, fontSize: isMobile ? 15 : 18, fontWeight: FontWeight.w900, fontFamily: 'monospace')),
                Text(subvalue, style: TextStyle(color: AppTheme.textMuted, fontSize: isMobile ? 9.5 : 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
