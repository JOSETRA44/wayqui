import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/extensions/wayqui_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/loan_entity.dart';
import '../../domain/entities/loan_transaction_entity.dart';
import '../widgets/loan_detail/confirm_payment_dialog.dart';
import '../widgets/loan_detail/evidence_modal.dart';
import '../widgets/loan_detail/reason_dialog.dart';
import 'loans_providers.dart';

/// Acciones del acreedor/deudor sobre un préstamo concreto.
///
/// Se expone como `Provider.family` en vez de `AsyncNotifier` a propósito:
/// ninguna de estas acciones produce estado propio que la pantalla deba
/// observar. Todas delegan en `loansProvider.notifier` y luego invalidan
/// `loanDetailProvider`, que es quien realmente manda en lo que se pinta.
/// Un `AsyncNotifier` aquí solo añadiría un `AsyncValue` que nadie mira.
final loanDetailActionsProvider =
    Provider.autoDispose.family<LoanDetailActions, String>(
  (ref, loanId) => LoanDetailActions(ref, loanId),
  name: 'loanDetailActions',
);

/// Controlador de acciones de la pantalla de detalle.
///
/// Cada método recibe el [BuildContext] porque necesita abrir diálogos y
/// mostrar snackbars; el `Ref` queda dentro y no se filtra a los widgets.
class LoanDetailActions {
  final Ref _ref;
  final String _loanId;

  const LoanDetailActions(this._ref, this._loanId);

  // ── Acciones del acreedor ────────────────────────────────────────────────

  Future<void> confirmTransaction(
    BuildContext context,
    String transactionId,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const ConfirmPaymentDialog(),
    );
    if (ok != true) return;

    HapticFeedback.mediumImpact();
    try {
      await _ref.read(loansProvider.notifier).confirmTransaction(transactionId);
      _ref.invalidate(loanDetailProvider(_loanId));
      if (!context.mounted) return;
      _showMessage(
        context,
        'Pago confirmado',
        // Verde de éxito: antes se calculaba con una condición que siempre
        // resolvía a null (MaterialApp siempre es ancestro), así que el
        // snackbar nunca llegaba a pintarse en positivo.
        color: Theme.of(context).extension<WayquiColors>()!.positive,
      );
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  Future<void> rejectTransaction(
    BuildContext context,
    String transactionId,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const ReasonDialog(
        title: 'Rechazar pago',
        hint: '¿Por qué rechazas este pago?',
      ),
    );
    if (reason == null) return;

    HapticFeedback.mediumImpact();
    try {
      await _ref.read(loansProvider.notifier).rejectTransaction(
            transactionId,
            reason: reason.isEmpty ? null : reason,
          );
      _ref.invalidate(loanDetailProvider(_loanId));
      if (!context.mounted) return;
      _showMessage(context, 'Pago rechazado');
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  Future<void> disputeTransaction(
    BuildContext context,
    String transactionId,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const ReasonDialog(
        title: 'Disputar pago',
        hint: '¿Por qué estás disputando este pago?',
      ),
    );
    if (reason == null) return;

    HapticFeedback.mediumImpact();
    try {
      await _ref.read(loansProvider.notifier).disputeTransaction(
            transactionId,
            reason: reason.isEmpty ? null : reason,
          );
      _ref.invalidate(loanDetailProvider(_loanId));
      if (!context.mounted) return;
      _showMessage(context, 'Pago marcado como disputado');
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  /// Pide la URL firmada del comprobante y la muestra en un bottom sheet.
  Future<void> viewEvidence(
    BuildContext context,
    String storagePath,
  ) async {
    try {
      final url = await _ref.read(evidenceUrlProvider(storagePath).future);
      if (!context.mounted) return;
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => EvidenceModal(url: url),
      );
    } catch (e) {
      if (context.mounted) {
        _showError(context, e, prefix: 'No se pudo cargar la evidencia');
      }
    }
  }

  Future<void> sendEmailReminder(
    BuildContext context,
    LoanEntity loan,
  ) async {
    final name = loan.debtorName ?? 'el deudor';
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Enviar recordatorio'),
        content: Text('¿Enviar un recordatorio por correo a $name '
            'sobre su saldo pendiente?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    HapticFeedback.mediumImpact();
    try {
      await _ref.read(loansProvider.notifier).sendEmailReminder(loan.id);
      if (!context.mounted) return;
      _showMessage(context, 'Recordatorio enviado a $name');
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  Future<void> requestPayment(BuildContext context, LoanEntity loan) async {
    HapticFeedback.mediumImpact();
    try {
      await _ref.read(loansProvider.notifier).requestPayment(loan.id);
      if (!context.mounted) return;
      final name = loan.debtorName ?? 'el deudor';
      _showMessage(context, 'Notificación enviada a $name');
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  // ── WhatsApp ─────────────────────────────────────────────────────────────

  /// Avisa al deudor de que su pago quedó confirmado.
  Future<void> shareWhatsApp(LoanEntity loan, LoanTransactionEntity txn) {
    final operacion =
        txn.operationId != null ? 'N° Op: ${txn.operationId}. ' : '';
    return _openWhatsApp(
      phone: loan.debtorPhone,
      message: 'Confirmé tu pago de ${CurrencyFormatter.format(txn.amount)} '
          'via ${txn.paymentMethod.label}. '
          '$operacion'
          'Saldo pendiente: '
          '${CurrencyFormatter.format(loan.remainingAmount)}. '
          '— Wayqui',
    );
  }

  /// Recuerda al deudor el saldo que sigue abierto.
  Future<void> remindWhatsApp(LoanEntity loan) {
    final name = loan.debtorName ?? 'amigo/a';
    return _openWhatsApp(
      phone: loan.debtorPhone,
      message: 'Hola $name, te recuerdo que tienes un pago pendiente de '
          '${CurrencyFormatter.format(loan.remainingAmount)} '
          'en Wayqui para "${loan.description}". '
          '¡Gracias!',
    );
  }
}

/// Único sitio donde se arma el enlace `wa.me`.
///
/// El número llega con espacios, guiones o el `+` del prefijo: wa.me solo
/// acepta dígitos, así que se limpia aquí en vez de en cada llamada.
Future<void> _openWhatsApp({
  required String? phone,
  required String message,
}) async {
  final digits = (phone ?? '').replaceAll(RegExp(r'[^\d]'), '');
  final uri = Uri.parse(
    'https://wa.me/$digits?text=${Uri.encodeComponent(message)}',
  );
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

// ── Feedback al usuario ────────────────────────────────────────────────────

void _showMessage(BuildContext context, String text, {Color? color}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: color,
    behavior: SnackBarBehavior.floating,
  ));
}

/// Muestra el mensaje apto para el usuario y manda el detalle técnico a los
/// logs, para no filtrar textos de Postgres/Storage a la interfaz.
void _showError(BuildContext context, Object error, {String prefix = 'Error'}) {
  final failure = mapError(error);
  if (failure.debugDetail != null) {
    debugPrint('[LoanDetail] ${failure.debugDetail}');
  }
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text('$prefix: ${failure.message}'),
    backgroundColor: Theme.of(context).colorScheme.error,
    behavior: SnackBarBehavior.floating,
  ));
}
