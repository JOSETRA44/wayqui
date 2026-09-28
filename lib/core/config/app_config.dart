/// Configuración de entorno resuelta en **tiempo de compilación**.
///
/// Los valores se inyectan con `--dart-define-from-file=dart_define.json`
/// (o `--dart-define=CLAVE=valor`) y quedan incrustados como constantes en el
/// binario. Nunca se leen de un archivo empaquetado como asset.
///
/// ## Por qué no se usa un `.env` como asset
///
/// Declarar `.env` en `pubspec.yaml > flutter > assets` copia el archivo
/// **íntegro** dentro del APK/IPA. Cualquiera puede recuperarlo con
/// `unzip -p app-release.apk assets/flutter_assets/.env`. Si ese archivo
/// contiene la `service_role` key, se entrega a cada usuario una credencial
/// que ignora por completo las políticas RLS de Postgres.
///
/// ## Qué puede vivir aquí
///
/// Sólo credenciales **públicas por diseño**:
///   • `SUPABASE_URL`      — endpoint público del proyecto.
///   • `SUPABASE_ANON_KEY` — clave anónima; su seguridad depende de RLS,
///     por lo que es correcta y esperada en el cliente.
///
/// La `SUPABASE_SERVICE_ROLE_KEY` **jamás** debe aparecer en este archivo,
/// en un `--dart-define`, ni en ningún asset. Pertenece exclusivamente al
/// backend (Edge Functions) y a los tests, que la leen del disco.
class AppConfig {
  const AppConfig._();

  static const String supabaseUrl =
      String.fromEnvironment('SUPABASE_URL');

  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// `true` cuando ambas variables se inyectaron en el build.
  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Falla temprano y con un mensaje accionable si falta configuración.
  ///
  /// Sin esto, `Supabase.initialize` recibiría cadenas vacías y el fallo
  /// aparecería mucho después como un error de red opaco.
  static void ensureConfigured() {
    if (isConfigured) return;

    final faltantes = <String>[
      if (supabaseUrl.isEmpty) 'SUPABASE_URL',
      if (supabaseAnonKey.isEmpty) 'SUPABASE_ANON_KEY',
    ].join(', ');

    throw StateError(
      'Falta configuración de entorno: $faltantes.\n'
      'Ejecuta la app pasando el archivo de definiciones:\n'
      '  flutter run --dart-define-from-file=dart_define.json\n'
      'Copia dart_define.example.json a dart_define.json y rellena los valores '
      'del panel de Supabase (Project Settings > API).',
    );
  }
}
