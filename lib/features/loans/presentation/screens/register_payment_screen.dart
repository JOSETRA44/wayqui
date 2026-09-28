import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/extensions/wayqui_colors.dart';
import '../../../../core/services/file_service.dart';
import '../../domain/entities/loan_entity.dart';
import '../../domain/entities/loan_transaction_entity.dart';
import '../../domain/usecases/submit_payment_usecase.dart';
import '../providers/loans_providers.dart';
import '../widgets/register_payment/loan_load_error_body.dart';
import '../widgets/register_payment/payment_form_body.dart';
import '../widgets/register_payment/payment_form_model.dart';

/// Caso de uso del envío de pago, con el repositorio inyectado.
///
/// Sigue el mismo patrón que los demás casos de uso del feature: un `Provider`
/// privado que resuelve la dependencia; la pantalla nunca toca el repositorio.
final _submitPaymentUseCaseProvider = Provider(
  (ref) => SubmitPaymentUseCase(ref.watch(loansRepositoryProvider)),
  name: 'submitPaymentUseCase',
);

/// Pantalla de registro de un pago: método, monto, comprobante y notas.
class RegisterPaymentScreen extends ConsumerStatefulWidget {
  final String loanId;
  const RegisterPaymentScreen({super.key, required this.loanId});

  @override
  ConsumerState<RegisterPaymentScreen> createState() =>
      _RegisterPaymentScreenState();
}

