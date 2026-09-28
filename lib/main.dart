import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'core/config/app_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar datos de localización para español (DateFormat, etc.)
  await initializeDateFormatting('es', null);

  // Orientación solo vertical (financiero — evita layouts rotos)
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Configuración inyectada en tiempo de compilación (--dart-define).
  // Falla aquí, con un mensaje claro, en vez de más tarde con un error de red.
  AppConfig.ensureConfigured();

  // Inicializar Supabase con ANON KEY (nunca SERVICE_ROLE en cliente)
  await Supabase.initialize(
    url:     AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
    // Modo debug: logs en consola. Desactivar en producción.
    debug: false,
  );

  // ProviderScope: raíz del árbol de Riverpod
  runApp(
    const ProviderScope(
      child: App(),
    ),
  );
}
