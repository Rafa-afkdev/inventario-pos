import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../inventory/domain/entities/category.dart';
import '../../../inventory/domain/entities/inventory_movement.dart';
import '../../../inventory/domain/entities/product.dart';
import '../../../pos_billing/domain/entities/payment_line.dart';
import '../../../pos_billing/domain/entities/sale.dart';
import '../../../pos_billing/domain/entities/store_config.dart';
import '../../../customers/domain/entities/customer.dart';

class ReportsPdfService {
  // Brand colors for professional PDF styling
  static const PdfColor primaryColor = PdfColor.fromInt(0xFF1E3A8A); // Deep Blue
  static const PdfColor secondaryColor = PdfColor.fromInt(0xFF0D9488); // Teal
  static const PdfColor darkHeaderColor = PdfColor.fromInt(0xFF0F172A); // Slate 900
  static const PdfColor tableHeaderBg = PdfColor.fromInt(0xFF1E293B); // Slate 800
  static const PdfColor tableRowAltBg = PdfColor.fromInt(0xFFF8FAFC); // Slate 50
  static const PdfColor textDark = PdfColor.fromInt(0xFF1E293B);
  static const PdfColor textMuted = PdfColor.fromInt(0xFF64748B);
  static const PdfColor accentGreen = PdfColor.fromInt(0xFF16A34A);
  static const PdfColor accentRed = PdfColor.fromInt(0xFFDC2626);
  static const PdfColor accentAmber = PdfColor.fromInt(0xFFD97706);

