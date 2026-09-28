import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';

/// Encabezado de sección con icono y línea divisoria a la derecha.
class LoanSectionHeader extends StatelessWidget {
  final String label;
  final IconData icon;

  const LoanSectionHeader({
    super.key,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        FaIcon(icon, size: 14, color: theme.colorScheme.primary),
        const SizedBox(width: AppConstants.spacing8),
        Text(label,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
              letterSpacing: 0.4,
            )),
        const SizedBox(width: AppConstants.spacing8),
        Expanded(child: Divider(color: theme.colorScheme.outline)),
      ],
    );
  }
}
