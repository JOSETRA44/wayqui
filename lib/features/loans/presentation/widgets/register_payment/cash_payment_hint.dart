import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/extensions/wayqui_colors.dart';

/// Aviso para pagos en efectivo: el comprobante es opcional.
class CashPaymentHint extends StatelessWidget {
  const CashPaymentHint({super.key});

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final colors = theme.extension<WayquiColors>()!;
    return Container(
      padding: const EdgeInsets.all(AppConstants.spacing12),
      decoration: BoxDecoration(
        color:        colors.positive.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        border: Border.all(
            color: colors.positive.withValues(alpha: 0.3),
            width: AppConstants.borderWidthList),
      ),
      child: Row(
        children: [
          FaIcon(FontAwesomeIcons.moneyBill, size: 14, color: colors.positive),
          const SizedBox(width: AppConstants.spacing12),
          Expanded(
            child: Text(
              'Para pagos en efectivo la foto es opcional. '
              'Puedes añadir una nota describiendo el acuerdo.',
              style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.positive),
            ),
          ),
        ],
      ),
    );
  }
}
