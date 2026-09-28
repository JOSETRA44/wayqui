// RLS Penetration Test — Wayqui
//
// Verifica que las políticas de Row Level Security en Supabase impidan que:
//   1. Un usuario B lea los préstamos de usuario A.
//   2. Un usuario B inserte transacciones en préstamos ajenos.
//   3. Un usuario B lea transacciones de préstamos ajenos.
//
// CÓMO EJECUTAR:
//   dart test test/security/rls_penetration_test.dart --reporter expanded
//
// Requiere las variables de entorno en `.env`:
//   SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY

import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

// ─── Helper mínimo para llamadas directas a la API REST de Supabase ──────────

class _SupaRest {
  final String url;
  final String key;
  final String? jwt; // JWT del usuario autenticado (nulo → service role)

  const _SupaRest({required this.url, required this.key, this.jwt});

  Map<String, String> get _headers => {
        'apikey':       key,
        'Authorization': 'Bearer ${jwt ?? key}',
        'Content-Type': 'application/json',
        'Prefer':       'return=representation',
      };

  Future<http.Response> get(String path) =>
      http.get(Uri.parse('$url$path'), headers: _headers);

  Future<http.Response> post(String path, Map<String, dynamic> body) =>
      http.post(Uri.parse('$url$path'),
          headers: _headers, body: jsonEncode(body));

  Future<http.Response> patch(String path, Map<String, dynamic> body) =>
      http.patch(Uri.parse('$url$path'),
          headers: _headers, body: jsonEncode(body));

  Future<http.Response> delete(String path) =>
      http.delete(Uri.parse('$url$path'), headers: _headers);
}

// ─── Utilidades de autenticación ─────────────────────────────────────────────

Future<String> _signUp(_SupaRest admin, String email, String password) async {
  // Crear usuario vía admin API (sin confirmación de email)
  final res = await admin.post('/auth/v1/admin/users', {
    'email':            email,
    'password':         password,
    'email_confirm':    true,
    'user_metadata':    {'full_name': 'Test User'},
  });
  // La admin API de GoTrue responde 200 al crear un usuario, no 201. La
  // aserción anterior fallaba SIEMPRE aunque el usuario se creara bien, y al
  // lanzar dejaba userAId/userBId en null, así que todos los tests posteriores
  // enviaban creditor_id null y RLS los rechazaba: fallos en cascada que
  // parecían un problema de políticas.
  expect(res.statusCode, anyOf(200, 201),
      reason: 'signUp admin falló (${res.statusCode}): ${res.body}');
  return (jsonDecode(res.body) as Map)['id'] as String;
}

Future<String> _signIn(_SupaRest anon, String email, String password) async {
  final res = await anon.post(
    '/auth/v1/token?grant_type=password',
    {'email': email, 'password': password},
  );
  expect(res.statusCode, 200,
      reason: 'signIn falló (${res.statusCode}): ${res.body}');
  return (jsonDecode(res.body) as Map)['access_token'] as String;
}

Future<void> _deleteUser(_SupaRest admin, String userId) async {
  final res = await admin.delete('/auth/v1/admin/users/$userId');
  // 204 No Content o 200 son éxito
  expect(res.statusCode, lessThan(300),
      reason: 'deleteUser falló (${res.statusCode}): ${res.body}');
}

// ─── Carga del .env desde disco ───────────────────────────────────────────────

/// Lee `.env` desde la raíz del proyecto usando `dart:io`.
///
/// Deliberadamente NO se usa `flutter_dotenv`: esa librería carga el archivo
/// a través de `rootBundle`, lo que obliga a declarar `.env` como asset en
/// `pubspec.yaml` y por tanto a empaquetar la `service_role` key dentro del
/// APK. Los tests corren en el host y pueden leer el disco directamente.
Map<String, String> _loadDotEnv() {
  final file = File('.env');
  if (!file.existsSync()) {
    throw StateError(
      'No se encontró .env en ${Directory.current.path}. '
      'Ejecuta los tests desde la raíz del proyecto.',
    );
  }

  final env = <String, String>{};
  for (final raw in file.readAsLinesSync()) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#') || !line.contains('=')) continue;
    final i = line.indexOf('=');
    final key = line.substring(0, i).trim();
    var value = line.substring(i + 1).trim();
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
         (value.startsWith("'") && value.endsWith("'")))) {
      value = value.substring(1, value.length - 1);
    }
    env[key] = value;
  }

  for (final required in const [
    'SUPABASE_URL',
    'SUPABASE_ANON_KEY',
    'SUPABASE_SERVICE_ROLE_KEY',
  ]) {
    if ((env[required] ?? '').isEmpty) {
      throw StateError('Falta $required en .env');
    }
  }
  return env;
}

