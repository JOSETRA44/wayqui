import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/loan_entity.dart';
import '../../domain/entities/loan_transaction_entity.dart';
import '../../domain/entities/user_search_result.dart';

abstract class LoansRemoteDataSource {
  Future<List<LoanEntity>> getLoansAsCreditor(String userId);
  Future<List<LoanEntity>> getLoansAsDebtor(String userId);
  Future<LoanEntity>       getLoanById(String loanId);
  Future<LoanEntity>       createLoan(Map<String, dynamic> data);
  Future<List<LoanTransactionEntity>> getTransactions(String loanId);
  Future<Map<String, dynamic>>        registerPayment(Map<String, dynamic> params);
  Future<String>                      uploadPaymentEvidence(String loanId, String localFilePath);
  Future<String>                      getEvidenceUrl(String storagePath);
  Future<void>                        deletePaymentEvidence(String storagePath);
  Future<UserSearchResult>            searchUserByPhone(String phone);
  Future<void>                        confirmTransaction(String transactionId);
  Future<void>                        disputeTransaction(String transactionId, {String? reason});
  Future<void>                        rejectTransaction(String transactionId, {String? reason});
  Future<Map<String, dynamic>>        getUserSummary();
  Future<Map<String, dynamic>>        getLoanWithTransactions(String loanId);
  Future<void>                        requestPayment(String loanId);
  Future<void>                        sendEmailReminder(String loanId);
}

class LoansRemoteDataSourceImpl implements LoansRemoteDataSource {
  final SupabaseClient _client;
  const LoansRemoteDataSourceImpl(this._client);

  static final _uuid = const Uuid();

  /// Intentos totales de subida (1 inicial + 2 reintentos).
  static const int _maxUploadAttempts = 3;

  @override
  Future<List<LoanEntity>> getLoansAsCreditor(String userId) async {
    final rows = await _client
        .from('loans')
        .select()
        .eq('creditor_id', userId)
        .inFilter('status', ['active', 'partially_paid', 'paid'])
        .order('created_at', ascending: false);
    return rows.map(LoanEntity.fromJson).toList();
  }

  @override
  Future<List<LoanEntity>> getLoansAsDebtor(String userId) async {
    final rows = await _client
        .from('loans')
        .select()
        .eq('debtor_id', userId)
        .inFilter('status', ['active', 'partially_paid', 'paid'])
        .order('created_at', ascending: false);
    return rows.map(LoanEntity.fromJson).toList();
  }

  @override
  Future<LoanEntity> getLoanById(String loanId) async {
    final row = await _client
        .from('loans')
        .select()
        .eq('id', loanId)
        .single();
    return LoanEntity.fromJson(row);
  }

  @override
  Future<LoanEntity> createLoan(Map<String, dynamic> data) async {
    final row = await _client
        .from('loans')
        .insert(data)
        .select()
        .single();
    return LoanEntity.fromJson(row);
  }

  @override
  Future<List<LoanTransactionEntity>> getTransactions(String loanId) async {
    final rows = await _client
        .from('loan_transactions')
        .select()
        .eq('loan_id', loanId)
        .order('created_at', ascending: false);
    return rows.map(LoanTransactionEntity.fromJson).toList();
  }

  /// Calls the `register_payment` SECURITY DEFINER RPC.
  /// [params] keys match the RPC parameter names (p_loan_id, p_amount, etc.).
  @override
  Future<Map<String, dynamic>> registerPayment(
      Map<String, dynamic> params) async {
    debugPrint('[RPC] register_payment → params: $params');
    try {
      final r = await _client
          .rpc('register_payment', params: params)
          .timeout(const Duration(seconds: 20));
      debugPrint('[RPC] register_payment ← success: $r');
      return Map<String, dynamic>.from(r as Map);
    } catch (e) {
      final failure = mapError(e);
      debugPrint('[RPC] register_payment <- ${failure.runtimeType}: '
          '${failure.debugDetail ?? failure.message}');
      throw failure;
    }
  }

