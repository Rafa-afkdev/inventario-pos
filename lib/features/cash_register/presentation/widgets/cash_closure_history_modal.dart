import 'package:flutter/material.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../main.dart';
import '../services/cash_closure_pdf.dart';
import 'cash_closure_modal.dart';

class CashClosureHistoryModal extends StatelessWidget {
  const CashClosureHistoryModal({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final closures = state.cashClosures;
    final rate = state.config.exchangeRateVES;

    final isMobile = MediaQuery.of(context).size.width < 700;

    return Dialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderDark),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 820,
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        padding: EdgeInsets.all(isMobile ? 14 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.history, color: AppTheme.primaryBlue, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMobile ? 'Historial de Cierres' : 'Historial de Arqueos & Cierres de Caja',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Reimprima comprobantes de turnos',
                        style: TextStyle(fontSize: isMobile ? 11 : 12, color: AppTheme.textMuted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => const CashClosureModal(),
                    );
                  },
                  icon: const Icon(Icons.add, size: 14),
                  label: Text(isMobile ? 'Nuevo' : 'Nuevo Arqueo', style: TextStyle(fontSize: isMobile ? 11 : 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 14, vertical: isMobile ? 8 : 12),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.close, color: AppTheme.textMuted),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(color: AppTheme.borderDark, height: 20),

            Expanded(
              child: closures.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.point_of_sale, size: 48, color: AppTheme.textMuted.withValues(alpha: 0.5)),
                          const SizedBox(height: 12),
                          const Text('No hay cierres de caja registrados aún', style: TextStyle(color: AppTheme.textMuted, fontSize: 14)),
                          const SizedBox(height: 8),
                          const Text('Presione "Nuevo Arqueo" para realizar el primer cierre de turno.', style: TextStyle(color: AppTheme.textMuted, fontSize: 11)),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: closures.length,
                      separatorBuilder: (_, __) => const Divider(color: AppTheme.borderDark, height: 1),
                      itemBuilder: (context, idx) {
                        final c = closures[idx];
                        final isOk = c.isBalanced;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: isOk
                                    ? AppTheme.accentGreen.withValues(alpha: 0.15)
                                    : c.hasShortage
                                        ? AppTheme.accentRed.withValues(alpha: 0.15)
                                        : AppTheme.primaryBlue.withValues(alpha: 0.15),
                                child: Icon(
                                  isOk
                                      ? Icons.check_circle_outline
                                      : c.hasShortage
                                          ? Icons.error_outline
                                          : Icons.add_circle_outline,
                                  size: 16,
                                  color: isOk
                                      ? AppTheme.accentGreen
                                      : c.hasShortage
                                          ? AppTheme.accentRed
                                          : AppTheme.primaryBlue,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 4,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Turno #${c.shiftNumber} • ${c.cashierName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12), overflow: TextOverflow.ellipsis),
                                    Text(
                                      '${c.closedAt.split("T").first} • ${c.salesCount} tickets',
                                      style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      CurrencyFormatter.formatUSD(c.totalSalesUSD),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.accentGreen),
                                    ),
                                    Text(
                                      isOk
                                          ? 'Cuadrado'
                                          : c.hasShortage
                                              ? '-Falt: ${CurrencyFormatter.formatUSD(c.differenceUSD.abs())}'
                                              : '+Sobr: ${CurrencyFormatter.formatUSD(c.differenceUSD)}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isOk
                                            ? AppTheme.accentGreen
                                            : c.hasShortage
                                                ? AppTheme.accentRed
                                                : AppTheme.primaryBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Imprimir / Exportar Comprobante PDF',
                                icon: const Icon(Icons.picture_as_pdf, color: AppTheme.accentAmber, size: 20),
                                onPressed: () async {
                                  await CashClosurePdfService.printClosureTicket(
                                    closure: c,
                                    businessName: state.config.storeName,
                                    businessRif: state.config.rif,
                                    exchangeRate: rate,
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