class _RegisterPaymentScreenState
    extends ConsumerState<RegisterPaymentScreen> {
  final _fields = PaymentFormFields();
  var _state    = const RegisterPaymentFormState();

  @override
  void dispose() {
    _fields.dispose();
    FileService.disposeOcr(); // libera el modelo de ML Kit — fire and forget
    super.dispose();
  }

  // ── Comprobante ──────────────────────────────────────────────────────────

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();

    // El propio picker reescala en código nativo, así que el bitmap completo de
    // una foto de 12 MP nunca llega a Dart. Antes se pedía `imageQuality: 100`
    // sin cota de tamaño y la imagen entera se cargaba en memoria antes de
    // comprimirla, lo que en gama media provocaba ANR u OOM.
    final XFile? picked;
    try {
      picked = await picker.pickImage(
        source:       source,
        maxWidth:     2560,
        maxHeight:    2560,
        imageQuality: 90,
      );
    } catch (e) {
      // Permiso denegado, cámara no disponible, etc.
      debugPrint('[RegisterPayment] pickImage falló: $e');
      if (!mounted) return;
      _showImageError('No se pudo abrir ${source == ImageSource.camera
          ? 'la cámara'
          : 'la galería'}. Revisa los permisos de la app.');
      return;
    }
    if (picked == null) return; // el usuario canceló

    setState(() => _state = _state.copyWith(isProcessingImage: true));
    try {
      final compressed = await FileService.compressForUpload(picked);
      final ocr        = await FileService.extractPaymentInfo(compressed);
      if (!mounted) return;
      setState(() {
        _state = _state.copyWith(evidence: compressed, ocrResult: ocr);
        // Solo se rellenan los campos que el usuario aún no ha escrito.
        if (ocr.amount != null && _fields.amountCtrl.text.isEmpty) {
          _fields.amountCtrl.text = ocr.amount!.toStringAsFixed(2);
        }
        if (ocr.operationId != null && _fields.operationIdCtrl.text.isEmpty) {
          _fields.operationIdCtrl.text = ocr.operationId!;
        }
      });
    } on FileServiceException catch (e) {
      // Fallo local identificable (sin espacio, archivo ilegible).
      debugPrint('[RegisterPayment] compresión falló: ${e.message} (${e.cause})');
      if (!mounted) return;
      _showImageError(e.message);
    } catch (e, st) {
      // Sin este catch la excepción escapaba como error asíncrono no capturado:
      // el spinner desaparecía, no aparecía imagen y el usuario no veía ningún
      // mensaje. Era indistinguible de "la app simplemente no sube la foto".
      debugPrint('[RegisterPayment] compresión falló: $e');
      debugPrintStack(stackTrace: st);
      if (!mounted) return;
      _showImageError(
          'No se pudo procesar la imagen. Prueba con otra foto o reduce su tamaño.');
    } finally {
      if (mounted) {
        setState(() => _state = _state.copyWith(isProcessingImage: false));
      }
    }
  }

  void _showImageError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content:         Text(message),
      backgroundColor: Theme.of(context).colorScheme.error,
      behavior:        SnackBarBehavior.floating,
    ));
  }

  void _removeEvidence() {
    setState(() => _state = _state.withoutEvidence());
  }

  // ── Envío ────────────────────────────────────────────────────────────────

  /// Lanza el caso de uso y reacciona: refrescar providers, cerrar y avisar.
  ///
  /// Toda la orquestación (respaldo local → subida → RPC → limpieza, con la
  /// reversión de la subida si el RPC falla) vive en [SubmitPaymentUseCase].
  Future<void> _submit(LoanEntity loan) async {
    if (!(_fields.formKey.currentState?.validate() ?? false)) return;
    if (_state.isSubmitting) return;

    final amount = _fields.parsedAmount;
    if (amount == null) return; // el validador ya lo garantiza

    HapticFeedback.mediumImpact();
    setState(() => _state = _state.copyWith(isSubmitting: true));

    try {
      await ref.read(_submitPaymentUseCaseProvider)(SubmitPaymentParams(
        loanId:      loan.id,
        amount:      amount,
        method:      _state.method,
        notes:       _fields.notesCtrl.text,
        operationId: _fields.operationIdCtrl.text,
        evidence:    _state.evidence,
        ocrResult:   _state.ocrResult,
      ));

      ref.invalidate(loanDetailProvider(widget.loanId));
      ref.invalidate(loansProvider);
      ref.invalidate(userSummaryProvider);

      if (!mounted) return;

      // El messenger se captura antes del pop: después el contexto ya no
      // pertenece a esta ruta.
      final messenger = ScaffoldMessenger.of(context);
      final colors    = Theme.of(context).extension<WayquiColors>()!;
      context.pop();
      messenger.showSnackBar(SnackBar(
        content:         const Text('Pago registrado. Tu evidencia está segura.'),
        backgroundColor: colors.positive,
        behavior:        SnackBarBehavior.floating,
      ));
    } catch (e, st) {
      // Se registra SIEMPRE, antes del check de `mounted`, para que un fallo
      // silencioso siga siendo visible en los logs.
      final failure = mapError(e);
      debugPrint('[RegisterPayment] ERROR: $e | ${failure.debugDetail ?? ''}');
      debugPrint('[RegisterPayment] STACK: $st');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:         Text(failure.message),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior:        SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) {
        setState(() => _state = _state.copyWith(isSubmitting: false));
      }
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme       = Theme.of(context);
    final detailAsync = ref.watch(loanDetailProvider(widget.loanId));

    return Scaffold(
      appBar: AppBar(
        title: Text('Registrar pago', style: theme.textTheme.headlineSmall),
        leading: IconButton(
          icon: const FaIcon(FontAwesomeIcons.arrowLeft, size: 18),
          onPressed: _state.isSubmitting
              ? null
              : () => context.canPop() ? context.pop() : context.go('/home'),
        ),
      ),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:   (e, _) => LoanLoadErrorBody(message: e.toString()),
        data:    (data) {
          final loan = LoanEntity.fromJson(
              Map<String, dynamic>.from(data['loan'] as Map? ?? data));
          return PaymentFormBody(
            loan:      loan,
            fields:    _fields,
            state:     _state,
            callbacks: PaymentFormCallbacks(
              onMethodChanged:  _onMethodChanged,
              onPickCamera:     () => _pickImage(ImageSource.camera),
              onPickGallery:    () => _pickImage(ImageSource.gallery),
              onRemoveEvidence: _removeEvidence,
              onSubmit:         () => _submit(loan),
            ),
          );
        },
      ),
    );
  }

  void _onMethodChanged(PaymentMethod method) {
    setState(() => _state = _state.copyWith(method: method));
  }
}
