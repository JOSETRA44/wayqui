import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/extensions/wayqui_colors.dart';
import '../../../domain/entities/loan_transaction_entity.dart';

/// Chips de selección del método de pago (Yape, Plin, efectivo…).
///
/// Cada método tiene su color de marca en la extensión [WayquiColors].
class PaymentMethodSelector extends StatelessWidget {
  final PaymentMethod               selected;
  final ValueChanged<PaymentMethod> onChanged;

  const PaymentMethodSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  Color _colorFor(PaymentMethod m, WayquiColors colors) => switch (m) {
        PaymentMethod.yape         => colors.yape,
        PaymentMethod.plin         => colors.plin,
        PaymentMethod.cash         => colors.positive,
        PaymentMethod.bankTransfer => colors.pending,
        PaymentMethod.other        => colors.negative,
      };

  IconData _iconFor(PaymentMethod m) => switch (m) {
        PaymentMethod.yape         => FontAwesomeIcons.mobileRetro,
        PaymentMethod.plin         => FontAwesomeIcons.mobileRetro,
        PaymentMethod.cash         => FontAwesomeIcons.moneyBill,
        PaymentMethod.bankTransfer => FontAwesomeIcons.buildingColumns,
        PaymentMethod.other        => FontAwesomeIcons.circleDollarToSlot,
      };

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final colors = theme.extension<WayquiColors>()!;
    return Wrap(
      spacing: AppConstants.spacing8,
      runSpacing: AppConstants.spacing8,
      children: PaymentMethod.values.map((m) {
        final isSelected = m == selected;
        final color      = _colorFor(m, colors);
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onChanged(m);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? color.withValues(alpha: 0.15)
                  : theme.colorScheme.surface,
              borderRadius:
                  BorderRadius.circular(AppConstants.borderRadius),
              border: Border.all(
                color: isSelected
                    ? color
                    : theme.colorScheme.outline.withValues(alpha: 0.5),
                width: isSelected
                    ? AppConstants.borderWidth
                    : AppConstants.borderWidthList,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FaIcon(_iconFor(m),
                    size: 13,
                    color: isSelected
                        ? color
                        : theme.colorScheme.onSurface
                            .withValues(alpha: 0.5)),
                const SizedBox(width: 6),
                Text(m.label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: isSelected
                          ? color
                          : theme.colorScheme.onSurface
                              .withValues(alpha: 0.7),
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    )),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
