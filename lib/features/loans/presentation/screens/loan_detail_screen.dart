import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/router/app_router.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../domain/entities/loan_entity.dart';
import '../providers/loans_providers.dart';
import '../widgets/loan_detail/loan_detail_body.dart';
import '../widgets/loan_detail/loan_detail_error_view.dart';

/// Pantalla de detalle de un préstamo.
///
/// Solo compone: el cuerpo vive en [LoanDetailBody] y las acciones en
/// `LoanDetailActions`.
class LoanDetailScreen extends ConsumerWidget {
  final String loanId;

  const LoanDetailScreen({super.key, required this.loanId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final detailAsync = ref.watch(loanDetailProvider(loanId));

    return Scaffold(
      appBar: AppBar(
        title:
            Text('Detalle del Préstamo', style: theme.textTheme.headlineSmall),
        leading: IconButton(
          icon: const FaIcon(FontAwesomeIcons.arrowLeft, size: 18),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        actions: [
          IconButton(
            icon: const FaIcon(FontAwesomeIcons.arrowsRotate, size: 16),
            tooltip: 'Actualizar',
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.invalidate(loanDetailProvider(loanId));
            },
          ),
          const SizedBox(width: AppConstants.spacing8),
        ],
      ),
      floatingActionButton: _buildFab(context, ref, detailAsync),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        // mapError garantiza texto en español y sin jerga técnica aunque el
        // error llegue crudo desde Postgrest/Storage.
        error: (e, _) => LoanDetailErrorView(message: mapError(e).message),
        data: (data) => LoanDetailBody(data: data, loanId: loanId),
      ),
    );
  }

  /// El botón de registrar pago solo tiene sentido para el deudor y mientras
  /// el préstamo siga activo, así que se decide con los datos ya cargados.
  Widget? _buildFab(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<Map<String, dynamic>> detailAsync,
  ) {
    if (detailAsync case AsyncData(value: final data)) {
      final uid = ref.watch(authProvider).value?.id;
      final loan = LoanEntity.fromJson(
          Map<String, dynamic>.from(data['loan'] as Map? ?? data));

      if (uid != null && loan.debtorId == uid && loan.isActive) {
        return FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => context.push(AppRoutes.registerPaymentPath(loanId)),
          icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
          label: const Text('Registrar pago'),
        );
      }
    }
    return null;
  }
}
