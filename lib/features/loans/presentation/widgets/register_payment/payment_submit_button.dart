import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';

/// Botón principal del formulario, con borde comic y spinner al enviar.
class PaymentSubmitButton extends StatelessWidget {
  final bool         isSubmitting;
  final VoidCallback onSubmit;

  const PaymentSubmitButton({
    super.key,
    required this.isSubmitting,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: isSubmitting ? null : onSubmit,
      icon: isSubmitting
          ? const SizedBox(
              width: 16, height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white),
            )
          : const FaIcon(FontAwesomeIcons.paperPlane, size: 14),
      label: Text(isSubmitting ? 'Registrando...' : 'Registrar pago'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.borderRadius),
          side: BorderSide(
              color: Theme.of(context).colorScheme.outline,
              width: AppConstants.borderWidth),
        ),
      ),
    );
  }
}
