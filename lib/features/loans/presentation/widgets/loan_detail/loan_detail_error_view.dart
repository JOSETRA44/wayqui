import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';

/// Estado de error a pantalla completa cuando el préstamo no se pudo cargar.
class LoanDetailErrorView extends StatelessWidget {
  final String message;

  const LoanDetailErrorView({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacing32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(FontAwesomeIcons.triangleExclamation,
                size: 40, color: theme.colorScheme.error),
            const SizedBox(height: AppConstants.spacing16),
            Text('No se pudo cargar el préstamo',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center),
            const SizedBox(height: AppConstants.spacing8),
            Text(message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
