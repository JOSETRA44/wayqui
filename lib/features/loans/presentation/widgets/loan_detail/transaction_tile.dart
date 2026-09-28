import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/extensions/wayqui_colors.dart';
import '../../../../../core/utils/currency_formatter.dart';
import '../../../domain/entities/loan_transaction_entity.dart';
import 'transaction_action_button.dart';

/// Verde de marca de WhatsApp. No pertenece a la paleta de Wayqui: es el color
/// del servicio externo, por eso no vive en [WayquiColors].
const _whatsAppGreen = Color(0xFF25D366);

/// Fila del historial de pagos: método, monto, estado y acciones disponibles.
///
/// El widget no decide quién puede hacer qué: recibe los callbacks ya en null
/// cuando la acción no aplica, y solo pinta los botones que llegaron.
class TransactionTile extends StatelessWidget {
  final LoanTransactionEntity transaction;
  final WayquiColors colors;
  final VoidCallback? onConfirm;
  final VoidCallback? onReject;
  final VoidCallback? onDispute;
  final VoidCallback? onViewEvidence;
  final VoidCallback? onShareWhatsApp;

  const TransactionTile({
    super.key,
    required this.transaction,
    required this.colors,
    this.onConfirm,
    this.onReject,
    this.onDispute,
    this.onViewEvidence,
    this.onShareWhatsApp,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = transaction.status;
    final color = switch (status) {
      TransactionStatus.confirmed => colors.positive,
      TransactionStatus.rejected => colors.negative,
      TransactionStatus.disputed => colors.negative,
      TransactionStatus.pending => colors.pending,
    };
    final statusLabel = switch (status) {
      TransactionStatus.confirmed => 'Confirmado',
      TransactionStatus.rejected => 'Rechazado',
      TransactionStatus.disputed => 'En disputa',
      TransactionStatus.pending => 'Pendiente',
    };
    final fmt = DateFormat('dd MMM yyyy • HH:mm', 'es');
    final icon = switch (transaction.paymentMethod) {
      PaymentMethod.yape => FontAwesomeIcons.mobileRetro,
      PaymentMethod.plin => FontAwesomeIcons.mobileRetro,
      PaymentMethod.cash => FontAwesomeIcons.moneyBill,
      PaymentMethod.bankTransfer => FontAwesomeIcons.buildingColumns,
      PaymentMethod.other => FontAwesomeIcons.circleDollarToSlot,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: AppConstants.spacing12),
      padding: const EdgeInsets.all(AppConstants.spacing12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        border: Border.all(
          color: color.withValues(alpha: 0.4),
          width: AppConstants.borderWidthList,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Cabecera ──────────────────────────────────────────────
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.12),
              ),
              child: Center(child: FaIcon(icon, size: 14, color: color)),
            ),
            const SizedBox(width: AppConstants.spacing12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(transaction.paymentMethod.label,
                          style: theme.textTheme.labelLarge),
                      Text(
                        CurrencyFormatter.format(transaction.amount),
                        style: theme.textTheme.titleSmall
                            ?.copyWith(color: color),
                      ),
                    ],
                  ),
                  Text(
                    fmt.format(transaction.createdAt.toLocal()),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            ),
          ]),

          // ── Estado + acciones principales ─────────────────────────
          const SizedBox(height: AppConstants.spacing8),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(99),
                  border:
                      Border.all(color: color.withValues(alpha: 0.3)),
                ),
                child: Text(statusLabel,
                    style:
                        theme.textTheme.labelSmall?.copyWith(color: color)),
              ),
              const Spacer(),
              if (onConfirm != null)
                TransactionActionButton(
                  icon: FontAwesomeIcons.check,
                  label: 'Confirmar',
                  color: colors.positive,
                  onTap: onConfirm!,
                ),
              if (onReject != null) ...[
                const SizedBox(width: 4),
                TransactionActionButton(
                  icon: FontAwesomeIcons.xmark,
                  label: 'Rechazar',
                  color: colors.negative,
                  onTap: onReject!,
                ),
              ],
              if (onDispute != null) ...[
                const SizedBox(width: 4),
                TransactionActionButton(
                  icon: FontAwesomeIcons.triangleExclamation,
                  label: 'Disputar',
                  color: colors.pending,
                  onTap: onDispute!,
                ),
              ],
            ],
          ),

          // ── N° de operación ───────────────────────────────────────
          if (transaction.operationId != null) ...[
            const SizedBox(height: AppConstants.spacing8),
            Row(children: [
              FaIcon(FontAwesomeIcons.hashtag,
                  size: 10,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
              const SizedBox(width: 5),
              Text('Op. ${transaction.operationId}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color:
                        theme.colorScheme.onSurface.withValues(alpha: 0.55),
                    fontFamily: 'monospace',
                  )),
            ]),
          ],

          // ── Notas ─────────────────────────────────────────────────
          if (transaction.notes != null) ...[
            const SizedBox(height: AppConstants.spacing8),
            Row(children: [
              FaIcon(FontAwesomeIcons.comment,
                  size: 11,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(transaction.notes!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    )),
              ),
            ]),
          ],

          // ── Acciones secundarias: evidencia + WhatsApp ────────────
          if (onViewEvidence != null || onShareWhatsApp != null) ...[
            const SizedBox(height: AppConstants.spacing8),
            Row(children: [
              if (onViewEvidence != null)
                TextButton.icon(
                  style: _compactButtonStyle(theme.colorScheme.primary),
                  onPressed: onViewEvidence,
                  icon: const FaIcon(FontAwesomeIcons.image, size: 11),
                  label: Text('Ver evidencia',
                      style: theme.textTheme.labelSmall),
                ),
              if (onShareWhatsApp != null) ...[
                const SizedBox(width: 4),
                TextButton.icon(
                  style: _compactButtonStyle(_whatsAppGreen),
                  onPressed: onShareWhatsApp,
                  icon: const FaIcon(FontAwesomeIcons.whatsapp, size: 11),
                  label:
                      Text('Compartir', style: theme.textTheme.labelSmall),
                ),
              ],
            ]),
          ],
        ],
      ),
    );
  }

  ButtonStyle _compactButtonStyle(Color foreground) => TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: foreground,
      );
}
