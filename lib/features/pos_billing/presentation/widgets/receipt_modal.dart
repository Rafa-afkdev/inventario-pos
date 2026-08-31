import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/sale.dart';
import '../../domain/entities/payment_line.dart';

class ReceiptModal extends StatelessWidget {
  final Sale sale;

  const ReceiptModal({super.key, required this.sale});

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final formattedDate = DateFormat('dd/MM/yyyy hh:mm a').format(DateTime.parse(sale.createdAt));

    // Calculate subtotal without tax and total tax
    double subtotalUSD = 0;
    double taxUSD = 0;

    for (final item in sale.items) {
      final itemPriceNoTax = item.unitPriceUSD / (1.0 + (item.vatPercentage / 100.0));
      subtotalUSD += itemPriceNoTax * item.quantity;
      taxUSD += (item.unitPriceUSD - itemPriceNoTax) * item.quantity;
    }

    Widget buildDottedLine() {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          '- ' * 24,
          maxLines: 1,
          style: const TextStyle(color: Colors.black54, fontSize: 10, letterSpacing: 0.5),
        ),
      );
    }

    return AlertDialog(
      title: const Text('Factura Procesada', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
      content: Container(
        constraints: const BoxConstraints(maxWidth: 380),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9), // Light paper background
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade400),
        ),
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Store Header
              Text(
                state.config.storeName.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black, fontFamily: 'monospace'),
              ),
              const SizedBox(height: 4),
              Text(
                'RIF: ${state.config.rif}',
                style: const TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace'),
              ),
              Text(
                'TELF: ${state.config.phone}',
                style: const TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace'),
              ),
              Text(
                state.config.address,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, color: Colors.black54, fontFamily: 'monospace'),
              ),
              buildDottedLine(),

              // Sale Details
              Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('FACTURA: ${sale.invoiceNumber}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 10, color: Colors.black, fontFamily: 'monospace')),
                    Text('FECHA  : $formattedDate', style: const TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace')),
                    Text('CAJERO : ${sale.cashierName}', style: const TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace')),
                  ],
                ),
              ),
              buildDottedLine(),

              // Items Header
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(flex: 3, child: Text('DESCRIPCIÓN', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 9, color: Colors.black, fontFamily: 'monospace'))),
                  Expanded(child: Text('CANT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 9, color: Colors.black, fontFamily: 'monospace'), textAlign: TextAlign.center)),
                  Expanded(flex: 2, child: Text('TOTAL (\$)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 9, color: Colors.black, fontFamily: 'monospace'), textAlign: TextAlign.right)),
                ],
              ),
              const SizedBox(height: 6),

              // Items List
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: sale.items.length,
                itemBuilder: (context, index) {
                  final item = sale.items[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            item.productName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace'),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            item.quantity.toString(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace'),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            CurrencyFormatter.formatUSD(item.subtotalUSD),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace'),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              buildDottedLine(),

              // Financial breakdown
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('SUBTOTAL USD', style: TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace')),
                  Text(CurrencyFormatter.formatUSD(subtotalUSD), style: const TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace')),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('IVA ESTIMADO', style: TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace')),
                  Text(CurrencyFormatter.formatUSD(taxUSD), style: const TextStyle(fontSize: 10, color: Colors.black87, fontFamily: 'monospace')),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('TOTAL USD', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black, fontFamily: 'monospace')),
                  Text(CurrencyFormatter.formatUSD(sale.totalUSD), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black, fontFamily: 'monospace')),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('TOTAL VES', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black87, fontFamily: 'monospace')),
                  Text(CurrencyFormatter.formatVES(sale.totalVES), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black87, fontFamily: 'monospace')),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'TASA DE CAMBIO: ${sale.exchangeRate.toStringAsFixed(2)} Bs/\$',
                  style: const TextStyle(fontSize: 8, color: Colors.black54, fontFamily: 'monospace'),
                ),
              ),
              buildDottedLine(),

              // Payments Registered
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'MÉTODOS DE PAGO:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 9, color: Colors.black, fontFamily: 'monospace'),
                ),
              ),
              const SizedBox(height: 4),
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: sale.payments.length,
                itemBuilder: (context, index) {
                  final p = sale.payments[index];
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        p.method.displayName,
                        style: const TextStyle(fontSize: 9, color: Colors.black87, fontFamily: 'monospace'),
                      ),
                      Text(
                        '${CurrencyFormatter.formatUSD(p.amountUSD)} / ${CurrencyFormatter.formatVES(p.amountVES)}',
                        style: const TextStyle(fontSize: 9, color: Colors.black87, fontFamily: 'monospace'),
                      ),
                    ],
                  );
                },
              ),
              buildDottedLine(),

              // Change / Vueltos
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('VUELTO USD', style: TextStyle(fontSize: 9, color: Colors.black87, fontFamily: 'monospace')),
                  Text(CurrencyFormatter.formatUSD(sale.changeUSD), style: const TextStyle(fontSize: 9, color: Colors.black87, fontFamily: 'monospace')),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('VUELTO VES', style: TextStyle(fontSize: 9, color: Colors.black87, fontFamily: 'monospace')),
                  Text(CurrencyFormatter.formatVES(sale.changeVES), style: const TextStyle(fontSize: 9, color: Colors.black87, fontFamily: 'monospace')),
                ],
              ),
              buildDottedLine(),

              // Footer Message
              const Text(
                '*** GRACIAS POR SU COMPRA ***',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10, color: Colors.black, fontFamily: 'monospace'),
              ),
              const Text(
                'TICKET FISCAL DE SIMULACIÓN',
                style: TextStyle(fontSize: 8, color: Colors.black54, fontFamily: 'monospace'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            // In a real device we would integrate printing service
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Impresión simulada completada'), backgroundColor: AppTheme.accentGreen),
            );
          },
          icon: const Icon(Icons.print, color: Colors.white),
          label: const Text('Imprimir Ticket', style: TextStyle(color: Colors.white)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
          child: const Text('CERRAR'),
        ),
      ],
    );
  }
}
