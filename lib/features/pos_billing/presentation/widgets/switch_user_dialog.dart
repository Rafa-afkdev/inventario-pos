import 'package:flutter/material.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../domain/entities/user_profile.dart';

class SwitchUserDialog extends StatelessWidget {
  const SwitchUserDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return AlertDialog(
      title: const Text(
        'Cambiar de Usuario / Cajero',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: state.allUsers.length,
          itemBuilder: (context, index) {
            final user = state.allUsers[index];
            final isCurrent = user.id == state.currentUser.id;

            return Card(
              color: isCurrent ? AppTheme.primaryBlue.withValues(alpha: 0.2) : AppTheme.surfaceDark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(
                  color: isCurrent ? AppTheme.primaryBlue : AppTheme.borderDark,
                  width: isCurrent ? 1.5 : 1.0,
                ),
              ),
              child: ListTile(
                onTap: () {
                  state.switchUser(user);
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Sesión cambiada a: ${user.name}'),
                      backgroundColor: AppTheme.accentGreen,
                    ),
                  );
                },
                leading: CircleAvatar(
                  backgroundColor: isCurrent ? AppTheme.primaryBlue : AppTheme.borderDark,
                  child: const Icon(Icons.person, color: Colors.white),
                ),
                title: Text(
                  user.name,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: Text(
                  user.role == UserRole.administrador ? 'Administrador' : 'Cajero',
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                ),
                trailing: isCurrent
                    ? const Icon(Icons.check_circle, color: AppTheme.accentGreen)
                    : null,
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: AppTheme.accentRed),
          onPressed: () {
            Navigator.pop(context);
            state.logout();
          },
          icon: const Icon(Icons.logout, size: 16),
          label: const Text('Cerrar Sesión'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}
