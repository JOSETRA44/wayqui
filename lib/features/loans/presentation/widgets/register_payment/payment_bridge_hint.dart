import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/extensions/wayqui_colors.dart';
import '../../../domain/entities/loan_transaction_entity.dart';

/// Aviso para pagos por Yape o Plin: recuerda adjuntar la captura.
class PaymentBridgeHint extends StatelessWidget {
  final PaymentMethod method;

  const PaymentBridgeHint({super.key, required this.method});

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final colors = theme.extension<WayquiColors>()!;
    final color  = method == PaymentMethod.yape ? colors.yape : colors.plin;
    final label  = method == PaymentMethod.yape ? 'Yape' : 'Plin';

    return Container(
      padding: const EdgeInsets.all(AppConstants.spacing12),
      decoration: BoxDecoration(
        color:        color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        border: Border.all(
            color: color.withValues(alpha: 0.3),
            width: AppConstants.borderWidthList),
      ),
      child: Row(
        children: [
          FaIcon(FontAwesomeIcons.mobileRetro, size: 14, color: color),
          const SizedBox(width: AppConstants.spacing12),
          Expanded(
            child: Text(
              'Luego de pagar por $label, adjunta la captura de pantalla '
              'del comprobante.',
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
