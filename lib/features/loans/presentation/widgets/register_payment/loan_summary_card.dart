import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/utils/currency_formatter.dart';
import '../../../domain/entities/loan_entity.dart';

/// Tarjeta de cabecera con la descripción del préstamo y su saldo pendiente.
class LoanSummaryCard extends StatelessWidget {
  final LoanEntity loan;

  const LoanSummaryCard({super.key, required this.loan});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppConstants.spacing16),
      decoration: BoxDecoration(
        color:        theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.3),
          width: AppConstants.borderWidthList,
        ),
      ),
      child: Row(
        children: [
          FaIcon(FontAwesomeIcons.fileInvoiceDollar,
              size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: AppConstants.spacing12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(loan.description,
                    style: theme.textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  'Saldo: ${CurrencyFormatter.format(loan.remainingAmount)} '
                  '/ ${CurrencyFormatter.format(loan.amount)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
