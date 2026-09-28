import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/extensions/wayqui_colors.dart';
import '../../../domain/entities/loan_entity.dart';

/// Tarjeta de cabecera: quién debe, su teléfono, el estado del préstamo y,
/// si la tiene, la fecha de vencimiento.
class DebtorCard extends StatelessWidget {
  final LoanEntity loan;
  final WayquiColors colors;

  const DebtorCard({
    super.key,
    required this.loan,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = loan.debtorName ?? 'Sin nombre';
    final phone = loan.debtorPhone;
    final statusColor = _statusColor(loan.status, colors);
    final initials = _initials(name);

    return Container(
      padding: const EdgeInsets.all(AppConstants.spacing16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppConstants.borderRadiusLarge),
        border: Border.all(
          color: theme.colorScheme.outline,
          width: AppConstants.borderWidth,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: statusColor.withValues(alpha: 0.15),
              border: Border.all(color: statusColor, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(initials,
                style: theme.textTheme.titleMedium
                    ?.copyWith(color: statusColor)),
          ),
          const SizedBox(width: AppConstants.spacing16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: theme.textTheme.titleMedium),
                if (phone != null) ...[
                  const SizedBox(height: 2),
                  Row(children: [
                    FaIcon(FontAwesomeIcons.mobileScreen,
                        size: 11,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.5)),
                    const SizedBox(width: 4),
                    Text(phone,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6),
                        )),
                  ]),
                ],
                const SizedBox(height: AppConstants.spacing8),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                        color: statusColor.withValues(alpha: 0.4)),
                  ),
                  child: Text(loan.status.label,
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: statusColor)),
                ),
              ],
            ),
          ),
          if (loan.dueDate != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FaIcon(FontAwesomeIcons.calendarDays,
                    size: 12,
                    color:
                        theme.colorScheme.onSurface.withValues(alpha: 0.45)),
                const SizedBox(height: 4),
                Text(
                  DateFormat('dd MMM', 'es').format(loan.dueDate!),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Iniciales para el avatar: dos si hay nombre y apellido, una si no.
  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts[0].isNotEmpty ? parts[0][0].toUpperCase() : '?';
  }

  Color _statusColor(LoanStatus status, WayquiColors c) => switch (status) {
        LoanStatus.active => c.positive,
        LoanStatus.partiallyPaid => c.pending,
        LoanStatus.paid => c.positive,
        LoanStatus.cancelled => c.negative,
        LoanStatus.disputed => c.negative,
      };
}
