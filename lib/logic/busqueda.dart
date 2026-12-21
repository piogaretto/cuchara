import '../models/receta.dart';
import 'texto.dart';

/// Si la receta tiene lo buscado en el título, la descripción, un
/// ingrediente o una etiqueta. Sin importar mayúsculas ni tildes.
bool recetaCoincide(Receta r, String busqueda) {
  final q = normalizar(busqueda.trim());
  if (q.isEmpty) return true;
  return normalizar(r.titulo).contains(q) ||
      normalizar(r.descripcion).contains(q) ||
      r.etiquetas.any((e) => normalizar(e).contains(q)) ||
      r.ingredientes.any((i) => normalizar(i.nombre).contains(q));
}
