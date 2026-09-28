import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/file_service.dart';
import 'failure.dart';

/// Traduce cualquier error de las librerías a un [Failure] tipado.
///
/// Punto único de traducción. Antes esta lógica estaba repetida en cuatro
/// sitios, cada uno con su propio criterio y su propia redacción:
///
///   • `LoansRemoteDataSourceImpl._rpcErrorMessage`
///   • `LoansRemoteDataSourceImpl._storageErrorMessage`
///   • `AuthNotifier.parseError`
///   • `CreateLoanScreen._parseError`
///
/// Todas hacían `msg.contains('...')` sobre el texto en minúsculas, así que el
/// mismo error de Postgres podía clasificarse distinto según por dónde entrara.
Failure mapError(Object error) {
  // Ya está clasificado.
  if (error is Failure) return error;

  // Fallo local al preparar el archivo (sin espacio, imagen ilegible).
  if (error is FileServiceException) {
    return StorageFailure(error.message, debugDetail: '${error.cause}');
  }

  if (error is SocketException) {
    return NetworkFailure(debugDetail: error.message);
  }

  if (error is TimeoutException) {
    return TimeoutFailure(debugDetail: '${error.duration}');
  }

  if (error is AuthException) return _mapAuth(error);

  if (error is PostgrestException) return _mapPostgrest(error);
  if (error is StorageException)   return _mapStorage(error);

  if (error is FunctionException) {
    final delServidor = (error.details as Map?)?['error'] as String?;
    return UnknownFailure(
      message: delServidor
          ?? 'No se pudo completar la operación. Intenta de nuevo.',
      debugDetail: 'FunctionException status=${error.status}',
    );
  }

  return UnknownFailure(debugDetail: '$error');
}

// ── Postgres / PostgREST ────────────────────────────────────────────────────

Failure _mapPostgrest(PostgrestException e) {
  final codigo = e.code ?? '';
  final texto  = e.message.toLowerCase();
  final debug  = 'PostgrestException code=$codigo msg=${e.message}';

  if (codigo == 'PGRST301' || texto.contains('jwt')) {
    return AuthFailure(debugDetail: debug);
  }

  // 42501 = insufficient_privilege (RLS)
  if (codigo == '42501' || texto.contains('row-level security')) {
    return PermissionFailure(debugDetail: debug);
  }

  // 23505 = unique_violation
  if (codigo == '23505') {
    return ValidationFailure(
      'Este N° de operación ya fue registrado.', debugDetail: debug);
  }

  // 23514 = check_violation. Incluye el guard de la máquina de estados de
  // loan_transactions, cuyo mensaje ya viene redactado para el usuario.
  if (codigo == '23514') {
    return ValidationFailure(_limpiar(e.message), debugDetail: debug);
  }

  // 23502 = not_null_violation, 23503 = foreign_key_violation
  if (codigo == '23502' || codigo == '23503') {
    return ValidationFailure(
      'Faltan datos obligatorios para completar la operación.',
      debugDetail: debug);
  }

  // P0001 = RAISE EXCEPTION desde plpgsql: son nuestros propios mensajes de
  // negocio ("El monto supera el saldo pendiente"), ya escritos en español y
  // pensados para el usuario.
  if (codigo == 'P0001') {
    return ValidationFailure(_limpiar(e.message), debugDetail: debug);
  }

  return UnknownFailure(
      message: 'Error del servidor. Intenta de nuevo.', debugDetail: debug);
}

// ── Storage ─────────────────────────────────────────────────────────────────

Failure _mapStorage(StorageException e) {
  final estado = e.statusCode ?? '';
  final texto  = e.message.toLowerCase();
  final debug  = 'StorageException status=$estado msg=${e.message}';

  if (estado == '401' || texto.contains('jwt')) {
    return AuthFailure(debugDetail: debug);
  }

  // Nota: el mensaje al usuario NO menciona buckets ni políticas RLS. Eso es
  // trabajo del desarrollador y va en `debugDetail`, no en un snackbar.
  if (estado == '403' || texto.contains('policy')) {
    return const PermissionFailure(
      message: 'No se pudo guardar el comprobante en este préstamo. '
               'Solo el deudor puede registrar pagos.');
  }

  if (estado == '404') {
    return StorageFailure(
      'No se encontró el comprobante.', debugDetail: debug);
  }

  if (estado == '413' || texto.contains('too large')) {
    return StorageFailure(
      'El comprobante es demasiado grande.', debugDetail: debug);
  }

  if (texto.contains('mime') || texto.contains('not supported')) {
    return StorageFailure(
      'Ese formato de imagen no está permitido. Usa JPG o PNG.',
      debugDetail: debug);
  }

  return StorageFailure(
    'No se pudo subir el comprobante. Intenta de nuevo.', debugDetail: debug);
}

// ── Auth ────────────────────────────────────────────────────────────────────

Failure _mapAuth(AuthException e) {
  final texto = e.message.toLowerCase();
  final debug = 'AuthException status=${e.statusCode} msg=${e.message}';

  // AuthRetryableFetchException hereda de AuthException y llega aquí con el
  // mensaje de la capa de red, no con uno de GoTrue: es un fallo de conexión.
  if (texto.contains('socket') ||
      texto.contains('network') ||
      texto.contains('connection') ||
      texto.contains('failed host lookup')) {
    return NetworkFailure(debugDetail: debug);
  }

  return AuthFailure(message: _mensajeAuth(texto), debugDetail: debug);
}

String _mensajeAuth(String texto) {
  if (texto.contains('invalid login') || texto.contains('invalid credentials')) {
    return 'Correo o contraseña incorrectos.';
  }
  if (texto.contains('email not confirmed')) {
    return 'Confirma tu correo antes de iniciar sesión.';
  }
  if (texto.contains('already registered') || texto.contains('already exists')) {
    return 'Ese correo ya está registrado.';
  }
  if (texto.contains('rate limit') || texto.contains('too many')) {
    return 'Demasiados intentos. Espera un momento e intenta de nuevo.';
  }
  if (texto.contains('token') && texto.contains('expired')) {
    return 'El código expiró. Solicita uno nuevo.';
  }
  // Supabase responde esto cuando el body de signUp/signIn llega sin email o
  // sin password: lo intenta como sesión anónima y ese proveedor está apagado.
  // Para el usuario el problema real es que dejó campos en blanco.
  if (texto.contains('anonymous')) {
    return 'Completa todos los campos del registro antes de continuar.';
  }
  if (texto.contains('weak password') || texto.contains('should be at least')) {
    return 'La contraseña es muy débil. Usa al menos 8 caracteres.';
  }
  if (texto.contains('user not found')) {
    return 'No existe una cuenta con ese email';
  }
  return 'No se pudo completar la autenticación. Intenta de nuevo.';
}

// ── Utilidades ──────────────────────────────────────────────────────────────

/// Quita el ruido que Postgres añade alrededor de un RAISE EXCEPTION.
String _limpiar(String mensaje) {
  var limpio = mensaje.split('\n').first.trim();
  for (final prefijo in const ['ERROR:', 'FEHLER:']) {
    if (limpio.startsWith(prefijo)) {
      limpio = limpio.substring(prefijo.length).trim();
    }
  }
  return limpio.isEmpty ? 'No se pudo completar la operación.' : limpio;
}
