import 'dart:math';

import '../models/dia.dart';
import '../models/diario.dart';
import '../models/receta.dart';
import 'ajustador_receta.dart';
import 'logros.dart';

/// Completa los [dias] con recetas: a cada comida principal que esté vacía le
/// pone una de las que mejor van con la persona ([porComida], de la mejor a la
/// peor), sin repetir en la semana mientras alcancen. Lo que la persona ya
/// eligió no se toca, ni las comidas de [yaHechas] de cada día.
Diario completarSemana(
  Diario dias, {
  required Map<TipoComida, List<RecetaAjustada>> porComida,
  required Map<String, TipoComida> tipos,
  Map<String, Set<TipoComida>> yaHechas = const {},
  Random? azar,
}) {
  final r = azar ?? Random();
  final usadas = {
    for (final d in dias.values)
      for (final e in d)
        if (e is EntradaReceta) e.recetaId,
  };
  final cola = <TipoComida, List<String>>{
    for (final t in comidasPrincipales)
      t: [
        for (final a in paraSortear(porComida[t] ?? const []).toList()..shuffle(r))
          (a.personalizacion?.original ?? a.receta).id,
      ],
  };
  return {
    for (final MapEntry(key: fecha, value: entradas) in dias.entries)
      fecha: () {
        final hechas = {...?yaHechas[fecha], for (final t in comidasAnotadas(entradas, tipos)) lugarDe(t)};
        final nuevas = [...entradas];
        for (final t in comidasPrincipales) {
          final opciones = cola[t]!;
          if (hechas.contains(t) || opciones.isEmpty) continue;
          final id = opciones.firstWhere((id) => !usadas.contains(id), orElse: () => opciones[r.nextInt(opciones.length)]);
          usadas.add(id);
          nuevas.add(EntradaReceta(recetaId: id));
        }
        return nuevas;
      }(),
  };
}

/// Los [cuantos] días desde [desde], sin la hora.
List<DateTime> diasDesde(DateTime desde, int cuantos) =>
    [for (var i = 0; i < cuantos; i++) DateTime(desde.year, desde.month, desde.day + i)];
