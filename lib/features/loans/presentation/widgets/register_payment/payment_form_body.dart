import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../domain/entities/loan_entity.dart';
import '../../../domain/entities/loan_transaction_entity.dart';
import 'cash_payment_hint.dart';
import 'evidence_pick_row.dart';
import 'evidence_preview.dart';
import 'loan_summary_card.dart';
import 'payment_amount_field.dart';
import 'payment_bridge_hint.dart';
import 'payment_form_model.dart';
import 'payment_method_selector.dart';
import 'payment_section_label.dart';
import 'payment_submit_button.dart';

/// Formulario completo de registro de pago.
///
/// Recibe tres objetos en lugar de los dieciséis parámetros sueltos que tenía
/// antes: los campos ([PaymentFormFields]), el estado ([RegisterPaymentFormState])
/// y las acciones ([PaymentFormCallbacks]).
class PaymentFormBody extends StatelessWidget {
  final LoanEntity               loan;
  final PaymentFormFields        fields;
  final RegisterPaymentFormState state;
  final PaymentFormCallbacks     callbacks;

  const PaymentFormBody({
    super.key,
    required this.loan,
    required this.fields,
    required this.state,
    required this.callbacks,
  });

  /// Los métodos digitales piden N° de operación; efectivo y "otro" no.
  bool get _pideOperationId =>
      state.method == PaymentMethod.yape ||
      state.method == PaymentMethod.plin ||
      state.method == PaymentMethod.bankTransfer;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: fields.formKey,
      child: ListView(
        padding: const EdgeInsets.all(AppConstants.spacing16),
        children: [
          // ── Resumen del préstamo ──────────────────────────────────
          LoanSummaryCard(loan: loan).animate().fadeIn(duration: 250.ms),

          const SizedBox(height: AppConstants.spacing24),

          // ── Método de pago ────────────────────────────────────────
          const PaymentSectionLabel(
              label: 'Método de pago', icon: FontAwesomeIcons.creditCard),
          const SizedBox(height: AppConstants.spacing12),
          PaymentMethodSelector(
            selected:  state.method,
            onChanged: callbacks.onMethodChanged,
          ).animate().fadeIn(delay: 80.ms),

          const SizedBox(height: AppConstants.spacing24),

          // ── Monto ─────────────────────────────────────────────────
          const PaymentSectionLabel(
              label: 'Monto a pagar', icon: FontAwesomeIcons.coins),
          const SizedBox(height: AppConstants.spacing12),
          PaymentAmountField(loan: loan, controller: fields.amountCtrl)
              .animate().fadeIn(delay: 120.ms),

          const SizedBox(height: AppConstants.spacing24),

          // ── Comprobante ───────────────────────────────────────────
          PaymentSectionLabel(
            label: state.method == PaymentMethod.cash
                ? 'Comprobante (opcional)'
                : 'Comprobante',
            icon: FontAwesomeIcons.image,
          ),
          const SizedBox(height: AppConstants.spacing8),

          if (state.method == PaymentMethod.yape ||
              state.method == PaymentMethod.plin) ...[
            PaymentBridgeHint(method: state.method),
            const SizedBox(height: AppConstants.spacing12),
          ],

          if (state.method == PaymentMethod.cash) ...[
            const CashPaymentHint(),
            const SizedBox(height: AppConstants.spacing12),
          ],

          if (state.isProcessingImage)
            const Center(child: Padding(
              padding: EdgeInsets.symmetric(vertical: AppConstants.spacing16),
              child: CircularProgressIndicator(),
            ))
          else if (state.evidence != null)
            EvidencePreview(
              image:    state.evidence!,
              ocr:      state.ocrResult,
              onRemove: callbacks.onRemoveEvidence,
            ).animate().fadeIn(duration: 300.ms)
          else
            EvidencePickRow(
              onCamera:  callbacks.onPickCamera,
              onGallery: callbacks.onPickGallery,
            ).animate().fadeIn(delay: 160.ms),

          const SizedBox(height: AppConstants.spacing24),

          // ── N° de operación (Yape / Plin / transferencia) ──────────
          if (_pideOperationId) ...[
            const PaymentSectionLabel(
                label: 'N° de operación', icon: FontAwesomeIcons.hashtag),
            const SizedBox(height: AppConstants.spacing12),
            TextFormField(
              controller:         fields.operationIdCtrl,
              keyboardType:       TextInputType.text,
              textInputAction:    TextInputAction.next,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                hintText:   'Ej. 123456789',
                helperText: 'Opcional — mejora la verificación',
              ),
            ).animate().fadeIn(delay: 160.ms),
            const SizedBox(height: AppConstants.spacing24),
          ],

          // ── Notas ─────────────────────────────────────────────────
          const PaymentSectionLabel(
              label: 'Notas', icon: FontAwesomeIcons.comment),
          const SizedBox(height: AppConstants.spacing12),
          TextFormField(
            controller:      fields.notesCtrl,
            maxLines:        3,
            maxLength:       200,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              hintText: 'Información adicional (opcional)',
            ),
          ).animate().fadeIn(delay: 200.ms),

          const SizedBox(height: AppConstants.spacing32),

          // ── Enviar ────────────────────────────────────────────────
          PaymentSubmitButton(
            isSubmitting: state.isSubmitting,
            onSubmit:     callbacks.onSubmit,
          ).animate().fadeIn(delay: 250.ms),

          const SizedBox(height: AppConstants.spacing32),
        ],
      ),
    );
  }
}