  /// Sube los bytes de [localFilePath] al bucket `payment_proofs`.
  ///
  /// Ruta: `{loanId}/{uuid}.jpg` — el primer segmento debe ser el id del
  /// préstamo porque la política RLS de Storage compara
  /// `storage.foldername(name)[1]` contra `loans.id`.
  ///
  /// Reintenta ante fallos **transitorios** de red con backoff exponencial.
  /// No reintenta ante errores de permisos o de validación: esos no mejoran
  /// repitiendo y sólo harían esperar al usuario 3 veces más.
  @override
  Future<String> uploadPaymentEvidence(
      String loanId, String localFilePath) async {
    final bytes = await File(localFilePath).readAsBytes();

    Object? ultimoFallo;
    for (var intento = 1; intento <= _maxUploadAttempts; intento++) {
      // Ruta nueva en cada intento: si un intento anterior llegó a escribir el
      // objeto antes de que se cortara la conexión, `upsert: false` haría
      // fallar el reintento con "already exists".
      final storagePath = '$loanId/${_uuid.v4()}.jpg';
      debugPrint('[Storage] intento $intento/$_maxUploadAttempts — '
          'subiendo ${bytes.length} bytes -> payment_proofs/$storagePath');

      try {
        await _client.storage
            .from('payment_proofs')
            .uploadBinary(
              storagePath,
              bytes,
              fileOptions:
                  const FileOptions(contentType: 'image/jpeg', upsert: false),
            )
            .timeout(const Duration(seconds: 30));
        debugPrint('[Storage] subida OK -> $storagePath');
        return storagePath;
      } on StorageException catch (e) {
        debugPrint('[Storage] StorageException '
            'statusCode=${e.statusCode} msg=${e.message} error=${e.error}');
        // 4xx (permisos, mime, tamaño) es determinista: abortar de inmediato.
        if (!_esTransitorio(e)) throw mapError(e);
        ultimoFallo = e;
      } on TimeoutException catch (e) {
        debugPrint('[Storage] timeout en el intento $intento (>30s)');
        ultimoFallo = e;
      } on SocketException catch (e) {
        // Sin conectividad. En un APK de release sin el permiso INTERNET
        // declarado en el manifest `main/`, todos los intentos fallan aquí.
        debugPrint('[Storage] sin red en el intento $intento: ${e.message}');
        ultimoFallo = e;
      }

      if (intento < _maxUploadAttempts) {
        final espera = Duration(milliseconds: 500 * (1 << (intento - 1)));
        debugPrint('[Storage] reintentando en ${espera.inMilliseconds} ms');
        await Future<void>.delayed(espera);
      }
    }

    debugPrint('[Storage] agotados los $_maxUploadAttempts intentos: $ultimoFallo');
    throw StorageFailure(
      'No se pudo subir el comprobante tras $_maxUploadAttempts intentos. '
      'Revisa tu conexión e intenta de nuevo.',
      debugDetail: '$ultimoFallo',
    );
  }

  /// Borra un comprobante. Usado para revertir una subida cuyo RPC posterior
  /// falló; nunca debe tumbar el flujo de error que la invocó.
  @override
  Future<void> deletePaymentEvidence(String storagePath) async {
    try {
      await _client.storage.from('payment_proofs').remove([storagePath]);
      debugPrint('[Storage] rollback: borrado $storagePath');
    } catch (e) {
      debugPrint('[Storage] rollback falló para $storagePath: $e');
    }
  }

  /// Un fallo de Storage merece reintento sólo si es de servidor o de red.
  static bool _esTransitorio(StorageException e) {
    final code = int.tryParse(e.statusCode ?? '');
    if (code == null) return true;      // sin código: probablemente red
    if (code == 429) return true;       // rate limit
    return code >= 500;                 // 5xx
  }

  @override
  Future<String> getEvidenceUrl(String storagePath) =>
      _client.storage
          .from('payment_proofs')
          .createSignedUrl(storagePath, 3600);

  @override
  Future<UserSearchResult> searchUserByPhone(String phone) async {
    final result =
        await _client.rpc('search_user_by_phone', params: {'p_phone': phone});
    return UserSearchResult.fromJson(Map<String, dynamic>.from(result as Map));
  }

  @override
  Future<void> confirmTransaction(String transactionId) =>
      _client.rpc('confirm_transaction',
          params: {'p_transaction_id': transactionId});

  @override
  Future<void> disputeTransaction(String transactionId,
          {String? reason}) =>
      _client.rpc('dispute_transaction', params: {
        'p_transaction_id': transactionId,
        if (reason != null) 'p_reason': reason,
      });

  @override
  Future<void> rejectTransaction(String transactionId,
          {String? reason}) =>
      _client.rpc('reject_transaction', params: {
        'p_transaction_id': transactionId,
        if (reason != null) 'p_reason': reason,
      });

  @override
  Future<Map<String, dynamic>> getUserSummary() async {
    final r = await _client.rpc('get_user_summary');
    return Map<String, dynamic>.from(r as Map);
  }

  @override
  Future<Map<String, dynamic>> getLoanWithTransactions(String loanId) async {
    final r = await _client.rpc('get_loan_with_transactions',
        params: {'p_loan_id': loanId});
    return Map<String, dynamic>.from(r as Map);
  }

  @override
  Future<void> requestPayment(String loanId) =>
      _client.rpc('request_payment', params: {'p_loan_id': loanId});

  @override
  Future<void> sendEmailReminder(String loanId) async {
    debugPrint('[EdgeFn] send-reminder → loan_id: $loanId');
    try {
      final r = await _client.functions
          .invoke('send-reminder', body: {'loan_id': loanId})
          .timeout(const Duration(seconds: 15));
      debugPrint('[EdgeFn] send-reminder ← status: ${r.status} data: ${r.data}');
      // functions.invoke() throws FunctionException on non-2xx, but guard anyway
      if (r.status >= 400) {
        final msg = (r.data as Map?)?['error'] as String?
            ?? 'Error del servidor (${r.status})';
        throw Exception(msg);
      }
    } on TimeoutException {
      debugPrint('[EdgeFn] send-reminder ← TIMEOUT (>15s)');
      throw Exception('El servidor tardó demasiado. Intenta de nuevo.');
    } on FunctionException catch (e) {
      // Extract server-side error message from the response body when available.
      final serverMsg = (e.details as Map?)?['error'] as String?;
      debugPrint('[EdgeFn] send-reminder ← FunctionException '
          'status=${e.status} serverMsg=$serverMsg reason=${e.reasonPhrase}');
      throw Exception(
          serverMsg ?? e.reasonPhrase ?? 'Error al enviar el recordatorio');
    } catch (e, st) {
      debugPrint('[EdgeFn] send-reminder ← ERROR: $e\n$st');
      rethrow;
    }
  }
}
