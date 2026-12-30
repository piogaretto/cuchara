import 'package:material_ui/material_ui.dart' show IconData, Icons;

import '../models/dia.dart';
import '../models/diario.dart';
import '../models/receta.dart';
import '../l10n/traducir.dart';

/// Las cuatro comidas que hacen un "día redondo".
const comidasPrincipales = [TipoComida.desayuno, TipoComida.almuerzo, TipoComida.merienda, TipoComida.cena];

/// El snack ocupa el lugar de la merienda: es una cosa o la otra.
TipoComida lugarDe(TipoComida t) => t == TipoComida.snack ? TipoComida.merienda : t;

/// La comida del día en que va [e]: la que dijo la persona o, en una receta,
/// la suya ([deLaReceta]).
TipoComida? comidaDe(EntradaDia e, TipoComida? deLaReceta) => e.comida ?? (e is EntradaReceta ? deLaReceta : null);

/// Las comidas de un día que ya se comieron: las que tienen una receta o
/// algún alimento que la persona puso en esa comida.
Set<TipoComida> comidasAnotadas(List<EntradaDia> entradas, Map<String, TipoComida> tipos) => {
      for (final e in entradas)
        ?comidaDe(e, e is EntradaReceta ? tipos[e.recetaId] : null),
    };

bool esDiaRedondo(List<EntradaDia> entradas, Map<String, TipoComida> tipos) =>
    comidasAnotadas(entradas, tipos).map(lugarDe).toSet().containsAll(comidasPrincipales);

/// Lo que se cuenta del diario para la racha, los puntos y los logros.
class Estadisticas {
  const Estadisticas({
    required this.racha,
    required this.rachaHoy,
    required this.mejorRacha,
    required this.diasAnotados,
    required this.comidas,
    required this.recetasDistintas,
    required this.diasRedondos,
    required this.alimentosEvitados,
    required this.conPresupuesto,
  });

  static const vacias = Estadisticas(
    racha: 0,
    rachaHoy: false,
    mejorRacha: 0,
    diasAnotados: 0,
    comidas: 0,
    recetasDistintas: 0,
    diasRedondos: 0,
    alimentosEvitados: 0,
    conPresupuesto: false,
  );

  /// Días seguidos con algo anotado, hasta hoy (o hasta ayer, si hoy
  /// todavía no se anotó nada: la racha sigue viva hasta la medianoche).
  final int racha;

  /// Si hoy ya cuenta para la racha.
  final bool rachaHoy;
  final int mejorRacha;
  final int diasAnotados;

  /// Entradas anotadas en total (recetas y alimentos sueltos).
  final int comidas;
  final int recetasDistintas;
  final int diasRedondos;
  final int alimentosEvitados;
  final bool conPresupuesto;

}

Estadisticas calcularEstadisticas(
  Diario diario,
  DateTime hoy, {
  required Map<String, TipoComida> tipos,
  int alimentosEvitados = 0,
  bool conPresupuesto = false,
}) {
  final dias = {
    for (final MapEntry(:key, :value) in diario.entries)
      if (value.isNotEmpty) soloFecha(fechaDeClave(key)),
  };
  final h = soloFecha(hoy);
  DateTime antes(DateTime d) => DateTime(d.year, d.month, d.day - 1);

  final rachaHoy = dias.contains(h);
  var racha = 0;
  for (var d = rachaHoy ? h : antes(h); dias.contains(d); d = antes(d)) {
    racha++;
  }

  final ordenados = dias.toList()..sort();
  var mejor = 0, actual = 0;
  DateTime? previo;
  for (final d in ordenados) {
    actual = previo != null && antes(d) == previo ? actual + 1 : 1;
    if (actual > mejor) mejor = actual;
    previo = d;
  }

  var comidas = 0, redondos = 0;
  final distintas = <String>{};
  for (final entradas in diario.values) {
    comidas += entradas.length;
    if (esDiaRedondo(entradas, tipos)) redondos++;
    for (final e in entradas) {
      if (e is EntradaReceta) distintas.add(e.recetaId);
    }
  }

  return Estadisticas(
    racha: racha,
    rachaHoy: rachaHoy,
    mejorRacha: mejor,
    diasAnotados: dias.length,
    comidas: comidas,
    recetasDistintas: distintas.length,
    diasRedondos: redondos,
    alimentosEvitados: alimentosEvitados,
    conPresupuesto: conPresupuesto,
  );
}

/// Puntos: 10 por comida anotada (hasta 6 por día, para que no se pueda
/// inflar anotando de más), 30 por día redondo y 20 por logro.
int calcularPuntos(Diario diario, Map<String, TipoComida> tipos, int logros) {
  var p = 0;
  for (final entradas in diario.values) {
    p += 10 * (entradas.length > 6 ? 6 : entradas.length);
    if (esDiaRedondo(entradas, tipos)) p += 30;
  }
  return p + 20 * logros;
}

