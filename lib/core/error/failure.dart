/// Jerarquía de fallos de la aplicación.
///
/// Antes cada capa envolvía los errores en `Exception('<texto en español>')` y
/// la UI los desenvolvía con `e.toString().replaceAll('Exception: ', '')`. Eso
/// tenía tres problemas:
///
///   1. El tipo del error se perdía en cuanto salía del datasource, así que
///      nadie más arriba podía decidir nada en función de la causa.
///   2. El `replaceAll` estaba en unas pantallas y en otras no, de modo que el
///      mismo fallo se veía como "Sin conexión" o como
///      "Exception: Sin conexión" según dónde ocurriera.
///   3. Mensajes de desarrollador acababan delante del usuario final
///      ("Crea el bucket payment_proofs en Supabase Storage").
///
/// Un [Failure] separa esas dos audiencias: [message] es lo que se le enseña a
/// la persona; [debugDetail] es lo que se registra para diagnosticar.
sealed class Failure implements Exception {
  /// Texto apto para mostrar al usuario, en español y sin jerga técnica.
  final String message;

  /// Contexto técnico para logs. Nunca debe llegar a la interfaz.
  final String? debugDetail;

  const Failure({required this.message, this.debugDetail});

  /// Devuelve SOLO el mensaje para el usuario.
  ///
  /// Varias pantallas muestran `e.toString()` directamente en un snackbar, asi
  /// que incluir aqui el detalle tecnico lo filtraria a la interfaz. El
  /// `debugDetail` se registra aparte con debugPrint en la capa de datos.
  @override
  String toString() => message;
}

/// Sin conectividad, DNS caído o petición cortada a mitad.
///
/// Es la que conviene reintentar.
class NetworkFailure extends Failure {
  const NetworkFailure({
    super.message = 'Sin conexión. Revisa tu internet e intenta de nuevo.',
    super.debugDetail,
  });
}

/// El servidor tardó más de lo aceptable.
class TimeoutFailure extends Failure {
  const TimeoutFailure({
    super.message = 'El servidor tardó demasiado. Intenta de nuevo.',
    super.debugDetail,
  });
}

/// La sesión caducó o el token ya no es válido: hay que volver a entrar.
class AuthFailure extends Failure {
  const AuthFailure({
    super.message = 'Sesión expirada. Vuelve a iniciar sesión.',
    super.debugDetail,
  });
}

/// RLS o una comprobación de la RPC rechazaron la operación.
class PermissionFailure extends Failure {
  const PermissionFailure({
    super.message = 'No tienes permiso para esta acción.',
    super.debugDetail,
  });
}

/// Los datos enviados no cumplen una regla de negocio: monto superior al
/// saldo, préstamo inactivo, número de operación repetido…
///
/// Casi siempre lleva un mensaje específico venido del servidor, porque es
/// justo el que le sirve al usuario para corregir lo que hizo.
class ValidationFailure extends Failure {
  const ValidationFailure(String message, {super.debugDetail})
      : super(message: message);
}

/// Fallo al preparar o subir el comprobante.
class StorageFailure extends Failure {
  const StorageFailure(String message, {super.debugDetail})
      : super(message: message);
}

/// Cualquier otra cosa. Mensaje genérico deliberado: si un error llega aquí es
/// que no lo hemos clasificado, y enseñar el `toString()` crudo del servidor no
/// ayuda a nadie.
class UnknownFailure extends Failure {
  const UnknownFailure({
    super.message = 'Algo salió mal. Intenta de nuevo.',
    super.debugDetail,
  });
}
