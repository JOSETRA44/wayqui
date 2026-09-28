import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/extensions/wayqui_colors.dart';

/// Diálogo de confirmación de un pago recibido.
/// Devuelve `true` si el acreedor confirma, `false`/`null` si cancela.
class ConfirmPaymentDialog extends StatelessWidget {
  const ConfirmPaymentDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<WayquiColors>()!;
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        side: BorderSide(
            color: theme.colorScheme.outline,
            width: AppConstants.borderWidth),
      ),
      title: Text('Confirmar pago', style: theme.textTheme.titleMedium),
      content: Text(
        '¿Confirmas que recibiste este pago? '
        'Esta acción actualizará el balance del préstamo.',
        style: theme.textTheme.bodyMedium,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.positive,
            foregroundColor: Colors.white,
            elevation: AppConstants.elevation,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppConstants.borderRadius),
              side: BorderSide(color: theme.colorScheme.outline),
            ),
          ),
          onPressed: () {
            HapticFeedback.mediumImpact();
            Navigator.pop(context, true);
          },
          child: const Text('Confirmar'),
        ),
      ],
    );
  }
}
