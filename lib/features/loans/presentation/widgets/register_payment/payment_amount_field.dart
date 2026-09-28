import 'package:flutter/material.dart';

import '../../../../../core/utils/currency_formatter.dart';
import '../../../domain/entities/loan_entity.dart';

/// Campo del monto a pagar, validado contra el saldo pendiente del préstamo.
class PaymentAmountField extends StatelessWidget {
  final LoanEntity            loan;
  final TextEditingController controller;

  const PaymentAmountField({
    super.key,
    required this.loan,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final saldo = CurrencyFormatter.format(loan.remainingAmount);
    return TextFormField(
      controller:      controller,
      keyboardType:    const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        hintText:   saldo,
        helperText: 'Saldo pendiente: $saldo',
        prefixText: 'S/ ',
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) {
          return 'Ingresa el monto';
        }
        // Se admite coma decimal: en Perú el teclado numérico la ofrece.
        final parsed = double.tryParse(v.trim().replaceAll(',', '.'));
        if (parsed == null || parsed <= 0) {
          return 'Monto inválido';
        }
        // Tolerancia de 0.001 por el redondeo de NUMERIC(12,2).
        if (parsed > loan.remainingAmount + 0.001) {
          return 'No puede superar el saldo pendiente ($saldo)';
        }
        return null;
      },
    );
  }
}
