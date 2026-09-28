import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/constants/app_constants.dart';
import '../../core/error/error_mapper.dart';

/// Vista de error a pantalla completa para el rama `error` de un `AsyncValue`.
///
/// Antes cada pantalla improvisaba la suya: desde un `Text(e.toString())` pelado
/// —que enseñaba al usuario el volcado crudo de Postgres— hasta una versión con
/// icono. Aquí se unifica y, de paso, el texto pasa siempre por [mapError], que
/// es quien decide qué se le puede enseñar a una persona.
class AppErrorView extends StatelessWidget {
  /// El error tal cual llega del `AsyncValue`. Si ya es un `String` se asume
  /// redactado y se muestra sin tocar.
  final Object error;

  /// Si se indica, se pinta un botón para reintentar la operación.
  final VoidCallback? onRetry;

  final String retryLabel;

  const AppErrorView({
    super.key,
    required this.error,
    this.onRetry,
    this.retryLabel = 'Reintentar',
  });

  @override
  Widget build(BuildContext context) {
    final theme   = Theme.of(context);
    final mensaje = error is String ? error as String : mapError(error).message;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacing32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(FontAwesomeIcons.triangleExclamation,
                size: 36, color: theme.colorScheme.error),
            const SizedBox(height: AppConstants.spacing16),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppConstants.spacing16),
              OutlinedButton.icon(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.primary,
                  side: BorderSide(
                    color: theme.colorScheme.primary,
                    width: AppConstants.borderWidthList,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppConstants.borderRadius),
                  ),
                ),
                icon:  const FaIcon(FontAwesomeIcons.arrowsRotate, size: 14),
                label: Text(retryLabel, style: theme.textTheme.labelMedium),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
