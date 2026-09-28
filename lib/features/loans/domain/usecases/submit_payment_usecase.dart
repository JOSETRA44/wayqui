import 'package:image_picker/image_picker.dart';

import '../../../../core/services/file_service.dart';
import '../entities/loan_transaction_entity.dart';
import '../repositories/loans_repository.dart';

/// Datos que la pantalla recoge del formulario de registro de pago.
///
/// El monto llega ya parseado (el validador del formulario garantiza que es un
/// número válido y menor o igual al saldo). Las notas y el N° de operación
/// llegan tal cual los escribió el usuario: normalizarlos es trabajo del caso
/// de uso, no de la pantalla.
class SubmitPaymentParams {
  final String loanId;
  final double amount;
  final PaymentMethod method;

  /// Texto crudo del campo de notas. Se recorta; si queda vacío se envía null.
  final String? notes;

  /// Texto crudo del N° de operación. Se recorta; si queda vacío se envía null.
  final String? operationId;

  /// Comprobante ya comprimido por [FileService.compressForUpload].
  /// Null cuando el usuario no adjuntó imagen (permitido en pagos en efectivo).
  final XFile? evidence;

  /// Resultado del OCR sobre [evidence], si lo hubo.
  final OcrPaymentResult? ocrResult;

  const SubmitPaymentParams({
    required this.loanId,
    required this.amount,
    required this.method,
    this.notes,
    this.operationId,
    this.evidence,
    this.ocrResult,
  });
}

/// Orquesta el registro de un pago: respaldo local → subida del comprobante →
/// RPC `register_payment` → limpieza del respaldo.
///
/// Antes esta secuencia vivía dentro del `ConsumerState` de la pantalla, que
/// además leía el repositorio directamente saltándose el dominio. Aquí queda
/// aislada, testeable y con el orden de las operaciones de red explícito.
class SubmitPaymentUseCase {
  final LoansRepository _repo;
  const SubmitPaymentUseCase(this._repo);

  /// Devuelve el ID de la transacción creada.
  ///
  /// Propaga el error tal cual: la traducción a mensaje de usuario la hace
  /// `mapError` en la capa de presentación.
  Future<String> call(SubmitPaymentParams p) async {
    final evidence   = p.evidence;
    final backupName = 'pending_${p.loanId}';

    // 1. Respaldo local ANTES de cualquier operación de red. Si la subida o el
    //    RPC fallan, el comprobante sigue en el dispositivo.
    if (evidence != null) {
      await FileService.saveLocalCopy(evidence, backupName);
    }

    // 2. Subida del comprobante a Supabase Storage.
    String? storagePath;
    if (evidence != null) {
      storagePath = await _repo.uploadPaymentEvidence(
        loanId:        p.loanId,
        localFilePath: evidence.path,
      );
    }

    // 3. Metadatos extraídos por OCR (solo si el reconocimiento tuvo éxito).
    final metadata = _ocrMetadata(p.ocrResult);

    // 4. Registro del pago vía RPC.
    //
    //    Si el RPC falla el comprobante ya está en Storage. Sin esta reversión
    //    el archivo quedaba huérfano: ocupando espacio, sin transacción que lo
    //    referenciara y sin forma de que el usuario lo borrara.
    final String transactionId;
    try {
      transactionId = await _repo.registerPayment(
        loanId:          p.loanId,
        amount:          p.amount,
        paymentMethod:   p.method,
        notes:           _limpiar(p.notes),
        operationId:     _limpiar(p.operationId),
        evidencePath:    storagePath,
        paymentMetadata: metadata,
      );
    } catch (_) {
      if (storagePath != null) {
        await _repo.deletePaymentEvidence(storagePath);
      }
      rethrow;
    }

    // 5. Limpieza del respaldo local: solo cuando todo salió bien.
    if (evidence != null) {
      await FileService.deleteLocalCopy(backupName);
    }

    return transactionId;
  }

  /// Construye el JSONB `payment_metadata` a partir del OCR.
  Map<String, dynamic>? _ocrMetadata(OcrPaymentResult? ocr) {
    if (ocr == null || !ocr.success) return null;
    return {
      if (ocr.amount      != null) 'ocr_amount':       ocr.amount,
      if (ocr.operationId != null) 'ocr_operation_id': ocr.operationId,
    };
  }

  /// Recorta el texto y convierte la cadena vacía en null.
  String? _limpiar(String? valor) {
    final limpio = valor?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }
}
