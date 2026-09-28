import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/constants/app_constants.dart';

/// Diálogo con campo de texto para pedir un motivo (rechazo o disputa).
///
/// Devuelve el motivo escrito —cadena vacía si no se escribió nada— o `null`
/// si se canceló. Esa distinción es la que usa quien llama para no disparar
/// la acción cuando el usuario se echa atrás.
class ReasonDialog extends StatefulWidget {
  final String title;
  final String hint;

  const ReasonDialog({
    super.key,
    required this.title,
    required this.hint,
  });

  @override
  State<ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<ReasonDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        side: BorderSide(
            color: theme.colorScheme.outline,
            width: AppConstants.borderWidth),
      ),
      title: Text(widget.title, style: theme.textTheme.titleMedium),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.hint, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppConstants.spacing12),
          TextField(
            controller: _ctrl,
            maxLines: 3,
            maxLength: 200,
            decoration: const InputDecoration(
              hintText: 'Motivo (opcional)',
              border: OutlineInputBorder(),
              counterText: '',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(elevation: AppConstants.elevation),
          onPressed: () {
            HapticFeedback.mediumImpact();
            Navigator.pop(context, _ctrl.text.trim());
          },
          child: const Text('Confirmar'),
        ),
      ],
    );
  }
}
