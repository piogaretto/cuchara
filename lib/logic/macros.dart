import '../models/perfil.dart';
import '../models/receta.dart';
import 'calculo_calorico.dart';

/// Cómo se reparten las calorías de la meta entre los tres macronutrientes,
/// en gramos por día.
class Macros {
  const Macros({required this.proteina, required this.carbohidratos, required this.grasa});

  final double proteina;
  final double carbohidratos;
  final double grasa;
}

/// Primero la proteína (gramos por kilo, según la actividad o lo elegido),
/// después las grasas (30 % de la meta sin entrenar, 25 % entrenando) y lo
/// que queda, carbohidratos. Si los carbohidratos quedan por debajo de
/// 130 g (la RDA, lo que usa el cerebro), las grasas bajan hasta un 20 %.
/// Así las tres metas suman las calorías del día y quedan dentro de los
/// rangos aceptables (AMDR) de las DRI y de la postura ACSM/AND/DC 2016.
Macros macrosDe(Perfil p) {
  final energia = metaDiaria(p);
  final porKg = p.edad != null && p.edad! <= 18 && p.proteinaGPorKg < 0.85 ? 0.85 : p.proteinaGPorKg;
  final proteina = porKg * (p.pesoKg ?? 0);
  var partGrasa = p.actividad == Actividad.sedentaria ? 0.30 : 0.25;
  double carbos(double pg) => (energia - proteina * 4 - energia * pg) / 4;
  if (carbos(partGrasa) < 130) {
    partGrasa = ((energia - proteina * 4 - 130 * 4) / energia).clamp(0.20, partGrasa);
  }
  return Macros(
    proteina: proteina,
    carbohidratos: carbos(partGrasa).clamp(0, double.infinity),
    grasa: energia * partGrasa / 9,
  );
}

/// Qué parte de la proteína del día va a cada comida. Más pareja que las
/// calorías: el músculo aprovecha mejor la proteína repartida en varias
/// comidas, unos 0,4 g/kg en cada una (Schoenfeld y Aragon 2018). La
/// merienda, que tiene pocas kcal, igual lleva algo.
const Map<TipoComida, double> repartoProteina = {
  TipoComida.desayuno: 0.25,
  TipoComida.almuerzo: 0.30,
  TipoComida.merienda: 0.15,
  TipoComida.cena: 0.30,
  TipoComida.snack: 0.15, // alternativa a la merienda, no se suma
};

/// Gramos de proteína para una porción de esa comida. null si el perfil no
/// tiene peso (sin peso no hay meta de proteína).
double? metaProteinaPorComida(Perfil perfil, TipoComida tipo) {
  if (perfil.pesoKg == null) return null;
  return macrosDe(perfil).proteina * repartoProteina[tipo]!;
}

/// Lo que le toca a una comida: kcal y, si hay peso, gramos de proteína.
class MetaComida {
  const MetaComida(this.kcal, this.proteina);

  final double kcal;
  final double? proteina;
}

/// Las metas de cada comida de hoy. Lo que falta del día (la meta, que sube
/// si se entrena, menos lo que ya se comió) se reparte entre las comidas
/// que todavía no se comieron, en las mismas proporciones de siempre. Así,
/// si se entrena después del desayuno, el almuerzo, la merienda y la cena
/// crecen; si se comió de más, achican. Cada una queda entre la mitad y
/// casi el doble de lo normal, para que el plato siga siendo un plato. Las
/// comidas ya hechas y los días sin nada anotado quedan como siempre.
Map<TipoComida, MetaComida> metasDeHoy(
  Perfil perfil, {
  Set<TipoComida> hechas = const {},
  double kcalComidas = 0,
  double proteinaComida = 0,
}) {
  MetaComida normal(TipoComida t) => MetaComida(metaPorComida(perfil, t), metaProteinaPorComida(perfil, t));
  // El snack es la alternativa a la merienda: ocupa su lugar.
  TipoComida lugar(TipoComida t) => t == TipoComida.snack ? TipoComida.merienda : t;
  final hechasLugar = {for (final h in hechas) lugar(h)};
  const principales = [TipoComida.desayuno, TipoComida.almuerzo, TipoComida.merienda, TipoComida.cena];
  final pendientes = [for (final t in principales) if (!hechasLugar.contains(t)) t];
  if (pendientes.isEmpty || (kcalComidas <= 0 && hechas.isEmpty)) {
    return {for (final t in TipoComida.values) t: normal(t)};
  }
  final parteKcal = pendientes.fold<double>(0, (s, t) => s + repartoPorComida[t]!);
  final parteProt = pendientes.fold<double>(0, (s, t) => s + repartoProteina[t]!);
  final restaKcal = metaDiaria(perfil) - kcalComidas;
  final totalProt = perfil.pesoKg == null ? null : macrosDe(perfil).proteina;
  return {
    for (final t in TipoComida.values)
      t: hechasLugar.contains(lugar(t))
          ? normal(t)
          : MetaComida(
              (restaKcal * repartoPorComida[t]! / parteKcal)
                  .clamp(normal(t).kcal * 0.5, normal(t).kcal * 1.75)
                  .toDouble(),
              totalProt == null
                  ? null
                  : ((totalProt - proteinaComida) * repartoProteina[t]! / parteProt)
                      .clamp(normal(t).proteina! * 0.5, normal(t).proteina! * 2)
                      .toDouble(),
            ),
  };
}
