import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/extensions/wayqui_colors.dart';
import '../../../../../core/utils/currency_formatter.dart';
import '../../../domain/entities/loan_entity.dart';

/// Monto prestado, saldo pendiente, barra de avance y descripción.
class AmountProgressCard extends StatelessWidget {
  final LoanEntity loan;
  final WayquiColors colors;

  const AmountProgressCard({
    super.key,
    required this.loan,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = loan.progressPercent.clamp(0.0, 1.0);
    final isFullyPaid = loan.isFullyPaid;
    final mutedLabel = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
    );

    return Container(
      padding: const EdgeInsets.all(AppConstants.spacing16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        border: Border.all(
          color: theme.colorScheme.outline,
          width: AppConstants.borderWidth,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Monto prestado', style: mutedLabel),
                  Text(CurrencyFormatter.format(loan.amount),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.onSurface,
                      )),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Saldo pendiente', style: mutedLabel),
                  Text(
                    CurrencyFormatter.format(loan.remainingAmount),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: isFullyPaid ? colors.positive : colors.negative,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacing12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor:
                  theme.colorScheme.outline.withValues(alpha: 0.3),
              valueColor: AlwaysStoppedAnimation<Color>(
                isFullyPaid ? colors.positive : colors.pending,
              ),
            ),
          ),
          const SizedBox(height: AppConstants.spacing8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pagado: ${CurrencyFormatter.format(loan.paidAmount)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.positive,
                ),
              ),
              Text(
                '${(progress * 100).toStringAsFixed(0)}%',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
          if (loan.description.isNotEmpty) ...[
            const SizedBox(height: AppConstants.spacing8),
            Divider(color: theme.colorScheme.outline.withValues(alpha: 0.5)),
            const SizedBox(height: AppConstants.spacing8),
            Row(children: [
              FaIcon(FontAwesomeIcons.alignLeft,
                  size: 11,
                  color:
                      theme.colorScheme.onSurface.withValues(alpha: 0.45)),
              const SizedBox(width: AppConstants.spacing8),
              Expanded(
                child: Text(loan.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    )),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}
