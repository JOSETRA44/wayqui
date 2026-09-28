import 'package:flutter/material.dart';

/// Indicador de carga centrado.
///
/// Había siete `Center(child: CircularProgressIndicator())` idénticos repartidos
/// por las pantallas. Con un único punto se puede cambiar el indicador (tamaño,
/// color, variante adaptativa por plataforma) sin recorrer la app entera.
class AppLoading extends StatelessWidget {
  /// Alto fijo para cuando el indicador vive en un hueco que todavía no tiene
  /// altura propia (una tarjeta a medio cargar). Si es null ocupa lo que le den.
  final double? height;

  const AppLoading({super.key, this.height});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: const Center(child: CircularProgressIndicator()),
      );
}