  // --------------------------------------------------------------------------
  // 1. REPORTE DE VENTAS Y FACTURACIÓN
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateSalesReportPdf({
    required List<Sale> sales,
    required StoreConfig config,
    String filterPeriod = 'Todo el Historial',
    String filterStatus = 'Todas las Ventas',
  }) async {
    final doc = pw.Document();
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();
    final rate = config.exchangeRateVES;

    final activeSales = sales.where((s) => !s.isVoided).toList();
    final voidedSales = sales.where((s) => s.isVoided).toList();
    final creditSales = activeSales.where((s) => s.isCredit || s.payments.any((p) => p.method == PaymentMethodType.credito)).toList();

    final totalSalesUSD = activeSales.fold(0.0, (sum, s) => sum + s.totalUSD);
    final totalSalesVES = totalSalesUSD * rate;
    final totalCreditUSD = creditSales.fold(0.0, (sum, s) => sum + (s.pendingCreditUSD > 0 ? s.pendingCreditUSD : s.totalUSD));
    final totalCashUSD = (totalSalesUSD - totalCreditUSD).clamp(0.0, double.infinity);

    // Method breakdown
    final Map<String, double> methodTotals = {};
    for (final sale in activeSales) {
      for (final p in sale.payments) {
        final key = p.method.displayName;
        methodTotals[key] = (methodTotals[key] ?? 0) + p.amountUSD;
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          title: 'REPORTE DE VENTAS Y FACTURACIÓN',
          subtitle: 'Período: $filterPeriod | Estado: $filterStatus',
          config: config,
          fontRegular: fontRegular,
          fontBold: fontBold,
        ),
        footer: (context) => _buildFooter(context, fontRegular),
        build: (context) => [
          // KPI Summary Cards
          pw.Row(
            children: [
              _buildMetricBox('Total Facturado (USD)', CurrencyFormatter.formatUSD(totalSalesUSD), accentGreen, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Total Facturado (VES)', CurrencyFormatter.formatVES(totalSalesVES), accentAmber, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Total Contado', CurrencyFormatter.formatUSD(totalCashUSD), primaryColor, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Total a Crédito (CxC)', CurrencyFormatter.formatUSD(totalCreditUSD), accentRed, fontRegular, fontBold),
            ],
          ),
          pw.SizedBox(height: 12),

          // Secondary row with counts
          pw.Row(
            children: [
              _buildMiniStat('Facturas Emitidas:', '${sales.length}', fontRegular, fontBold),
              pw.SizedBox(width: 16),
              _buildMiniStat('Facturas Activas:', '${activeSales.length}', fontRegular, fontBold),
              pw.SizedBox(width: 16),
              _buildMiniStat('Facturas Anuladas:', '${voidedSales.length}', fontRegular, fontBold),
              pw.SizedBox(width: 16),
              _buildMiniStat('Ventas a Crédito:', '${creditSales.length}', fontRegular, fontBold),
            ],
          ),
          pw.SizedBox(height: 14),

          // Invoices Table
          pw.Text('DETALLE DE FACTURAS REGISTRADAS', style: pw.TextStyle(font: fontBold, fontSize: 10, color: textDark)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['# Factura', 'Fecha / Hora', 'Cliente', 'Cajero', 'Tipo Pago', 'Estado', 'Total USD', 'Total VES'],
            data: sales.map((s) {
              final date = DateFormat('dd/MM/yy hh:mm a').format(DateTime.parse(s.createdAt));
              final methods = s.payments.map((p) => p.method.displayName).toSet().join(', ');
              final status = s.isVoided ? 'ANULADA' : (s.isCredit ? 'CRÉDITO' : 'ACTIVA');

              return [
                s.invoiceNumber,
                date,
                s.customerName?.isNotEmpty == true ? s.customerName! : 'Consumidor Final',
                s.cashierName,
                methods.isNotEmpty ? methods : 'Contado',
                status,
                CurrencyFormatter.formatUSD(s.totalUSD),
                CurrencyFormatter.formatVES(s.totalVES),
              ];
            }).toList(),
            headerStyle: pw.TextStyle(font: fontBold, fontSize: 8.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: tableHeaderBg),
            cellStyle: pw.TextStyle(font: fontRegular, fontSize: 8),
            cellAlignment: pw.Alignment.centerLeft,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.centerLeft,
              5: pw.Alignment.center,
              6: pw.Alignment.centerRight,
              7: pw.Alignment.centerRight,
            },
            rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
          ),
          pw.SizedBox(height: 16),

          // Payment Methods Breakdown Table
          pw.Text('RECAUDACIÓN POR MÉTODO DE PAGO', style: pw.TextStyle(font: fontBold, fontSize: 10, color: textDark)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Método de Pago', 'Monto Recaudado (USD)', 'Equivalente (VES)', '% Proporción'],
            data: methodTotals.entries.map((e) {
              final ves = e.value * rate;
              final pct = totalSalesUSD > 0 ? (e.value / totalSalesUSD * 100).toStringAsFixed(1) : '0.0';
              return [
                e.key,
                CurrencyFormatter.formatUSD(e.value),
                CurrencyFormatter.formatVES(ves),
                '$pct %',
              ];
            }).toList(),
            headerStyle: pw.TextStyle(font: fontBold, fontSize: 8.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: primaryColor),
            cellStyle: pw.TextStyle(font: fontRegular, fontSize: 8),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.center,
            },
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 2. REPORTE DE INVENTARIO GENERAL Y VALORIZACIÓN
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateInventoryPdf({
    required List<Product> products,
    required StoreConfig config,
    String categoryFilter = 'Todas las Categorías',
  }) async {
    final doc = pw.Document();
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();
    final rate = config.exchangeRateVES;

    final totalUnits = products.fold(0, (sum, p) => sum + p.totalUnitsStock);
    final totalCostUSD = products.fold(0.0, (sum, p) => sum + (p.unitCostUSD * p.totalUnitsStock));
    final totalCostVES = totalCostUSD * rate;
    final totalRetailUSD = products.fold(0.0, (sum, p) => sum + (p.unitPriceUSD * p.totalUnitsStock));
    final totalRetailVES = totalRetailUSD * rate;
    final projectedProfitUSD = (totalRetailUSD - totalCostUSD).clamp(0.0, double.infinity);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          title: 'REPORTE GENERAL DE INVENTARIO Y VALORIZACIÓN',
          subtitle: 'Filtro: $categoryFilter | Total Productos: ${products.length}',
          config: config,
          fontRegular: fontRegular,
          fontBold: fontBold,
        ),
        footer: (context) => _buildFooter(context, fontRegular),
        build: (context) => [
          // KPI Summary Cards
          pw.Row(
            children: [
              _buildMetricBox('Unidades en Stock', '$totalUnits un.', primaryColor, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Capital Invertido (Costo)', CurrencyFormatter.formatUSD(totalCostUSD), accentAmber, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Valor Potencial Venta', CurrencyFormatter.formatUSD(totalRetailUSD), accentGreen, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Ganancia Proyectada', CurrencyFormatter.formatUSD(projectedProfitUSD), secondaryColor, fontRegular, fontBold),
            ],
          ),
          pw.SizedBox(height: 12),

          // Secondary row
          pw.Row(
            children: [
              _buildMiniStat('Capital en Bs (Costo):', CurrencyFormatter.formatVES(totalCostVES), fontRegular, fontBold),
              pw.SizedBox(width: 20),
              _buildMiniStat('Valor en Bs (Venta):', CurrencyFormatter.formatVES(totalRetailVES), fontRegular, fontBold),
            ],
          ),
          pw.SizedBox(height: 14),

          // Inventory Table
          pw.TableHelper.fromTextArray(
            headers: ['Código', 'Producto', 'Categoría', 'Stock', 'Costo Unit.', 'Precio USD', 'Precio VES', 'Valor Total USD'],
            data: products.map((p) {
              final itemTotalVal = p.unitPriceUSD * p.totalUnitsStock;
              return [
                p.code,
                p.name,
                p.category.isNotEmpty ? p.category : 'General',
                '${p.totalUnitsStock} un.',
                CurrencyFormatter.formatUSD(p.unitCostUSD),
                CurrencyFormatter.formatUSD(p.unitPriceUSD),
                CurrencyFormatter.formatVES(p.unitPriceUSD * rate),
                CurrencyFormatter.formatUSD(itemTotalVal),
              ];
            }).toList(),
            headerStyle: pw.TextStyle(font: fontBold, fontSize: 8.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: tableHeaderBg),
            cellStyle: pw.TextStyle(font: fontRegular, fontSize: 8),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.center,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.centerRight,
              7: pw.Alignment.centerRight,
            },
            rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 3. REPORTE DE INVENTARIO BAJO STOCK / REPOSICIÓN URGENTE
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateLowStockPdf({
    required List<Product> products,
    required StoreConfig config,
    int threshold = 5,
  }) async {
    final doc = pw.Document();
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();

    final lowStockProducts = products.where((p) => p.totalUnitsStock <= threshold).toList()
      ..sort((a, b) => a.totalUnitsStock.compareTo(b.totalUnitsStock));

    final outOfStockCount = lowStockProducts.where((p) => p.totalUnitsStock <= 0).length;
    final totalDeficitUnits = lowStockProducts.fold(0, (sum, p) => sum + (threshold - p.totalUnitsStock).clamp(0, 9999));
    final estimatedRestockCostUSD = lowStockProducts.fold(0.0, (sum, p) {
      final deficit = (threshold - p.totalUnitsStock).clamp(0, 9999);
      return sum + (deficit * p.unitCostUSD);
    });

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          title: 'REPORTE DE INVENTARIO BAJO STOCK & REPOSICIÓN',
          subtitle: 'Productos con existencia <= $threshold unidades | Críticos: ${lowStockProducts.length}',
          config: config,
          fontRegular: fontRegular,
          fontBold: fontBold,
        ),
        footer: (context) => _buildFooter(context, fontRegular),
        build: (context) => [
          // Alert summary
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xFFFEF2F2),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: accentRed, width: 1),
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'ALERTA DE REABASTECIMIENTO REQUERIDO',
                        style: pw.TextStyle(font: fontBold, fontSize: 10, color: accentRed),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Los siguientes artículos presentan stock en nivel crítico o totalmente agotado y requieren orden de compra prioritaria.',
                        style: pw.TextStyle(font: fontRegular, fontSize: 8.5, color: textDark),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // KPI Row
          pw.Row(
            children: [
              _buildMetricBox('Artículos Críticos', '${lowStockProducts.length}', accentRed, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Artículos Agotados (0 un.)', '$outOfStockCount', accentAmber, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Unidades a Reponer', '$totalDeficitUnits un.', primaryColor, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Costo Est. Reposición', CurrencyFormatter.formatUSD(estimatedRestockCostUSD), secondaryColor, fontRegular, fontBold),
            ],
          ),
          pw.SizedBox(height: 14),

          // Low Stock Table
          pw.TableHelper.fromTextArray(
            headers: ['Código', 'Producto', 'Categoría', 'Stock Actual', 'Nivel Mínimo', 'Déficit', 'Costo Unit.', 'Inversión Reposición'],
            data: lowStockProducts.map((p) {
              final deficit = (threshold - p.totalUnitsStock).clamp(0, 9999);
              final restockCost = deficit * p.unitCostUSD;
              final isZero = p.totalUnitsStock <= 0;

              return [
                p.code,
                p.name,
                p.category.isNotEmpty ? p.category : 'General',
                isZero ? '0 un. (AGOTADO)' : '${p.totalUnitsStock} un.',
                '$threshold un.',
                '+$deficit un.',
                CurrencyFormatter.formatUSD(p.unitCostUSD),
                CurrencyFormatter.formatUSD(restockCost),
              ];
            }).toList(),
            headerStyle: pw.TextStyle(font: fontBold, fontSize: 8.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: tableHeaderBg),
            cellStyle: pw.TextStyle(font: fontRegular, fontSize: 8),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.center,
              4: pw.Alignment.center,
              5: pw.Alignment.center,
              6: pw.Alignment.centerRight,
              7: pw.Alignment.centerRight,
            },
            rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 4. REPORTE DE MOVIMIENTOS DE INVENTARIO (KARDEX / AUDITORÍA)
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateMovementsPdf({
    required List<InventoryMovement> movements,
    required StoreConfig config,
    String filterPeriod = 'Todo el Historial',
    String filterType = 'Todos los Movimientos',
  }) async {
    final doc = pw.Document();
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();

    final totalEntradas = movements.where((m) => m.type == MovementType.entradaEmpaque).fold(0, (sum, m) => sum + m.quantityUnits);
    final totalVentas = movements.where((m) => m.type == MovementType.venta || m.type == MovementType.creditoCliente).fold(0, (sum, m) => sum + m.quantityUnits);
    final totalMermas = movements.where((m) => m.type == MovementType.retiroMerma || m.type == MovementType.retiroVencimiento || m.type == MovementType.retiroPerdida).fold(0, (sum, m) => sum + m.quantityUnits);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          title: 'REPORTE DE MOVIMIENTOS DE INVENTARIO (KARDEX)',
          subtitle: 'Período: $filterPeriod | Tipo: $filterType | Total Operaciones: ${movements.length}',
          config: config,
          fontRegular: fontRegular,
          fontBold: fontBold,
        ),
        footer: (context) => _buildFooter(context, fontRegular),
        build: (context) => [
          // KPI Row
          pw.Row(
            children: [
              _buildMetricBox('Total Operaciones', '${movements.length}', darkHeaderColor, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Unidades Ingresadas', '+$totalEntradas un.', accentGreen, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Unidades Despachadas', '-$totalVentas un.', primaryColor, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Unidades en Merma', '-$totalMermas un.', accentRed, fontRegular, fontBold),
            ],
          ),
          pw.SizedBox(height: 14),

          // Movements Table
          pw.TableHelper.fromTextArray(
            headers: ['Fecha / Hora', 'Tipo Operación', 'Producto', 'Cantidad', 'Transición', 'Usuario', 'Motivo / Detalle'],
            data: movements.map((m) {
              final date = DateFormat('dd/MM/yy hh:mm a').format(DateTime.parse(m.timestamp));
              final trans = (m.previousStock != null && m.newStock != null) ? '${m.previousStock} -> ${m.newStock}' : '-';
              return [
                date,
                m.type.displayName.toUpperCase(),
                m.productName,
                '${m.quantityUnits} un.',
                trans,
                m.userName,
                m.reason.isNotEmpty ? m.reason : 'Operación del sistema',
              ];
            }).toList(),
            headerStyle: pw.TextStyle(font: fontBold, fontSize: 8.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: tableHeaderBg),
            cellStyle: pw.TextStyle(font: fontRegular, fontSize: 7.5),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.center,
              4: pw.Alignment.center,
              5: pw.Alignment.centerLeft,
              6: pw.Alignment.centerLeft,
            },
            rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 5. REPORTE DE CATEGORÍAS Y DISTRIBUCIÓN
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateCategoriesPdf({
    required List<Category> categories,
    required List<Product> products,
    required StoreConfig config,
  }) async {
    final doc = pw.Document();
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();

    final totalProducts = products.length;
    final totalUnits = products.fold(0, (sum, p) => sum + p.totalUnitsStock);
    final totalStockValueUSD = products.fold(0.0, (sum, p) => sum + (p.unitPriceUSD * p.totalUnitsStock));

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          title: 'REPORTE DE CATEGORÍAS Y DISTRIBUCIÓN DE PRODUCTOS',
          subtitle: 'Estructura de catálogo y existencias por categoría',
          config: config,
          fontRegular: fontRegular,
          fontBold: fontBold,
        ),
        footer: (context) => _buildFooter(context, fontRegular),
        build: (context) => [
          // KPI Row
          pw.Row(
            children: [
              _buildMetricBox('Total Categorías', '${categories.length}', primaryColor, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Total Productos', '$totalProducts items', secondaryColor, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Stock Acumulado', '$totalUnits un.', accentAmber, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Valor Total en Catálogo', CurrencyFormatter.formatUSD(totalStockValueUSD), accentGreen, fontRegular, fontBold),
            ],
          ),
          pw.SizedBox(height: 14),

          // Categories Table
          pw.TableHelper.fromTextArray(
            headers: ['Categoría', 'Descripción', 'Productos Asociados', 'Stock Total', 'Valorización USD', '% Participación'],
            data: categories.map((cat) {
              final catProds = products.where((p) => p.category.toLowerCase() == cat.name.toLowerCase()).toList();
              final catUnits = catProds.fold(0, (sum, p) => sum + p.totalUnitsStock);
              final catValUSD = catProds.fold(0.0, (sum, p) => sum + (p.unitPriceUSD * p.totalUnitsStock));
              final sharePct = totalStockValueUSD > 0 ? (catValUSD / totalStockValueUSD * 100).toStringAsFixed(1) : '0.0';

              return [
                cat.name,
                cat.description != null && cat.description!.isNotEmpty ? cat.description! : 'Sin descripción',
                '${catProds.length} productos',
                '$catUnits un.',
                CurrencyFormatter.formatUSD(catValUSD),
                '$sharePct %',
              ];
            }).toList(),
            headerStyle: pw.TextStyle(font: fontBold, fontSize: 8.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: tableHeaderBg),
            cellStyle: pw.TextStyle(font: fontRegular, fontSize: 8),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              3: pw.Alignment.center,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.center,
            },
            rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // 6. REPORTE DE CLIENTES Y CUENTAS POR COBRAR (CxC)
  // --------------------------------------------------------------------------
  static Future<Uint8List> generateCustomersPdf({
    required List<Customer> customers,
    required StoreConfig config,
  }) async {
    final doc = pw.Document();
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();
    final rate = config.exchangeRateVES;

    final debtors = customers.where((c) => c.hasDebt).toList();
    final totalDebtUSD = customers.fold(0.0, (sum, c) => sum + c.currentDebtUSD);
    final totalDebtVES = totalDebtUSD * rate;
    final totalCreditLimitUSD = customers.fold(0.0, (sum, c) => sum + c.creditLimitUSD);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildHeader(
          title: 'REPORTE DE CLIENTES Y CUENTAS POR COBRAR (CxC)',
          subtitle: 'Directorio de clientes, cartera crediticia y saldos pendientes',
          config: config,
          fontRegular: fontRegular,
          fontBold: fontBold,
        ),
        footer: (context) => _buildFooter(context, fontRegular),
        build: (context) => [
          // KPI Row
          pw.Row(
            children: [
              _buildMetricBox('Total Clientes', '${customers.length}', primaryColor, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Clientes con Deuda', '${debtors.length}', accentRed, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Saldo Total por Cobrar (\$)', CurrencyFormatter.formatUSD(totalDebtUSD), accentRed, fontRegular, fontBold),
              pw.SizedBox(width: 8),
              _buildMetricBox('Línea de Crédito Otorgada', CurrencyFormatter.formatUSD(totalCreditLimitUSD), secondaryColor, fontRegular, fontBold),
            ],
          ),
          pw.SizedBox(height: 12),

          // Secondary row
          pw.Row(
            children: [
              _buildMiniStat('Total Cartera en VES:', CurrencyFormatter.formatVES(totalDebtVES), fontRegular, fontBold),
              pw.SizedBox(width: 20),
              _buildMiniStat('Tasa Oficial Aplicada:', '${rate.toStringAsFixed(2)} Bs/\$', fontRegular, fontBold),
            ],
          ),
          pw.SizedBox(height: 14),

          // Customers Table
          pw.TableHelper.fromTextArray(
            headers: ['Cédula / RIF', 'Nombre del Cliente', 'Teléfono', 'Correo', 'Límite Crédito', 'Saldo Deudor USD', 'Saldo Deudor VES', 'Estado'],
            data: customers.map((c) {
              final status = c.hasDebt ? 'CON DEUDA' : 'AL DÍA';
              return [
                c.cedulaRif,
                c.name,
                c.phone?.isNotEmpty == true ? c.phone! : 'No registrado',
                c.email?.isNotEmpty == true ? c.email! : 'No registrado',
                CurrencyFormatter.formatUSD(c.creditLimitUSD),
                CurrencyFormatter.formatUSD(c.currentDebtUSD),
                CurrencyFormatter.formatVES(c.currentDebtUSD * rate),
                status,
              ];
            }).toList(),
            headerStyle: pw.TextStyle(font: fontBold, fontSize: 8.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: tableHeaderBg),
            cellStyle: pw.TextStyle(font: fontRegular, fontSize: 8),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.centerRight,
              7: pw.Alignment.center,
            },
            rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // --------------------------------------------------------------------------
  // REUSABLE PDF BUILDER HELPERS
  // --------------------------------------------------------------------------
  static pw.Widget _buildHeader({
    required String title,
    required String subtitle,
    required StoreConfig config,
    required pw.Font fontRegular,
    required pw.Font fontBold,
  }) {
    final now = DateFormat('dd/MM/yyyy hh:mm a').format(DateTime.now());
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  config.storeName.toUpperCase(),
                  style: pw.TextStyle(font: fontBold, fontSize: 14, color: primaryColor),
                ),
                pw.Text(
                  'RIF: ${config.rif}',
                  style: pw.TextStyle(font: fontRegular, fontSize: 9, color: textMuted),
                ),
                if (config.address.isNotEmpty)
                  pw.Text(
                    config.address,
                    style: pw.TextStyle(font: fontRegular, fontSize: 8, color: textMuted),
                  ),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('EMISIÓN DE REPORTE OFICIAL', style: pw.TextStyle(font: fontBold, fontSize: 8.5, color: darkHeaderColor)),
                pw.Text('Fecha: $now', style: pw.TextStyle(font: fontRegular, fontSize: 8, color: textMuted)),
                pw.Text('Tasa BCV: ${config.exchangeRateVES.toStringAsFixed(2)} Bs/\$', style: pw.TextStyle(font: fontBold, fontSize: 8.5, color: accentAmber)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: const pw.BoxDecoration(
            color: darkHeaderColor,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                title,
                style: pw.TextStyle(font: fontBold, fontSize: 11, color: PdfColors.white),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                subtitle,
                style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey300),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 12),
      ],
    );
  }

  static pw.Widget _buildFooter(pw.Context context, pw.Font fontRegular) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Sol POS • Sistema de Punto de Venta & Gestión de Inventarios',
            style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: textMuted),
          ),
          pw.Text(
            'Página ${context.pageNumber} de ${context.pagesCount}',
            style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: textMuted),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildMetricBox(
    String label,
    String value,
    PdfColor color,
    pw.Font fontRegular,
    pw.Font fontBold,
  ) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey100,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
          border: pw.Border.all(color: color, width: 1),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: textMuted)),
            pw.SizedBox(height: 3),
            pw.Text(value, style: pw.TextStyle(font: fontBold, fontSize: 10.5, color: color)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildMiniStat(String label, String value, pw.Font fontRegular, pw.Font fontBold) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(label, style: pw.TextStyle(font: fontRegular, fontSize: 8.5, color: textMuted)),
        pw.SizedBox(width: 4),
        pw.Text(value, style: pw.TextStyle(font: fontBold, fontSize: 9, color: textDark)),
      ],
    );
  }
}
