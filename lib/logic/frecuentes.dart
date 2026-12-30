import '../models/dia.dart';
import '../models/diario.dart';
import '../models/receta.dart';

/// Hasta cuántos días atrás se mira para saber qué come siempre la persona.
const diasFrecuentes = 60;

/// Lo que se repite en el diario, de lo que más a lo que menos: [clave] dice
/// qué entradas son lo mismo (null: no cuenta). De cada una queda la última
/// vez que se anotó, con su cantidad.
List<T> _repetidas<T extends EntradaDia>(Diario diario, DateTime hoy, String Function(T) clave, int cuantas) {
  final desde = claveFecha(DateTime(hoy.year, hoy.month, hoy.day - diasFrecuentes));
  final fechas = [for (final f in diario.keys) if (f.compareTo(desde) >= 0) f]..sort();
  final veces = <String, int>{};
  final ultima = <String, (int, T)>{};
  var orden = 0;
  for (final f in fechas) {
    for (final e in diario[f]!.whereType<T>()) {
      final k = clave(e);
      veces[k] = (veces[k] ?? 0) + 1;
      ultima[k] = (orden++, e);
    }
  }
  final claves = veces.keys.toList()
    ..sort((a, b) {
      final v = veces[b]!.compareTo(veces[a]!);
      return v != 0 ? v : ultima[b]!.$1.compareTo(ultima[a]!.$1);
    });
  return [for (final k in claves.take(cuantas)) ultima[k]!.$2];
}

/// Los alimentos que más se anotan, con la última cantidad de cada uno.
List<EntradaAlimento> alimentosFrecuentes(Diario diario, DateTime hoy, {int cuantos = 8}) =>
    _repetidas<EntradaAlimento>(diario, hoy, (e) => e.alimentoId, cuantos);

/// Las recetas que más se comen.
List<EntradaReceta> recetasFrecuentes(Diario diario, DateTime hoy, {int cuantas = 5}) =>
    _repetidas<EntradaReceta>(diario, hoy, (e) => e.recetaId, cuantas);

/// La comida que toca a esa hora, para proponerla al anotar un alimento.
TipoComida comidaDeLaHora(DateTime ahora) {
  final min = ahora.hour * 60 + ahora.minute;
  if (min < 4 * 60) return TipoComida.cena;
  if (min < 11 * 60) return TipoComida.desayuno;
  if (min < 16 * 60) return TipoComida.almuerzo;
  if (min < 19 * 60 + 30) return TipoComida.merienda;
  return TipoComida.cena;
}
