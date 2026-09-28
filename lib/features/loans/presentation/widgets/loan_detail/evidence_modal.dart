import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';

/// Bottom sheet arrastrable que muestra el comprobante de pago.
///
/// La [url] es una URL firmada con caducidad, así que el widget no la cachea:
/// si expira, el `errorBuilder` avisa y basta con volver a abrir el visor.
class EvidenceModal extends StatelessWidget {
  final String url;

  const EvidenceModal({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (_, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppConstants.borderRadiusLarge)),
        ),
        child: Column(
          children: [
            const SizedBox(height: AppConstants.spacing8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outline.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppConstants.spacing16),
              child: Row(children: [
                FaIcon(FontAwesomeIcons.image,
                    size: 14, color: theme.colorScheme.primary),
                const SizedBox(width: AppConstants.spacing8),
                Text('Comprobante de pago',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                    )),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: scrollCtrl,
                padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.spacing16),
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  loadingBuilder: (_, child, progress) {
                    if (progress == null) return child;
                    return const Center(child: CircularProgressIndicator());
                  },
                  errorBuilder: (_, __, ___) => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(AppConstants.spacing32),
                      child: Text('No se pudo cargar la imagen'),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppConstants.spacing16),
          ],
        ),
      ),
    );
  }
}
