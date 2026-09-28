import 'dart:io';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../core/constants/app_constants.dart';
import '../../../../../core/extensions/wayqui_colors.dart';
import '../../../../../core/services/file_service.dart';
import '../../../../../core/utils/currency_formatter.dart';

/// Miniatura del comprobante ya comprimido, con lo que el OCR pudo leer y el
/// botón para descartarlo.
class EvidencePreview extends StatelessWidget {
  final XFile             image;
  final OcrPaymentResult? ocr;
  final VoidCallback      onRemove;

  const EvidencePreview({
    super.key,
    required this.image,
    required this.ocr,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final colors = theme.extension<WayquiColors>()!;
    return Container(
      padding: const EdgeInsets.all(AppConstants.spacing12),
      decoration: BoxDecoration(
        color:        colors.positive.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        border: Border.all(
          color: colors.positive.withValues(alpha: 0.4),
          width: AppConstants.borderWidthList,
        ),
      ),
      child: Row(
        children: [
          // Miniatura
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              File(image.path),
              width: 64, height: 64,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: AppConstants.spacing12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    FaIcon(FontAwesomeIcons.circleCheck,
                        size: 12, color: colors.positive),
                    const SizedBox(width: 6),
                    Text('Comprobante listo',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.positive,
                        )),
                  ],
                ),
                const SizedBox(height: 4),
                if (ocr?.success == true)
                  Text(
                    'OCR: ${ocr!.amount != null ? CurrencyFormatter.format(ocr!.amount!) : "?"}'
                    '${ocr!.operationId != null ? ' · Op ${ocr!.operationId}' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.6),
                    ),
                  )
                else
                  Text('Imagen comprimida y lista para subir',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.5),
                      )),
              ],
            ),
          ),
          // Descartar
          IconButton(
            icon: const FaIcon(FontAwesomeIcons.xmark, size: 14),
            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            onPressed: onRemove,
            tooltip: 'Eliminar comprobante',
          ),
        ],
      ),
    );
  }
}