class Nivel {
  const Nivel(this.numero, this.nombre, this.desde, this.hasta);

  final int numero;
  final String nombre;
  final int desde;

  /// Puntos para el siguiente nivel; null en el último.
  final int? hasta;

  /// Cuánto falta recorrer de este nivel, de 0 a 1.
  double avance(int puntos) => hasta == null ? 1 : ((puntos - desde) / (hasta! - desde)).clamp(0.0, 1.0);
}

const _niveles = [
  (0, 'Aprendiz'),
  (60, 'Pinche'),
  (180, 'Cocina casera'),
  (400, 'Mano firme'),
  (750, 'Sous chef'),
  (1200, 'Chef'),
  (1900, 'Chef estrella'),
  (3000, 'Gran chef'),
];

Nivel nivelDe(int puntos) {
  var i = 0;
  while (i + 1 < _niveles.length && puntos >= _niveles[i + 1].$1) {
    i++;
  }
  final (desde, nombre) = _niveles[i];
  return Nivel(
    i + 1,
    nombre.tr,
    desde,
    i + 1 < _niveles.length ? _niveles[i + 1].$1 : null,
  );
}

class Logro {
  const Logro({
    required this.id,
    required this._titulo,
    required this._descripcion,
    required this.icono,
    required this.meta,
    required this.valor,
  });

  final String id;
  final String _titulo;
  final String _descripcion;
  String get titulo => _titulo.tr;
  String get descripcion => _descripcion.tr;
  final IconData icono;
  final int meta;
  final int Function(Estadisticas) valor;

  int progreso(Estadisticas e) => valor(e).clamp(0, meta);
  bool logrado(Estadisticas e) => valor(e) >= meta;
}

final logros = <Logro>[
  Logro(
    id: 'primer-bocado',
    titulo: 'Primer bocado',
    descripcion: 'Anotá tu primera comida.',
    icono: Icons.restaurant,
    meta: 1,
    valor: (e) => e.comidas,
  ),
  Logro(
    id: 'dia-redondo',
    titulo: 'Día redondo',
    descripcion: 'Desayuno, almuerzo, merienda y cena en un mismo día.',
    icono: Icons.brightness_7,
    meta: 1,
    valor: (e) => e.diasRedondos,
  ),
  Logro(
    id: 'racha-3',
    titulo: 'Tres al hilo',
    descripcion: 'Anotá algo tres días seguidos.',
    icono: Icons.local_fire_department,
    meta: 3,
    valor: (e) => e.mejorRacha,
  ),
  Logro(
    id: 'a-tu-gusto',
    titulo: 'A tu gusto',
    descripcion: 'Marcá un alimento que no te gusta o te cae mal.',
    icono: Icons.thumb_down_alt,
    meta: 1,
    valor: (e) => e.alimentosEvitados,
  ),
  Logro(
    id: 'cuentas-claras',
    titulo: 'Cuentas claras',
    descripcion: 'Poné un presupuesto para el mes.',
    icono: Icons.savings,
    meta: 1,
    valor: (e) => e.conPresupuesto ? 1 : 0,
  ),
  Logro(
    id: 'racha-7',
    titulo: 'Semana entera',
    descripcion: 'Siete días seguidos anotando.',
    icono: Icons.whatshot,
    meta: 7,
    valor: (e) => e.mejorRacha,
  ),
  Logro(
    id: 'curiosidad',
    titulo: 'Curiosidad',
    descripcion: 'Probá 10 recetas distintas.',
    icono: Icons.explore,
    meta: 10,
    valor: (e) => e.recetasDistintas,
  ),
  Logro(
    id: 'redondos-7',
    titulo: 'Siete redondos',
    descripcion: 'Siete días redondos, seguidos o no.',
    icono: Icons.star,
    meta: 7,
    valor: (e) => e.diasRedondos,
  ),
  Logro(
    id: 'paladar',
    titulo: 'Paladar amplio',
    descripcion: 'Probá 25 recetas distintas.',
    icono: Icons.public,
    meta: 25,
    valor: (e) => e.recetasDistintas,
  ),
  Logro(
    id: 'cien-platos',
    titulo: 'Cien platos',
    descripcion: 'Anotá 100 comidas.',
    icono: Icons.ramen_dining,
    meta: 100,
    valor: (e) => e.comidas,
  ),
  Logro(
    id: 'racha-30',
    titulo: 'Mes de cuchara',
    descripcion: 'Treinta días seguidos anotando.',
    icono: Icons.military_tech,
    meta: 30,
    valor: (e) => e.mejorRacha,
  ),
];
