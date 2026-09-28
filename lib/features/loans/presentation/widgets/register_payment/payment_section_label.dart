import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';

/// Encabezado de sección del formulario: icono + etiqueta en color primario.
class PaymentSectionLabel extends StatelessWidget {
  final String   label;
  final IconData icon;

  const PaymentSectionLabel({
    super.key,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        FaIcon(icon, size: 13, color: theme.colorScheme.primary),
        const SizedBox(width: AppConstants.spacing8),
        Text(label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
            )),
      ],
    );
  }
}
