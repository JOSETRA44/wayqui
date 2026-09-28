import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../core/services/file_service.dart';
import '../../../domain/entities/loan_transaction_entity.dart';

/// Controladores y clave del formulario de registro de pago.
///
/// Se agrupan para que el árbol de widgets reciba un único objeto en lugar de
/// cinco parámetros sueltos. Su ciclo de vida pertenece a la pantalla, que es
/// quien llama a [dispose].
class PaymentFormFields {
  final GlobalKey<FormState>  formKey         = GlobalKey<FormState>();
  final TextEditingController amountCtrl      = TextEditingController();
  final TextEditingController operationIdCtrl = TextEditingController();
  final TextEditingController notesCtrl       = TextEditingController();

  PaymentFormFields();

  /// Monto tal como lo escribió el usuario, admitiendo coma decimal.
  double? get parsedAmount =>
      double.tryParse(amountCtrl.text.trim().replaceAll(',', '.'));

  void dispose() {
    amountCtrl.dispose();
    operationIdCtrl.dispose();
    notesCtrl.dispose();
  }
}

/// Estado inmutable del formulario: lo que cambia al tocar la pantalla.
///
/// Antes estos cinco valores viajaban como parámetros sueltos hasta el cuerpo
/// del formulario. Agrupados, añadir un dato nuevo no obliga a cambiar la firma
/// de todos los widgets intermedios.
@immutable
class RegisterPaymentFormState {
  final PaymentMethod     method;
  final XFile?            evidence;
  final OcrPaymentResult? ocrResult;
  final bool              isSubmitting;
  final bool              isProcessingImage;

  const RegisterPaymentFormState({
    this.method            = PaymentMethod.yape,
    this.evidence,
    this.ocrResult,
    this.isSubmitting      = false,
    this.isProcessingImage = false,
  });

  /// Copia parcial. No permite poner [evidence] u [ocrResult] a null: para eso
  /// existe [withoutEvidence], que evita el clásico bug del valor centinela.
  RegisterPaymentFormState copyWith({
    PaymentMethod?     method,
    XFile?             evidence,
    OcrPaymentResult?  ocrResult,
    bool?              isSubmitting,
    bool?              isProcessingImage,
  }) {
    return RegisterPaymentFormState(
      method:            method            ?? this.method,
      evidence:          evidence          ?? this.evidence,
      ocrResult:         ocrResult         ?? this.ocrResult,
      isSubmitting:      isSubmitting      ?? this.isSubmitting,
      isProcessingImage: isProcessingImage ?? this.isProcessingImage,
    );
  }

  /// Descarta el comprobante y su OCR.
  RegisterPaymentFormState withoutEvidence() => RegisterPaymentFormState(
        method:            method,
        isSubmitting:      isSubmitting,
        isProcessingImage: isProcessingImage,
      );
}

/// Acciones que el formulario delega en la pantalla.
@immutable
class PaymentFormCallbacks {
  final ValueChanged<PaymentMethod> onMethodChanged;
  final VoidCallback                onPickCamera;
  final VoidCallback                onPickGallery;
  final VoidCallback                onRemoveEvidence;
  final VoidCallback                onSubmit;

  const PaymentFormCallbacks({
    required this.onMethodChanged,
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onRemoveEvidence,
    required this.onSubmit,
  });
}
