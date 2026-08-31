import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../main.dart';
import '../../domain/entities/category.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAddOrEditCategoryModal([Category? categoryToEdit]) {
    final state = AppStateProvider.of(context);
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: categoryToEdit?.name ?? '');
    final descCtrl = TextEditingController(text: categoryToEdit?.description ?? '');
    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surfaceDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderDark),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  categoryToEdit != null ? Icons.edit : Icons.category,
                  color: AppTheme.primaryBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                categoryToEdit != null ? 'Editar Categoría' : 'Nueva Categoría',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Define el nombre y descripción para clasificar tus productos.',
                    style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de la Categoría *',
                      hintText: 'Ej. Bebidas, Snacks, Lácteos, Víveres...',
                      prefixIcon: Icon(Icons.label_outline, size: 20),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'El nombre es obligatorio';
                      }
                      final trimmed = val.trim();
                      final duplicate = state.categories.any(
                        (c) =>
                            c.name.toLowerCase() == trimmed.toLowerCase() &&
                            (categoryToEdit == null || c.id != categoryToEdit.id),
                      );
                      if (duplicate) {
                        return 'Ya existe una categoría con este nombre';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Descripción (Opcional)',
                      hintText: 'Breve descripción de los productos incluidos',
                      prefixIcon: Icon(Icons.notes, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => isSaving = true);

                      try {
                        final cat = Category(
                          id: categoryToEdit?.id.isNotEmpty == true
                              ? categoryToEdit!.id
                              : 'cat-${DateTime.now().millisecondsSinceEpoch}',
                          name: nameCtrl.text.trim(),
                          description: descCtrl.text.trim().isNotEmpty ? descCtrl.text.trim() : null,
                          active: true,
                          createdAt: categoryToEdit?.createdAt ?? DateTime.now().toIso8601String(),
                        );

                        await state.saveCategory(cat);
                        if (!dialogCtx.mounted) return;
                        Navigator.pop(dialogCtx);

                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              categoryToEdit != null
                                  ? 'Categoría actualizada con éxito'
                                  : 'Categoría creada con éxito',
                            ),
                            backgroundColor: AppTheme.accentGreen,
                          ),
                        );
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error al guardar categoría: $e'),
                            backgroundColor: AppTheme.accentRed,
                          ),
                        );
                      }
                    },
              icon: isSaving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check, size: 18),
              label: Text(categoryToEdit != null ? 'Guardar Cambios' : 'Registrar Categoría'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteCategory(Category category) {
    final state = AppStateProvider.of(context);
    final count = state.products.where((p) => p.category.trim().toLowerCase() == category.name.trim().toLowerCase()).length;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppTheme.borderDark),
        ),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppTheme.accentRed, size: 22),
            const SizedBox(width: 8),
            Text('Eliminar "${category.name}"', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '¿Estás seguro de que deseas eliminar esta categoría?',
              style: TextStyle(fontSize: 13),
            ),
            if (count > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.accentAmber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.accentAmber.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: AppTheme.accentAmber, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tiene $count producto(s) asignado(s). Pasarán a "Sin Categoría".',
                        style: const TextStyle(color: AppTheme.accentAmber, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentRed),
            onPressed: () async {
              Navigator.pop(ctx);
              await state.deleteCategory(category);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Categoría "${category.name}" eliminada.'),
                  backgroundColor: AppTheme.accentRed,
                ),
              );
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final categories = state.categories;
    final products = state.products;
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    final filtered = categories.where((c) {
      if (_searchQuery.isEmpty) return true;
      return c.name.toLowerCase().contains(_searchQuery) ||
          (c.description != null && c.description!.toLowerCase().contains(_searchQuery));
    }).toList();

    // Stats
    final totalProductsCategorized = products.where((p) => p.category.isNotEmpty && p.category != 'Sin Categoría').length;

    return Scaffold(
      backgroundColor: AppTheme.backgroundDark,
      body: Padding(
        padding: EdgeInsets.all(isDesktop ? 20 : 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Header: Title & New Category Button
            if (isDesktop)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Gestión de Categorías',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Crea, edita y organiza las categorías de productos para agilizar tus ventas e inventario',
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await state.refreshInventory();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Categorías actualizadas desde la base de datos'),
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
                    onPressed: () => _openAddOrEditCategoryModal(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Nueva Categoría'),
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
                          'Categorías',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () async {
                          await state.refreshInventory();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Categorías actualizadas'),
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
                        onPressed: () => _openAddOrEditCategoryModal(),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Nueva', style: TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Organización y clasificación de productos',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade400),
                  ),
                ],
              ),
            SizedBox(height: isDesktop ? 16 : 10),

            // Summary Metrics
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    icon: Icons.category,
                    iconColor: AppTheme.primaryBlue,
                    title: 'Total Categorías',
                    value: '${categories.length}',
                    subtitle: 'Categorías activas',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    icon: Icons.inventory_2_outlined,
                    iconColor: AppTheme.accentGreen,
                    title: 'Productos Clasificados',
                    value: '$totalProductsCategorized',
                    subtitle: 'De ${products.length} productos totales',
                  ),
                ),
              ],
            ),
            SizedBox(height: isDesktop ? 16 : 10),

            // Search Bar
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceDark,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderDark),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Buscar categoría por nombre o descripción...',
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
            SizedBox(height: isDesktop ? 16 : 10),

            // Category Grid / List
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.category_outlined, size: 54, color: Colors.grey.shade600),
                          const SizedBox(height: 12),
                          Text(
                            _searchQuery.isNotEmpty
                                ? 'No se encontraron categorías con "$_searchQuery"'
                                : 'No hay categorías registradas aún',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 8),
                          if (_searchQuery.isEmpty)
                            ElevatedButton.icon(
                              onPressed: () => _openAddOrEditCategoryModal(),
                              icon: const Icon(Icons.add),
                              label: const Text('Crear Primera Categoría'),
                              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryBlue),
                            ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isDesktop ? 3 : (MediaQuery.of(context).size.width >= 600 ? 2 : 1),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        mainAxisExtent: 135,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final cat = filtered[idx];
                        final prodCount = products
                            .where((p) => p.category.trim().toLowerCase() == cat.name.trim().toLowerCase())
                            .length;

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceDark,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.borderDark),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(Icons.category, color: AppTheme.primaryBlue, size: 20),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cat.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: Colors.white,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (cat.description != null && cat.description!.isNotEmpty)
                                          Text(
                                            cat.description!,
                                            style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          )
                                        else
                                          const Text(
                                            'Sin descripción',
                                            style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontStyle: FontStyle.italic),
                                          ),
                                      ],
                                    ),
                                  ),
                                  // Edit & Delete actions
                                  IconButton(
                                    icon: const Icon(Icons.edit, size: 18, color: AppTheme.textMuted),
                                    onPressed: () => _openAddOrEditCategoryModal(cat),
                                    tooltip: 'Editar Categoría',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                  const SizedBox(width: 10),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.accentRed),
                                    onPressed: () => _confirmDeleteCategory(cat),
                                    tooltip: 'Eliminar Categoría',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: prodCount > 0
                                          ? AppTheme.accentGreen.withValues(alpha: 0.15)
                                          : AppTheme.cardDark,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: prodCount > 0
                                            ? AppTheme.accentGreen.withValues(alpha: 0.3)
                                            : AppTheme.borderDark,
                                      ),
                                    ),
                                    child: Text(
                                      '$prodCount ${prodCount == 1 ? 'producto' : 'productos'}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: prodCount > 0 ? AppTheme.accentGreen : AppTheme.textMuted,
                                      ),
                                    ),
                                  ),
                                  const Text(
                                    'Activa',
                                    style: TextStyle(fontSize: 10.5, color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
                                  ),
                                ],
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

  Widget _buildMetricCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderDark),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(subtitle, style: const TextStyle(fontSize: 10, color: AppTheme.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
