import '../models/receta.dart';
import 'buscar_alimentos.dart';
import 'palabras.dart';

/// Recetas que tienen todo lo buscado entre el título, la comida, las
/// etiquetas, los ingredientes, la descripción y quién la subió. Primero las
/// que lo dicen en el título. Sin búsqueda, todas como venían.
List<Receta> buscarRecetas(Iterable<Receta> recetas, String busqueda) {
  final palabras = palabrasBuscadas(busqueda);
  if (palabras.isEmpty) return recetas.toList();
  final textos = {for (final r in recetas) r: _TextosReceta(r)};
  return ordenarHallados(recetas, (r, laxo) => textos[r]!.puntaje(palabras, laxo));
}

class _TextosReceta {
  _TextosReceta(Receta r)
      : campos = [
          (TextoBuscable(r.titulo), 0),
          (TextoBuscable([r.tipoComida.etiqueta, ...r.etiquetas.expand(_ambosGeneros)].join(' ')), 3),
          (TextoBuscable(r.ingredientes.map((i) => i.nombre).join(' ')), 6),
          (TextoBuscable('${r.descripcion} ${r.autorNombre ?? ''}'), 9),
          // "aguacate" encuentra las que llevan palta.
          (TextoBuscable(r.ingredientes.map((i) => sinonimosDe(i.alimento.id)).join(' ')), 12),
        ];

  /// Cada texto, con los puntos que suma encontrarlo ahí.
  final List<(TextoBuscable, int)> campos;

  /// Las etiquetas están en femenino o en masculino según la receta.
  static Iterable<String> _ambosGeneros(String e) =>
      [e, if (e.endsWith('a')) '${e.substring(0, e.length - 1)}o', if (e.endsWith('o')) '${e.substring(0, e.length - 1)}a'];

  int? puntaje(List<String> palabras, bool laxo) {
    var total = 0;
    for (final p in palabras) {
      int? mejor;
      for (final (texto, puntos) in campos) {
        final c = texto.calce(p, laxo: laxo);
        if (c == null) continue;
        final este = puntos + c.$1.index;
        if (mejor == null || este < mejor) mejor = este;
      }
      if (mejor == null) return null;
      total += mejor;
    }
    return total;
  }
}
