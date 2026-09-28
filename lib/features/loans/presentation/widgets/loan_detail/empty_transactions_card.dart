import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';

/// Estado vacío del historial: el préstamo aún no tiene pagos registrados.
class EmptyTransactionsCard extends StatelessWidget {
  const EmptyTransactionsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppConstants.spacing24),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.5),
        ),
      ),
      child: Column(children: [
        FaIcon(FontAwesomeIcons.clockRotateLeft,
            size: 28,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.25)),
        const SizedBox(height: AppConstants.spacing12),
        Text('Sin pagos registrados',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
            )),
      ]),
    ).animate().fadeIn(duration: 400.ms);
  }
}
