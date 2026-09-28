import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/extensions/wayqui_colors.dart';
import '../../../../auth/presentation/providers/auth_notifier.dart';
import '../../../domain/entities/loan_entity.dart';
import '../../../domain/entities/loan_transaction_entity.dart';
import '../../providers/loan_detail_notifier.dart';
import '../../providers/loans_providers.dart';
import 'amount_progress_card.dart';
import 'debtor_card.dart';
import 'empty_transactions_card.dart';
import 'loan_section_header.dart';
import 'request_payment_card.dart';
import 'transaction_tile.dart';

/// Contenido del detalle una vez cargados el préstamo y sus transacciones.
///
/// Aquí solo se decide *qué acciones están disponibles* para el usuario
/// actual; la ejecución vive en [LoanDetailActions].
class LoanDetailBody extends ConsumerWidget {
  final Map<String, dynamic> data;
  final String loanId;

  const LoanDetailBody({
    super.key,
    required this.data,
    required this.loanId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).extension<WayquiColors>()!;
    final uid = ref.watch(authProvider).value?.id;
    final actions = ref.watch(loanDetailActionsProvider(loanId));

    final loan = LoanEntity.fromJson(Map<String, dynamic>.from(
      data['loan'] as Map? ?? data,
    ));

    final rawTransactions = data['transactions'] as List? ?? [];
    final transactions = rawTransactions
        .map((t) => LoanTransactionEntity.fromJson(
            Map<String, dynamic>.from(t as Map)))
        .toList();

    final isCreditor = loan.creditorId == uid;
    final debtorPhone = loan.debtorPhone;
    // El recordatorio por correo exige que el deudor tenga cuenta Wayqui;
    // WhatsApp solo necesita un número.
    final canEmailRemind = loan.isActive && isCreditor && loan.debtorId != null;
    final canRequestPayment = loan.isActive &&
        isCreditor &&
        (loan.debtorId != null || debtorPhone != null);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(loanDetailProvider(loanId)),
      child: ListView(
        padding: const EdgeInsets.all(AppConstants.spacing16),
        children: [
          DebtorCard(loan: loan, colors: colors)
              .animate()
              .fadeIn(duration: 300.ms),

          const SizedBox(height: AppConstants.spacing16),

          AmountProgressCard(loan: loan, colors: colors)
              .animate()
              .fadeIn(delay: 100.ms)
              .slideY(begin: 0.1, end: 0),

          const SizedBox(height: AppConstants.spacing16),

          if (canRequestPayment) ...[
            RequestPaymentCard(
              colors: colors,
              onEmailRemind: canEmailRemind
                  ? () => actions.sendEmailReminder(context, loan)
                  : null,
              onNotify: loan.debtorId != null
                  ? () => actions.requestPayment(context, loan)
                  : null,
              onWhatsApp: debtorPhone != null
                  ? () => actions.remindWhatsApp(loan)
                  : null,
            ).animate().fadeIn(delay: 200.ms),
            const SizedBox(height: AppConstants.spacing16),
          ],

          const LoanSectionHeader(
              label: 'Historial de pagos',
              icon: FontAwesomeIcons.clockRotateLeft),
          const SizedBox(height: AppConstants.spacing12),

          if (transactions.isEmpty)
            const EmptyTransactionsCard()
          else
            ...transactions.asMap().entries.map((entry) {
              final txn = entry.value;
              final isPending = txn.status == TransactionStatus.pending;
              final isConfirmed = txn.status == TransactionStatus.confirmed;

              return TransactionTile(
                transaction: txn,
                colors: colors,
                onConfirm: isPending && isCreditor
                    ? () => actions.confirmTransaction(context, txn.id)
                    : null,
                onReject: isPending && isCreditor
                    ? () => actions.rejectTransaction(context, txn.id)
                    : null,
                onDispute: (isPending || isConfirmed) && isCreditor
                    ? () => actions.disputeTransaction(context, txn.id)
                    : null,
                onViewEvidence: txn.hasEvidence
                    ? () => actions.viewEvidence(context, txn.evidencePath!)
                    : null,
                onShareWhatsApp:
                    isConfirmed && isCreditor && debtorPhone != null
                        ? () => actions.shareWhatsApp(loan, txn)
                        : null,
              ).animate().fadeIn(
                  delay: Duration(milliseconds: 300 + entry.key * 60));
            }),

          // Espacio inferior para que el FAB no tape la última fila
          const SizedBox(height: AppConstants.spacing80),
        ],
      ),
    );
  }
}
