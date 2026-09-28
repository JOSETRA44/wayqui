/// Iniciales de un nombre para los avatares circulares.
class InitialsUtil {
  InitialsUtil._();

  /// Devuelve una o dos letras en mayúscula: "Ana Pérez" → "AP", "Ana" → "A".
  ///
  /// Separa por bloques de espacio y descarta los vacíos. Las cuatro copias
  /// anteriores hacían `name.trim().split(' ')` y luego `parts[1][0]`, así que
  /// un nombre con doble espacio ("Ana  Pérez") producía un segmento vacío y
  /// lanzaba RangeError al pedir su primer carácter.
  static String from(String? name, {String fallback = '?'}) {
    final partes = (name ?? '')
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();

    if (partes.isEmpty) return fallback;
    if (partes.length == 1) return partes.first[0].toUpperCase();
    return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
  }
}
