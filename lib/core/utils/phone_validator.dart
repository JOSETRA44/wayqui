/// Validación del celular peruano (nueve dígitos empezando por 9).
///
/// El patrón estaba copiado en tres formularios. Al vivir en un solo sitio,
/// admitir otro formato —un prefijo +51, por ejemplo— es un cambio local.
class PhoneValidator {
  PhoneValidator._();

  static final RegExp _celularPeru = RegExp(r'^9\d{8}$');
  static final RegExp _espacios    = RegExp(r'\s');

  static const String _mensajeInvalido = 'Número inválido (9XXXXXXXX)';

  /// Ignora espacios: el usuario suele teclear "987 654 321".
  static bool isValid(String value) =>
      _celularPeru.hasMatch(value.replaceAll(_espacios, ''));

  /// Validador de formulario cuando el número es obligatorio.
  static String? validateRequired(String? value) {
    if (value == null || value.isEmpty) return 'Ingresa el número';
    return isValid(value) ? null : _mensajeInvalido;
  }

  /// Validador de formulario cuando el número es opcional: vacío es válido.
  static String? validateOptional(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return isValid(value) ? null : _mensajeInvalido;
  }
}
