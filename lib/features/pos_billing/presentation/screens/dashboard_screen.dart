import 'package:flutter/material.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../widgets/switch_user_dialog.dart'; // We will create this
import '../../../inventory/presentation/screens/inventory_screen.dart';
import '../../../inventory/presentation/screens/categories_screen.dart';
import '../../../customers/presentation/screens/customers_screen.dart';
import '../../../purchases/presentation/screens/purchases_screen.dart';
import '../../../history/presentation/screens/history_screen.dart';
import '../../../reports/presentation/screens/reports_screen.dart';
import 'pos_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _currentIndex = 0;


  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    // Screens list
    final List<Widget> screens = [
      const POSScreen(),
      const InventoryScreen(),
      const CustomersScreen(),
      const PurchasesScreen(),
      const HistoryScreen(),
      const ReportsScreen(),
      const CategoriesScreen(),
    ];

    Widget buildHeader() {
      final screenWidth = MediaQuery.of(context).size.width;
      final isMobile = screenWidth < 700;

      return Container(
        height: 64,
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 16),
        decoration: const BoxDecoration(
          color: AppTheme.surfaceDark,
          border: Border(bottom: BorderSide(color: AppTheme.borderDark)),
        ),
        child: Row(
          children: [
            if (!isDesktop) ...[
              const Icon(Icons.storefront, color: AppTheme.primaryBlue, size: 20),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.config.storeName,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: isMobile ? 13 : 15),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                  if (!isMobile)
                    Text(
                      'RIF: ${state.config.rif}',
                      style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            // Exchange rate chip
            Container(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.accentAmber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.accentAmber.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.analytics_outlined, color: AppTheme.accentAmber, size: 13),
                  const SizedBox(width: 4),
                  Text(
                    isMobile
                        ? '${state.config.exchangeRateVES.toStringAsFixed(2)} Bs'
                        : 'Tasa BCV: ${state.config.exchangeRateVES.toStringAsFixed(2)} Bs/\$',
                    style: TextStyle(
                      color: AppTheme.accentAmber,
                      fontSize: isMobile ? 11 : 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: isMobile ? 6 : 12),
            // Switch cashier profile button
            InkWell(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => const SwitchUserDialog(),
                );
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 6 : 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.borderDark.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.borderDark),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person, color: AppTheme.primaryBlue, size: 15),
                    if (!isMobile) ...[
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 100),
                        child: Text(
                          state.currentUser.name,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down, color: AppTheme.textMuted, size: 18),
                    ],
                  ],
                ),
              ),
            ),
            SizedBox(width: isMobile ? 4 : 8),
            // Global Refresh button
            IconButton(
              padding: EdgeInsets.all(isMobile ? 6 : 8),
              constraints: const BoxConstraints(),
              tooltip: 'Actualizar todo desde Supabase',
              onPressed: () async {
                await state.refreshAllData();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Sistema y base de datos actualizados correctamente'),
                      backgroundColor: AppTheme.accentGreen,
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.sync, color: AppTheme.accentGreen, size: 18),
            ),
            SizedBox(width: isMobile ? 4 : 8),
            // Logout button
            IconButton(
              padding: EdgeInsets.all(isMobile ? 6 : 8),
              constraints: const BoxConstraints(),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: AppTheme.surfaceDark,
                    title: const Text('Cerrar Sesión'),
                    content: const Text('¿Estás seguro de que deseas cerrar la sesión actual?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancelar'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentRed),
                        onPressed: () {
                          Navigator.pop(ctx);
                          state.logout();
                        },
                        child: const Text('Cerrar Sesión'),
                      ),
                    ],
                  ),
                );
              },
              icon: const Icon(Icons.logout, color: AppTheme.accentRed, size: 18),
              tooltip: 'Cerrar Sesión',
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          // Desktop sidebar navigation
          if (isDesktop)
            Container(
              width: 250,
              decoration: const BoxDecoration(
                color: AppTheme.surfaceDark,
                border: Border(right: BorderSide(color: AppTheme.borderDark)),
              ),
              child: Column(
                children: [
                  // App logo brand
                  Container(
                    height: 100,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: AppTheme.borderDark)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.point_of_sale, color: AppTheme.primaryBlue, size: 30),
                        SizedBox(width: 10),
                        Text(
                          'SOL POS',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Sidebar navigation items
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      children: [
                        _SidebarTile(
                          icon: Icons.shopping_cart,
                          title: 'Caja POS',
                          selected: _currentIndex == 0,
                          onTap: () => setState(() => _currentIndex = 0),
                        ),
                        _SidebarTile(
                          icon: Icons.inventory_2,
                          title: 'Inventario',
                          selected: _currentIndex == 1,
                          onTap: () => setState(() => _currentIndex = 1),
                        ),
                        _SidebarTile(
                          icon: Icons.people_alt,
                          title: 'Clientes',
                          selected: _currentIndex == 2,
                          onTap: () => setState(() => _currentIndex = 2),
                        ),
                        _SidebarTile(
                          icon: Icons.local_shipping,
                          title: 'Proveedores (CxP)',
                          selected: _currentIndex == 3,
                          onTap: () => setState(() => _currentIndex = 3),
                        ),
                        _SidebarTile(
                          icon: Icons.receipt_long,
                          title: 'Historial / Auditoría',
                          selected: _currentIndex == 4,
                          onTap: () => setState(() => _currentIndex = 4),
                        ),
                        _SidebarTile(
                          icon: Icons.bar_chart,
                          title: 'Reportes',
                          selected: _currentIndex == 5,
                          onTap: () => setState(() => _currentIndex = 5),
                        ),
                        _SidebarTile(
                          icon: Icons.category,
                          title: 'Categorías',
                          selected: _currentIndex == 6,
                          onTap: () => setState(() => _currentIndex = 6),
                        ),
                      ],
                    ),
                  ),
                  // Footer info
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: AppTheme.borderDark)),
                    ),
                    child: const Text(
                      'v1.0.0 - Flutter Multi',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 10),
                    ),
                  )
                ],
              ),
            ),
          
          // Main content section
          Expanded(
            child: Column(
              children: [
                buildHeader(),
                Expanded(
                  child: IndexedStack(
                    index: _currentIndex,
                    children: screens,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      // Mobile bottom navigation
      bottomNavigationBar: !isDesktop
          ? BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) => setState(() => _currentIndex = index),
              selectedItemColor: AppTheme.primaryBlue,
              unselectedItemColor: AppTheme.textMuted,
              backgroundColor: AppTheme.surfaceDark,
              type: BottomNavigationBarType.fixed,
              selectedFontSize: 10,
              unselectedFontSize: 10,
              elevation: 8,
              items: const [
                BottomNavigationBarItem(icon: Icon(Icons.shopping_cart), label: 'POS'),
                BottomNavigationBarItem(icon: Icon(Icons.inventory_2), label: 'Inventario'),
                BottomNavigationBarItem(icon: Icon(Icons.people_alt), label: 'Clientes'),
                BottomNavigationBarItem(icon: Icon(Icons.local_shipping), label: 'Compras'),
                BottomNavigationBarItem(icon: Icon(Icons.receipt_long), label: 'Historial'),
                BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Reportes'),
              ],
            )
          : null,
    );
  }
}

class _SidebarTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        onTap: onTap,
        selected: selected,
        leading: Icon(icon, color: selected ? Colors.white : AppTheme.textMuted),
        title: Text(
          title,
          style: TextStyle(
            color: selected ? Colors.white : AppTheme.textMuted,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            fontSize: 13,
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        selectedTileColor: AppTheme.primaryBlue,
      ),
    );
  }
}
