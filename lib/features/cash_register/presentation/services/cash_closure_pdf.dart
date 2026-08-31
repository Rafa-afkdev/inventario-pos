import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/cash_closure.dart';

class CashClosurePdfService {
  static Future<Uint8List> generateClosurePdf({
    required CashClosure closure,
    required String businessName,
    required String businessRif,
    required double exchangeRate,
  }) async {
    final doc = pw.Document();

    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(12),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header
              pw.Center(
                child: pw.Text(
                  businessName.toUpperCase(),
                  style: pw.TextStyle(font: fontBold, fontSize: 13),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.Center(
                child: pw.Text(
                  'RIF: $businessRif',
                  style: pw.TextStyle(font: fontRegular, fontSize: 9),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Center(
                child: pw.Text(
                  'COMPROBANTE DE ARQUEO / CIERRE DE CAJA',
                  style: pw.TextStyle(font: fontBold, fontSize: 10),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.Center(
                child: pw.Text(
                  'Corte de Turno #${closure.shiftNumber}',
                  style: pw.TextStyle(font: fontRegular, fontSize: 9),
                ),
              ),
              pw.Divider(thickness: 0.5),

              // General Info
              _buildRow('Fecha Cierre:', closure.closedAt.split('.').first.replaceAll('T', ' '), fontRegular, fontBold),
              _buildRow('Apertura:', closure.openedAt.split('.').first.replaceAll('T', ' '), fontRegular, fontBold),
              _buildRow('Cajero(a):', closure.cashierName, fontRegular, fontBold),
              _buildRow('Tasa BCV:', '${exchangeRate.toStringAsFixed(2)} Bs/\$', fontRegular, fontBold),
              _buildRow('Tickets / Ventas:', '${closure.salesCount} operaciones', fontRegular, fontBold),
              pw.Divider(thickness: 0.5),

              // Breakdown of Sales
              pw.Text('DESGLOSE DE VENTAS POR MÉTODO', style: pw.TextStyle(font: fontBold, fontSize: 9)),
              pw.SizedBox(height: 3),
              _buildAmountRow('Efectivo USD (\$):', CurrencyFormatter.formatUSD(closure.salesEfectivoUSD), fontRegular, fontBold),
              _buildAmountRow('Efectivo VES (Bs):', CurrencyFormatter.formatVES(closure.salesEfectivoVES), fontRegular, fontBold),
              _buildAmountRow('Pago Móvil (Bs):', CurrencyFormatter.formatVES(closure.salesPagoMovilVES), fontRegular, fontBold),
              _buildAmountRow('Punto de Venta (Bs):', CurrencyFormatter.formatVES(closure.salesPuntoVentaVES), fontRegular, fontBold),
              if (closure.salesBioPagoVES > 0)
                _buildAmountRow('BioPago (Bs):', CurrencyFormatter.formatVES(closure.salesBioPagoVES), fontRegular, fontBold),
              if (closure.salesCreditUSD > 0)
                _buildAmountRow('Ventas a Crédito (CxC):', CurrencyFormatter.formatUSD(closure.salesCreditUSD), fontRegular, fontBold),
              pw.Divider(thickness: 0.5),

              // Totals
              _buildAmountRow('TOTAL VENTAS (\$):', CurrencyFormatter.formatUSD(closure.totalSalesUSD), fontBold, fontBold, isLarge: true),
              _buildAmountRow('TOTAL VENTAS (VES):', CurrencyFormatter.formatVES(closure.totalSalesVES), fontBold, fontBold),
              pw.Divider(thickness: 0.5),

              // Cash reconciliation
              pw.Text('ARQUEO Y CUADRE DE EFECTIVO', style: pw.TextStyle(font: fontBold, fontSize: 9)),
              pw.SizedBox(height: 3),
              _buildAmountRow('Fondo Inicial USD:', CurrencyFormatter.formatUSD(closure.initialCashUSD), fontRegular, fontBold),
              _buildAmountRow('Fondo Inicial VES:', CurrencyFormatter.formatVES(closure.initialCashVES), fontRegular, fontBold),
              if (closure.customerAbonosCashUSD > 0 || closure.customerAbonosCashVES > 0) ...[
                _buildAmountRow('Abonos Recibidos (\$):', '+${CurrencyFormatter.formatUSD(closure.customerAbonosCashUSD)}', fontRegular, fontBold),
                _buildAmountRow('Abonos Recibidos (Bs):', '+${CurrencyFormatter.formatVES(closure.customerAbonosCashVES)}', fontRegular, fontBold),
              ],
              if (closure.supplierPaymentsCashUSD > 0 || closure.supplierPaymentsCashVES > 0) ...[
                _buildAmountRow('Pagos a Prov. (\$):', '-${CurrencyFormatter.formatUSD(closure.supplierPaymentsCashUSD)}', fontRegular, fontBold),
                _buildAmountRow('Pagos a Prov. (Bs):', '-${CurrencyFormatter.formatVES(closure.supplierPaymentsCashVES)}', fontRegular, fontBold),
              ],
              pw.SizedBox(height: 3),
              _buildAmountRow('Efectivo Esperado (\$):', CurrencyFormatter.formatUSD(closure.expectedCashUSD), fontBold, fontBold),
              _buildAmountRow('Efectivo Contado (\$):', CurrencyFormatter.formatUSD(closure.actualCashUSD), fontBold, fontBold),
              _buildAmountRow(
                'DIFERENCIA USD:',
                closure.differenceUSD == 0
                    ? 'CUADRADO (\$0.00)'
                    : '${closure.differenceUSD > 0 ? "+SOBRANTE " : "-FALTANTE "}${CurrencyFormatter.formatUSD(closure.differenceUSD.abs())}',
                fontBold,
                fontBold,
                isHighlight: closure.differenceUSD.abs() > 0.01,
              ),
              pw.SizedBox(height: 2),
              _buildAmountRow('Efectivo Esperado (Bs):', CurrencyFormatter.formatVES(closure.expectedCashVES), fontBold, fontBold),
              _buildAmountRow('Efectivo Contado (Bs):', CurrencyFormatter.formatVES(closure.actualCashVES), fontBold, fontBold),
              _buildAmountRow(
                'DIFERENCIA VES:',
                closure.differenceVES == 0
                    ? 'CUADRADO (Bs. 0,00)'
                    : '${closure.differenceVES > 0 ? "+SOBRANTE " : "-FALTANTE "}${CurrencyFormatter.formatVES(closure.differenceVES.abs())}',
                fontBold,
                fontBold,
                isHighlight: closure.differenceVES.abs() > 0.01,
              ),

              if (closure.notes != null && closure.notes!.isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text('Observaciones: ${closure.notes}', style: pw.TextStyle(font: fontRegular, fontSize: 8)),
              ],

              pw.SizedBox(height: 16),
              // Signatures
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    children: [
                      pw.Container(width: 80, height: 0.5, color: PdfColors.black),
                      pw.SizedBox(height: 2),
                      pw.Text('Cajero Responsable', style: pw.TextStyle(font: fontRegular, fontSize: 7)),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Container(width: 80, height: 0.5, color: PdfColors.black),
                      pw.SizedBox(height: 2),
                      pw.Text('Auditor / Supervisor', style: pw.TextStyle(font: fontRegular, fontSize: 7)),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Center(
                child: pw.Text(
                  'Impreso desde SOL POS • Sistema Administrativo',
                  style: pw.TextStyle(font: fontRegular, fontSize: 6, color: PdfColors.grey700),
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildRow(String label, String value, pw.Font fontReg, pw.Font fontBld) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(font: fontReg, fontSize: 8)),
          pw.Text(value, style: pw.TextStyle(font: fontBld, fontSize: 8)),
        ],
      ),
    );
  }

  static pw.Widget _buildAmountRow(
    String label,
    String value,
    pw.Font fontReg,
    pw.Font fontBld, {
    bool isLarge = false,
    bool isHighlight = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              font: fontReg,
              fontSize: isLarge ? 9.5 : 8,
              color: isHighlight ? PdfColors.red900 : PdfColors.black,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              font: fontBld,
              fontSize: isLarge ? 10 : 8.5,
              color: isHighlight ? PdfColors.red900 : PdfColors.black,
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> printClosureTicket({
    required CashClosure closure,
    required String businessName,
    required String businessRif,
    required double exchangeRate,
  }) async {
    final pdfData = await generateClosurePdf(
      closure: closure,
      businessName: businessName,
      businessRif: businessRif,
      exchangeRate: exchangeRate,
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfData,
      name: 'Arqueo_Caja_Turno_${closure.shiftNumber}_${closure.closedAt.split("T").first}',
    );
  }
}
