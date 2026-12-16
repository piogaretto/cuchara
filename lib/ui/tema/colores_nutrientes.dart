import 'package:material_ui/material_ui.dart';

import '../../logic/nutrientes.dart';

/// Un color por familia de nutrientes, para leer Mi día de un vistazo:
/// energía dorada, proteína verde, carbohidratos celeste, grasas coral,
/// vitaminas violeta y minerales turquesa. En oscuro, versiones más claras.
/// El rojo queda reservado para lo que se pasa del límite.
Color colorDeNutriente(Nutriente n, Brightness brillo) {
  final oscuro = brillo == Brightness.dark;
  Color c(int claro, int enOscuro) => Color(oscuro ? enOscuro : claro);
  return switch (n.clave) {
    'energia' => c(0xFFD48A00, 0xFFFFC94D),
    'proteina' => c(0xFF1F9254, 0xFF6FD39A),
    'carbohidratos' || 'fibra' || 'azucares' => c(0xFF2F7BEA, 0xFF8DB8FF),
    _ => switch (n.seccion) {
        Seccion.general => c(0xFF2F7BEA, 0xFF8DB8FF),
        Seccion.grasas => c(0xFFE0603A, 0xFFFF9C7A),
        Seccion.vitaminas => c(0xFF8A55D6, 0xFFC3A2FF),
        Seccion.minerales => c(0xFF00988F, 0xFF5FDCD2),
        Seccion.aminoacidos => c(0xFF1F9254, 0xFF6FD39A),
      },
  };
}

/// El color de cada sección, para el punto del encabezado.
Color colorDeSeccion(Seccion s, Brightness brillo) =>
    colorDeNutriente(nutrientes.firstWhere((n) => n.seccion == s), brillo);
