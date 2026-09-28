import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/extensions/wayqui_colors.dart';

/// Tarjeta que ve el acreedor con las vías para recordarle el pago al deudor.
///
/// Principal: recordatorio por correo (solo si el deudor tiene cuenta Wayqui).
/// Secundarias: notificación dentro de la app y WhatsApp.
class RequestPaymentCard extends StatelessWidget {
  final WayquiColors colors;
  final VoidCallback? onEmailRemind;
  final VoidCallback? onNotify;
  final VoidCallback? onWhatsApp;

  const RequestPaymentCard({
    super.key,
    required this.colors,
    this.onEmailRemind,
    this.onNotify,
    this.onWhatsApp,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasSecondary = onNotify != null || onWhatsApp != null;

    return Container(
      padding: const EdgeInsets.all(AppConstants.spacing16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.4),
          width: AppConstants.borderWidthList,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            FaIcon(FontAwesomeIcons.bell,
                size: 13, color: theme.colorScheme.primary),
            const SizedBox(width: AppConstants.spacing8),
            Text('Recordar al deudor',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                )),
          ]),
          const SizedBox(height: AppConstants.spacing12),

          if (onEmailRemind != null)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onEmailRemind,
                icon: const FaIcon(FontAwesomeIcons.envelope, size: 13),
                label: const Text('Enviar recordatorio por correo'),
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(AppConstants.borderRadius),
                  ),
                ),
              ),
            ),

          if (onEmailRemind != null && hasSecondary)
            const SizedBox(height: AppConstants.spacing8),

          if (hasSecondary)
            Row(children: [
              if (onNotify != null)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onNotify,
                    icon: const FaIcon(FontAwesomeIcons.paperPlane, size: 12),
                    label: const Text('En app'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.primary,
                      side: BorderSide(
                          color: theme.colorScheme.primary
                              .withValues(alpha: 0.6)),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppConstants.borderRadius),
                      ),
                    ),
                  ),
                ),
              if (onNotify != null && onWhatsApp != null)
                const SizedBox(width: AppConstants.spacing8),
              if (onWhatsApp != null)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onWhatsApp,
                    icon: const FaIcon(FontAwesomeIcons.whatsapp, size: 13),
                    label: const Text('WhatsApp'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.positive,
                      side: BorderSide(
                          color: colors.positive.withValues(alpha: 0.6)),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppConstants.borderRadius),
                      ),
                    ),
                  ),
                ),
            ]),
        ],
      ),
    );
  }
}
