import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../main.dart';
import '../../domain/entities/category.dart';

class CategoryModal extends StatefulWidget {
  final Function(Category)? onCategoryCreated;

  const CategoryModal({super.key, this.onCategoryCreated});

  @override
  State<CategoryModal> createState() => _CategoryModalState();
}

class _CategoryModalState extends State<CategoryModal> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _handleSaveCategory(AppState state) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final name = _nameController.text.trim();
      final desc = _descController.text.trim();

      final exists = state.categories.any(
        (c) => c.name.toLowerCase() == name.toLowerCase(),
      );

      if (exists) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ya existe una categoría con ese nombre.'),
            backgroundColor: AppTheme.accentAmber,
          ),
        );
        setState(() => _isLoading = false);
        return;
      }

      final newCat = Category(
        id: 'cat-${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        description: desc.isNotEmpty ? desc : null,
        active: true,
        createdAt: DateTime.now().toIso8601String(),
      );

      await state.saveCategory(newCat);

      if (!mounted) return;

      widget.onCategoryCreated?.call(newCat);

      _nameController.clear();
      _descController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Categoría "$name" guardada con éxito.'),
          backgroundColor: AppTheme.accentGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar categoría: $e'),
          backgroundColor: AppTheme.accentRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _confirmDeleteCategory(AppState state, Category cat) {
    final productsCount = state.products
        .where((p) => p.category.toLowerCase() == cat.name.toLowerCase())
        .length;

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppTheme.borderDark),
        ),
        title: Row(
          children: [
            const Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 22),
            const SizedBox(width: 8),
            Text('Eliminar "${cat.name}"', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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
            if (productsCount > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.accentAmber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.accentAmber.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber, color: AppTheme.accentAmber, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Hay $productsCount producto(s) asignados a esta categoría.',
                        style: const TextStyle(color: AppTheme.accentAmber, fontSize: 11),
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
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancelar', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentRed),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await state.deleteCategory(cat);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Categoría "${cat.name}" eliminada.'),
                  backgroundColor: AppTheme.accentRed,
                ),
              );
            },
            icon: const Icon(Icons.delete, size: 16),
            label: const Text('Eliminar Categoría'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    final isMobile = MediaQuery.of(context).size.width < 700;

    return Dialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderDark),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 500,
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.category_outlined, color: AppTheme.primaryBlue, size: 22),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gestión de Categorías',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        'Crear y eliminar categorías sincronizadas con Supabase',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppTheme.textMuted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Form to create category
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de la Categoría *',
                      hintText: 'Ej. Lácteos, Carnicería, Herramientas',
                      prefixIcon: Icon(Icons.label_outline, color: AppTheme.textMuted, size: 20),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingrese el nombre de la categoría' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descController,
                    decoration: const InputDecoration(
                      labelText: 'Descripción (Opcional)',
                      hintText: 'Breve detalle de los productos pertenecientes',
                      prefixIcon: Icon(Icons.notes_outlined, color: AppTheme.textMuted, size: 20),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : () => _handleSaveCategory(state),
                    icon: _isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.add, size: 18),
                    label: Text(_isLoading ? 'Guardando...' : 'Crear y Guardar Categoría'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Divider(),
            const SizedBox(height: 8),

            // List of existing categories
            const Text(
              'Categorías Existentes',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: state.categories.isEmpty
                  ? const Center(
                      child: Text('No hay categorías registradas', style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: state.categories.length,
                      itemBuilder: (context, index) {
                        final cat = state.categories[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          color: AppTheme.primaryDark,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: const BorderSide(color: AppTheme.borderDark),
                          ),
                          child: ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              radius: 14,
                              backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.2),
                              child: Text(
                                cat.name.isNotEmpty ? cat.name[0].toUpperCase() : 'C',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue),
                              ),
                            ),
                            title: Text(cat.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            subtitle: cat.description != null && cat.description!.isNotEmpty
                                ? Text(cat.description!, style: const TextStyle(color: AppTheme.textMuted, fontSize: 11))
                                : null,
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 18),
                              tooltip: 'Eliminar categoría',
                              onPressed: () => _confirmDeleteCategory(state, cat),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cerrar', style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
