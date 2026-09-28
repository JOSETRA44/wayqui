import 'package:flutter/material.dart';

import '../../core/extensions/wayqui_colors.dart';
import '../../features/loans/domain/entities/loan_entity.dart';

/// Color semántico de cada estado de préstamo.
///
/// Vive en `shared/` y no en `core/` porque depende de una entidad de dominio;
/// `core/` no debe conocer features.
extension LoanStatusColor on LoanStatus {
  /// Exhaustivo a propósito: sin comodín `_`, añadir un estado nuevo rompe la
  /// compilación aquí en vez de pintarse en rojo por descarte.
  Color color(WayquiColors colors) => switch (this) {
        LoanStatus.active        => colors.positive,
        LoanStatus.partiallyPaid => colors.pending,
        LoanStatus.paid          => colors.positive,
        LoanStatus.cancelled     => colors.negative,
        LoanStatus.disputed      => colors.negative,
      };
}
