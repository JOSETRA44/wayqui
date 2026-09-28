import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/constants/app_constants.dart';

/// Estado vacío: icono grande apagado, título y una línea de explicación.
///
/// Cinco pantallas repetían esta misma columna cambiando solo el icono y los
/// textos, con alphas ligeramente distintos entre copias. Aquí quedan fijados.
///
/// No incluye animación de entrada a propósito: cada pantalla decide si la
/// necesita encadenando `.animate().fadeIn(...)` sobre esta instancia.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String   title;

  /// Segunda línea, opcional. Admite saltos de línea manuales.
  final String? subtitle;

  /// Variante reducida para las pestañas del home, donde el estado vacío
  /// convive con una TabBar y no debe competir con ella.
  final bool compact;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme     = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FaIcon(
            icon,
            size:  compact ? 44 : 48,
            color: onSurface.withValues(alpha: compact ? 0.18 : 0.2),
          ),
          const SizedBox(height: AppConstants.spacing16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: (compact ? theme.textTheme.bodyMedium : theme.textTheme.titleMedium)
                ?.copyWith(color: onSurface.withValues(alpha: 0.4)),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppConstants.spacing8),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: onSurface.withValues(alpha: 0.35),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