// ─── Test suite ───────────────────────────────────────────────────────────────

void main() {
  late String supabaseUrl;
  late String anonKey;
  late String serviceKey;
  late int    ts; // sufijo único compartido por todos los tests de la corrida

  // IDs de usuarios de prueba — se limpian en tearDownAll
  String? userAId;
  String? userBId;
  String? loanId;
  String? loanId2; // prestamo A->B usado en la regresion de saldos

  setUpAll(() async {
    // El .env se lee del disco, NO del bundle de assets: la service_role key
    // jamás debe empaquetarse en la app. Ver lib/core/config/app_config.dart.
    final env = _loadDotEnv();
    supabaseUrl = env['SUPABASE_URL']!;
    anonKey     = env['SUPABASE_ANON_KEY']!;
    serviceKey  = env['SUPABASE_SERVICE_ROLE_KEY']!;

    // Un único sufijo para toda la corrida. Antes cada test recalculaba su
    // propio timestamp, así que los sign-in usaban correos que nunca se
    // habían registrado y la suite fallaba entera en su primera línea.
    ts = DateTime.now().millisecondsSinceEpoch;
  });

  tearDownAll(() async {
    final admin = _SupaRest(url: supabaseUrl, key: serviceKey);
    // Limpiar préstamos de prueba (cascading delete borra transacciones)
    if (loanId != null) {
      await admin.delete('/rest/v1/loans?id=eq.$loanId');
    }
    if (loanId2 != null) {
      await admin.delete('/rest/v1/loans?id=eq.$loanId2');
    }
    // Eliminar usuarios de prueba
    if (userAId != null) await _deleteUser(admin, userAId!);
    if (userBId != null) await _deleteUser(admin, userBId!);
  });

  group('Configuración', () {
    test('Crear usuarios de prueba A y B', () async {
      final admin = _SupaRest(url: supabaseUrl, key: serviceKey);

      userAId = await _signUp(admin, 'testA_$ts@wayqui.test', 'SecurePass123!');
      userBId = await _signUp(admin, 'testB_$ts@wayqui.test', 'SecurePass123!');

      expect(userAId, isNotEmpty);
      expect(userBId, isNotEmpty);
      expect(userAId, isNot(equals(userBId)));
    });
  });

  group('RLS: Tabla loans', () {
    test('Usuario A puede crear su propio préstamo', () async {
      final jwtA      = await _signIn(
        _SupaRest(url: supabaseUrl, key: anonKey),
        'testA_$ts@wayqui.test',
        'SecurePass123!',
      );
      final clientA = _SupaRest(url: supabaseUrl, key: anonKey, jwt: jwtA);

      final res = await clientA.post('/rest/v1/loans', {
        'creditor_id': userAId,
        'debtor_name':  'Deudor Externo',
        // loan_debtor_check exige debtor_id, o bien nombre Y telefono juntos.
        'debtor_phone': '999000111',
        'amount':      100.0,
        'remaining_amount': 100.0,
        'description': 'Préstamo de prueba RLS',
        'currency':    'PEN',
        'checksum':    'test-checksum-${DateTime.now().millisecondsSinceEpoch}',
      });

      expect(res.statusCode, anyOf(201, 200),
          reason: 'Usuario A no pudo crear préstamo: ${res.body}');

      final body = jsonDecode(res.body);
      loanId = body is List ? body.first['id'] : body['id'];
      expect(loanId, isNotNull);
    });

    test('Usuario B NO puede leer préstamos de usuario A', () async {
      expect(loanId, isNotNull, reason: 'loanId debe existir del test anterior');
      final jwtB = await _signIn(
        _SupaRest(url: supabaseUrl, key: anonKey),
        'testB_$ts@wayqui.test',
        'SecurePass123!',
      );
      final clientB = _SupaRest(url: supabaseUrl, key: anonKey, jwt: jwtB);

      final res = await clientB.get('/rest/v1/loans?id=eq.$loanId&select=*');

      // RLS debe devolver lista vacía (200) — no un error, sino sin datos
      expect(res.statusCode, 200);
      final list = jsonDecode(res.body) as List;
      expect(list, isEmpty,
          reason: 'RLS FALLO: Usuario B pudo leer ${list.length} préstamo(s) de A');
    });

    test('Usuario B NO puede modificar el préstamo de usuario A', () async {
      expect(loanId, isNotNull);
      final jwtB = await _signIn(
        _SupaRest(url: supabaseUrl, key: anonKey),
        'testB_$ts@wayqui.test',
        'SecurePass123!',
      );
      final res = await http.patch(
        Uri.parse('$supabaseUrl/rest/v1/loans?id=eq.$loanId'),
        headers: {
          'apikey':        anonKey,
          'Authorization': 'Bearer $jwtB',
          'Content-Type':  'application/json',
          'Prefer':        'return=representation',
        },
        body: jsonEncode({'description': 'HACKED BY USER B'}),
      );

      // Supabase devuelve 200 con lista vacía (0 filas afectadas) o 403
      final updated = res.statusCode == 200
          ? (jsonDecode(res.body) as List)
          : <dynamic>[];
      expect(updated, isEmpty,
          reason: 'RLS FALLO: Usuario B modificó el préstamo de A');
    });
  });

  group('RLS: Tabla loan_transactions', () {
    test('Usuario B NO puede insertar transacción en préstamo de A', () async {
      expect(loanId, isNotNull);
      final jwtB = await _signIn(
        _SupaRest(url: supabaseUrl, key: anonKey),
        'testB_$ts@wayqui.test',
        'SecurePass123!',
      );
      final clientB = _SupaRest(url: supabaseUrl, key: anonKey, jwt: jwtB);

      final res = await clientB.post('/rest/v1/loan_transactions', {
        'loan_id':        loanId,
        'payer_id':       userBId,
        'amount':         10.0,
        'payment_method': 'cash',
        'checksum':       'fake-checksum-$ts',
      });

      // Debe ser 403 Forbidden o 401 Unauthorized
      expect(res.statusCode, greaterThanOrEqualTo(400),
          reason: 'RLS FALLO: Usuario B insertó transacción en préstamo de A '
              '(status=${res.statusCode})');
    });

    test('Usuario B NO puede leer transacciones del préstamo de A', () async {
      expect(loanId, isNotNull);
      final jwtB = await _signIn(
        _SupaRest(url: supabaseUrl, key: anonKey),
        'testB_$ts@wayqui.test',
        'SecurePass123!',
      );
      final clientB = _SupaRest(url: supabaseUrl, key: anonKey, jwt: jwtB);

      final res = await clientB.get(
          '/rest/v1/loan_transactions?loan_id=eq.$loanId&select=*');

      expect(res.statusCode, 200);
      final list = jsonDecode(res.body) as List;
      expect(list, isEmpty,
          reason: 'RLS FALLO: Usuario B leyó ${list.length} transacción(es) del préstamo de A');
    });
  });

  group('RLS: Acceso del propio usuario', () {
    test('Usuario A puede leer su propio préstamo', () async {
      expect(loanId, isNotNull);
      final jwtA = await _signIn(
        _SupaRest(url: supabaseUrl, key: anonKey),
        'testA_$ts@wayqui.test',
        'SecurePass123!',
      );
      final clientA = _SupaRest(url: supabaseUrl, key: anonKey, jwt: jwtA);

      final res = await clientA.get('/rest/v1/loans?id=eq.$loanId&select=*');

      expect(res.statusCode, 200);
      final list = jsonDecode(res.body) as List;
      expect(list, hasLength(1),
          reason: 'Usuario A no puede leer su propio préstamo');
      expect(list.first['id'], equals(loanId));
    });
  });
  // ───────────────────────────────────────────────────────────────────────────
  // Regresion B1: doble descuento de saldo por parte del acreedor
  //
  // La politica UPDATE del acreedor sobre loan_transactions no tenia WITH CHECK
  // ni restriccion de columnas, y el trigger solo reacciona a
  // pending -> confirmed. Eso permitia a un acreedor:
  //   1. PATCH status='pending' sobre una transaccion confirmada (sin revertir)
  //   2. PATCH status='confirmed' -> descontar el saldo OTRA VEZ
  // repetible hasta dejar el prestamo en 'paid' sin un solo pago real.
  //
  // Ademas habia DOS triggers ejecutando la misma funcion, asi que incluso el
  // flujo legitimo descontaba dos veces. Este grupo cubre ambos fallos.
  // ───────────────────────────────────────────────────────────────────────────
  group('Integridad de saldos', () {
    late String jwtA;
    late String jwtB;
    late String txnId;

    setUp(() async {
      final anon = _SupaRest(url: supabaseUrl, key: anonKey);
      jwtA = await _signIn(anon, 'testA_$ts@wayqui.test', 'SecurePass123!');
      jwtB = await _signIn(anon, 'testB_$ts@wayqui.test', 'SecurePass123!');
    });

    test('un pago confirmado descuenta el saldo exactamente una vez', () async {
      final clientA = _SupaRest(url: supabaseUrl, key: anonKey, jwt: jwtA);
      final clientB = _SupaRest(url: supabaseUrl, key: anonKey, jwt: jwtB);

      // A presta 200 a B
      final crear = await clientA.post('/rest/v1/loans', {
        'creditor_id': userAId,
        'debtor_id':   userBId,
        'amount':      200.0,
        'description': 'Regresion de saldos',
        'checksum':    'regresion-saldos-$ts', // columna NOT NULL sin default
      });
      expect(crear.statusCode, anyOf(200, 201),
          reason: 'no se pudo crear el prestamo: ${crear.body}');
      loanId2 = (jsonDecode(crear.body) as List).first['id'] as String;

      // B registra un pago de 50
      final registrar = await clientB.post('/rest/v1/rpc/register_payment', {
        'p_loan_id':        loanId2,
        'p_amount':         50.0,
        'p_payment_method': 'cash',
      });
      expect(registrar.statusCode, 200,
          reason: 'register_payment fallo: ${registrar.body}');
      txnId = (jsonDecode(registrar.body) as Map)['transaction_id'] as String;

      // A confirma
      final confirmar = await clientA.post('/rest/v1/rpc/confirm_transaction', {
        'p_transaction_id': txnId,
      });
      expect(confirmar.statusCode, 200,
          reason: 'confirm_transaction fallo: ${confirmar.body}');

      // 200 - 50 = 150. Con el trigger duplicado daba 100.
      final saldo = await _saldo(clientA, loanId2!);
      expect(saldo, closeTo(150.0, 0.001),
          reason: 'el saldo se descontó más de una vez por un solo pago');
    });

    test('el acreedor NO puede revertir confirmed -> pending', () async {
      final clientA = _SupaRest(url: supabaseUrl, key: anonKey, jwt: jwtA);

      final res = await clientA.patch(
        '/rest/v1/loan_transactions?id=eq.$txnId',
        {'status': 'pending'},
      );

      // Debe fallar; y aunque devolviera 2xx, la fila no debe haber cambiado.
      final estado = await _estadoTxn(clientA, txnId);
      expect(estado, equals('confirmed'),
          reason: 'EXPLOIT ABIERTO: se pudo devolver la transacción a pending '
                  '(HTTP ${res.statusCode}) — permite doble descuento');

      final saldo = await _saldo(clientA, loanId2!);
      expect(saldo, closeTo(150.0, 0.001),
          reason: 'el saldo cambió tras un intento de manipulación');
    });

    test('el acreedor NO puede editar el monto de una transacción', () async {
      final clientA = _SupaRest(url: supabaseUrl, key: anonKey, jwt: jwtA);

      await clientA.patch(
        '/rest/v1/loan_transactions?id=eq.$txnId',
        {'amount': 999.0},
      );

      final res = await clientA.get(
          '/rest/v1/loan_transactions?id=eq.$txnId&select=amount');
      final monto = double.parse(
          (jsonDecode(res.body) as List).first['amount'].toString());
      expect(monto, closeTo(50.0, 0.001),
          reason: 'EXPLOIT ABIERTO: el acreedor pudo alterar el monto pagado');
    });
  });
}

Future<double> _saldo(_SupaRest client, String loanId) async {
  final res = await client.get(
      '/rest/v1/loans?id=eq.$loanId&select=remaining_amount');
  return double.parse(
      (jsonDecode(res.body) as List).first['remaining_amount'].toString());
}

Future<String> _estadoTxn(_SupaRest client, String txnId) async {
  final res = await client.get(
      '/rest/v1/loan_transactions?id=eq.$txnId&select=status');
  return (jsonDecode(res.body) as List).first['status'] as String;
}
