import 'dart:math';

import '../models/dia.dart';
import '../models/diario.dart';
import '../models/perfil.dart';
import '../models/peso.dart';
import '../models/receta.dart';
import 'calculo_calorico.dart';
import 'logros.dart';
import 'peso.dart';

/// Cómo está anotado un día del diario.
enum DiaAnotado {
  /// Se anotó todo: cuenta.
  completo,

  /// Parece a medio anotar: se pregunta, y mientras tanto no cuenta.
  dudoso,

  /// No cuenta: no hay nada anotado, la persona dijo que faltó algo o es de
  /// antes de que se guardaran las kcal de cada comida.
  noCuenta,
}

/// Días completos que hacen falta en las tres semanas: cuatro por semana.
const diasMinimosGasto = 12;

/// Las kcal de un día como se anotaron; null si a alguna entrada le faltan.
double? kcalAnotadas(List<EntradaDia> entradas) {
  var total = 0.0;
  for (final e in entradas) {
    if (e.kcal == null) return null;
    total += e.kcal!;
  }
  return total;
}

/// Un día es dudoso si le falta el desayuno, el almuerzo o la cena, o si no
/// llega a la mitad de la [meta]. Lo que dijo la persona ([respuesta]) manda.
DiaAnotado estadoDelDia(List<EntradaDia> entradas,
    {required Map<String, TipoComida> tipos, required double meta, bool? respuesta}) {
  final kcal = kcalAnotadas(entradas);
  if (entradas.isEmpty || kcal == null || respuesta == false) return DiaAnotado.noCuenta;
  if (respuesta == true) return DiaAnotado.completo;
  const hacenFalta = {TipoComida.desayuno, TipoComida.almuerzo, TipoComida.cena};
  return comidasAnotadas(entradas, tipos).containsAll(hacenFalta) && kcal >= meta / 2
      ? DiaAnotado.completo
      : DiaAnotado.dudoso;
}

/// Lo que la persona gasta de verdad, según lo que comió y cómo cambió su
/// peso en las últimas tres semanas.
class GastoReal {
  const GastoReal({
    required this.diasCompletos,
    required this.dudosos,
    required this.pesadas,
    this.kcal,
    this.noCierra = false,
  });

  final int diasCompletos;

  /// Los días por los que se pregunta, del más nuevo al más viejo.
  final List<DateTime> dudosos;

  /// Cuántas pesadas hay en las tres semanas.
  final int pesadas;

  /// kcal por día, entrenamiento incluido; null si todavía no se sabe.
  final double? kcal;

  /// Hay datos, pero dan un gasto imposible: seguramente faltan comidas.
  final bool noCierra;
}

/// Lo comido en promedio menos lo que se guardó (o más lo que se usó) en el
/// cuerpo: con 2000 kcal por día y 0,25 kg menos por semana, 2275.
///
/// No cuenta hoy, que no terminó. Si da menos que el gasto en reposo o más
/// de dos veces y media, no se usa: es lo que pasa al olvidarse comidas.
GastoReal calcularGastoReal({
  required Diario diario,
  required Map<String, bool> respuestas,
  required Map<String, TipoComida> tipos,
  required List<RegistroPeso> pesadas,
  required Perfil perfil,
  required DateTime hoy,
}) {
  final meta = metaDiaria(perfil);
  final completos = <double>[];
  final dudosos = <DateTime>[];
  for (var i = 1; i <= ventanaRitmo; i++) {
    final dia = DateTime(hoy.year, hoy.month, hoy.day - i);
    final clave = claveFecha(dia);
    final entradas = diario[clave] ?? const <EntradaDia>[];
    switch (estadoDelDia(entradas, tipos: tipos, meta: meta, respuesta: respuestas[clave])) {
      case DiaAnotado.completo:
        completos.add(kcalAnotadas(entradas)!);
      case DiaAnotado.dudoso:
        dudosos.add(dia);
      case DiaAnotado.noCuenta:
    }
  }
  final desde = DateTime(hoy.year, hoy.month, hoy.day - ventanaRitmo);
  final ritmo = ritmoSemanal(pesadas, hoy);
  double? kcal;
  var noCierra = false;
  if (completos.length >= diasMinimosGasto && ritmo != null) {
    final comido = completos.reduce((a, b) => a + b) / completos.length;
    final gasto = comido - ritmo * kcalPorKilo / 7;
    final reposo = perfil.reposoPorHora * 24;
    noCierra = gasto < reposo || gasto > reposo * 2.5;
    if (!noCierra) kcal = gasto;
  }
  return GastoReal(
    diasCompletos: completos.length,
    dudosos: dudosos,
    pesadas: pesadas.where((r) => !r.fecha.isBefore(desde) && !r.fecha.isAfter(hoy)).length,
    kcal: kcal,
    noCierra: noCierra,
  );
}

/// El ajuste de la meta cuando se sabe el [gasto] real: el que la deja en lo
/// que se gasta más o menos lo del ritmo buscado. Como con la balanza sola,
/// cambia hasta [pasoMaximo] por semana y [ajusteMaximo] en total, y respeta
/// el mínimo. Menos de 50 kcal de diferencia no mueve nada.
///
/// [gastoExtra] es lo entrenado por día en promedio en esas semanas: la meta
/// ya lo suma aparte.
double ajusteConGasto({
  required Perfil perfil,
  required double gasto,
  required double gastoExtra,
  required double pesoKg,
}) {
  final actual = perfil.ajusteKcal;
  final meta = gasto + ritmoBuscado(perfil.objetivo, pesoKg, perfil.ritmo) * kcalPorKilo / 7;
  final buscado = meta - metaSinAjuste(perfil) - gastoExtra * perfil.factor;
  if ((buscado - actual).abs() < 50) return actual;
  return limitarAjuste(perfil, actual + (buscado - actual).clamp(-pasoMaximo, pasoMaximo));
}

/// [ajuste] dentro de lo permitido, de a 10 kcal.
double limitarAjuste(Perfil perfil, double ajuste) {
  final piso = min(0.0, metaMinima(perfil) - metaSinAjuste(perfil));
  return (ajuste.clamp(max(-ajusteMaximo, piso), ajusteMaximo) / 10).roundToDouble() * 10;
}
