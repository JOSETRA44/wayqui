import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../../core/constants/app_constants.dart';
import 'evidence_pick_button.dart';

/// Par de botones "Cámara" / "Galería" para adjuntar el comprobante.
class EvidencePickRow extends StatelessWidget {
  final VoidCallback onCamera;
  final VoidCallback onGallery;

  const EvidencePickRow({
    super.key,
    required this.onCamera,
    required this.onGallery,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: EvidencePickButton(
            icon:  FontAwesomeIcons.camera,
            label: 'Cámara',
            color: theme.colorScheme.primary,
            onTap: onCamera,
          ),
        ),
        const SizedBox(width: AppConstants.spacing12),
        Expanded(
          child: EvidencePickButton(
            icon:  FontAwesomeIcons.images,
            label: 'Galería',
            color: theme.colorScheme.primary,
            onTap: onGallery,
          ),
        ),
      ],
    );
  }
}
