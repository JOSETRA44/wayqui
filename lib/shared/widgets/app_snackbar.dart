import 'package:flutter/material.dart';

import '../../core/error/error_mapper.dart';

/// Atajos para el feedback efímero de la app.
///
/// Había quince llamadas sueltas a `ScaffoldMessenger` y tres helpers privados
/// `_showError` con firmas distintas: unos limpiaban la cola de snackbars y
/// otros no, unos prefijaban "Error: " y otros mostraban el `toString()` crudo
/// del error. El resultado era que el mismo fallo se leía distinto según la
/// pantalla. Aquí queda un único comportamiento.
extension AppSnackbar on BuildContext {
  /// Muestra el mensaje apto para el usuario y manda el detalle técnico a los
  /// logs, para no filtrar textos de Postgres/Storage a la interfaz.
  ///
  /// [error] acepta cualquier cosa: un `Failure`, una excepción de librería o
  /// un texto ya redactado.
  void showErrorSnack(
    Object error, {
    String? prefix,
    SnackBarAction? action,
    Duration? duration,
  }) {
    final String mensaje;
    if (error is String) {
      mensaje = error;
    } else {
      final failure = mapError(error);
      if (failure.debugDetail != null) {
        debugPrint('[Wayqui] ${failure.debugDetail}');
      }
      mensaje = failure.message;
    }

    _mostrar(
      prefix == null ? mensaje : '$prefix: $mensaje',
      background: Theme.of(this).colorScheme.error,
      action:     action,
      duration:   duration,
    );
  }

  /// Confirmación de que algo salió bien. Usa el fondo por defecto del tema.
  void showSuccessSnack(String message, {Duration? duration}) =>
      _mostrar(message, duration: duration);

  void _mostrar(
    String texto, {
    Color? background,
    SnackBarAction? action,
    Duration? duration,
  }) {
    // clearSnackBars evita que se encolen: si el usuario reintenta tres veces
    // seguidas queremos ver el último error, no esperar a los dos anteriores.
    ScaffoldMessenger.of(this)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content:         Text(texto),
        backgroundColor: background,
        action:          action,
        duration:        duration ?? const Duration(seconds: 4),
      ));
  }
}
