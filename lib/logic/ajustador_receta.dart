import '../models/ingrediente.dart';
import '../models/perfil.dart';
import 'calculo_calorico.dart';
import 'macros.dart';
import '../models/receta.dart';
import 'personalizador.dart';
import 'texto.dart';
import '../l10n/traducir.dart';

/// Un ingrediente con la cantidad que propone el ajustador.
class IngredienteAjustado {
  const IngredienteAjustado(this.ingrediente, this.cantidad);

  final Ingrediente ingrediente;
  final double cantidad;

  double get cantidadOriginal => ingrediente.cantidad;
  bool get cambio => (cantidad - cantidadOriginal).abs() >= 0.5;
  double get kcal => ingrediente.kcalPara(cantidad);
  double get proteina => cantidad * ingrediente.proteinaPor100 / 100;
  double get carbohidratos => cantidad * ingrediente.carbohidratosPor100 / 100;
  double get grasa => cantidad * ingrediente.grasaPor100 / 100;
  double get costo => ingrediente.alimento.costoPara(cantidad);
}

/// Resultado de adaptar una receta a una meta calórica (por porción).
class RecetaAjustada {
  const RecetaAjustada({
    required this.receta,
    required this.ingredientes,
    required this.meta,
    required this.tolerancia,
    this.personalizacion,
    this.metaProteina,
  });

  /// La receta sobre la que se ajustó (ya personalizada, si hubo cambios).
  final Receta receta;

  /// Lo que se cambió por preferencias antes de ajustar, si algo.
  final RecetaPersonalizada? personalizacion;
  final List<IngredienteAjustado> ingredientes;
  final double meta;
  final double tolerancia;

  /// Gramos de proteína que se buscan en esta porción. null: solo kcal
  /// (sin peso en el perfil no hay meta de proteína).
  final double? metaProteina;

  double get kcalOriginal => receta.kcal;
  double get kcal => ingredientes.fold(0, (s, i) => s + i.kcal);
  double get proteina => ingredientes.fold(0, (s, i) => s + i.proteina);
  double get carbohidratos => ingredientes.fold(0, (s, i) => s + i.carbohidratos);
  double get grasa => ingredientes.fold(0, (s, i) => s + i.grasa);

  /// Pesos que cuesta una porción tal como queda.
  double get costo => ingredientes.fold(0, (s, i) => s + i.costo);

  /// Se pasa de lo que la persona quiere gastar en esta comida (con un 10 %
  /// de margen, porque los precios son aproximados).
  bool get excedePresupuesto =>
      personalizacion?.presupuesto != null && costo > personalizacion!.presupuesto! * 1.1;

  /// Distancia relativa a la meta (0 = exacta).
  double get desvio => meta == 0 ? 0 : (kcal - meta).abs() / meta;
  bool get alcanzoMeta => desvio <= tolerancia;

  /// Cuánta proteína le falta para su meta, de 0 (llega) a 1 (no tiene).
  double get faltaProteina {
    final m = metaProteina;
    if (m == null || m <= 0) return 0;
    return ((m - proteina) / m).clamp(0.0, 1.0);
  }

  /// Llega a la proteína de la comida (con un 10 % de margen).
  bool get alcanzoProteina => faltaProteina <= 0.10;

  /// Qué tan bien encaja en la comida: la distancia a las kcal más lo que
  /// le falta de proteína. 0 = perfecta. Pasarse de proteína no resta.
  double get encaje => desvio + faltaProteina;
  bool get fueAjustada => ingredientes.any((i) => i.cambio);

  /// Qué se tocó, en palabras: "menos granola y sin miel".
  String get resumenCambios {
    final partes = <String>[];
    for (final i in ingredientes.where((i) => i.cambio)) {
      final nombre = minuscula(i.ingrediente.nombre);
      if (i.cantidad == 0) {
        partes.add('sin $nombre'.tr);
      } else if (i.cantidad < i.cantidadOriginal) {
        partes.add('menos $nombre'.tr);
      } else {
        partes.add('más $nombre'.tr);
      }
    }
    return enumerar(partes);
  }
}


/// Grupos que pueden crecer para llegar a la proteína de una comida: los
/// que están en el plato por la proteína y se miden en gramos sin problema.
/// El huevo no, que va por unidad.
const gruposQueSubenProteina = {
  ...gruposProteicos,
  'legumbre',
  'yogur',
  'queso',
  'leche-en-polvo',
};

/// Cuánto puede crecer como mucho una fuente de proteína que en la receta
/// es fija: la mitad más, para que el plato siga siendo el mismo.
const topeSubaProteina = 1.5;

/// Ajusta la receta a lo que le toca a esa comida según el perfil: las kcal
/// y, si hay peso cargado, la proteína.
RecetaAjustada ajustarParaPerfil(Receta receta, Perfil perfil, {RecetaPersonalizada? personalizacion}) =>
    ajustarReceta(
      receta,
      metaPorComida(perfil, receta.tipoComida),
      personalizacion: personalizacion,
      metaProteina: metaProteinaPorComida(perfil, receta.tipoComida),
    );

/// Adapta las cantidades de los ingredientes para acercar la receta a
/// [meta] kcal por porción y, si se pasa [metaProteina], a esos gramos de
/// proteína.
///
/// - Para BAJAR calorías recorta primero los ingredientes más densos
///   (aceite, cereales…), cada uno hasta su mínimo, hasta llegar a la meta.
/// - Para SUBIR calorías agranda todos los ajustables en la misma proporción
///   de su margen hasta el máximo, para que el plato quede equilibrado.
/// - Si falta proteína, agranda las fuentes de proteína (pollo, seitán,
///   lentejas, yogur…), primero las que dan más proteína por kcal, hasta
///   su máximo o, si son fijas, hasta la mitad más. Las kcal que suman se
///   sacan de los otros ajustables, así la receta sigue en su meta.
/// - Fuera de eso, los ingredientes no ajustables nunca se tocan.
/// - Si la meta queda fuera de lo posible, devuelve la versión más cercana.
RecetaAjustada ajustarReceta(
  Receta receta,
  double meta, {
  double tolerancia = 0.05,
  RecetaPersonalizada? personalizacion,
  double? metaProteina,
}) {
  final ings = receta.ingredientes;
  final cantidades = [for (final i in ings) i.cantidad];
  final minimos = [for (final i in ings) i.minimo];
  final maximos = [for (final i in ings) i.maximo];

  double kcal() => [for (var k = 0; k < ings.length; k++) cantidades[k] * ings[k].kcalPorUnidad].fold(0, (a, b) => a + b);
  double proteina() =>
      [for (var k = 0; k < ings.length; k++) cantidades[k] * ings[k].proteinaPor100 / 100].fold(0, (a, b) => a + b);

  final ajustables = [
    for (var k = 0; k < ings.length; k++)
      if (ings[k].ajustable && ings[k].kcalPorUnidad > 0) k,
  ];

  _acercarKcal(ings, cantidades, minimos, maximos, ajustables, meta, tolerancia, kcal);

  if (metaProteina != null && metaProteina > 0 && proteina() < metaProteina) {
    // Fuentes de proteína que pueden crecer, la más magra primero.
    final fuentes = [
      for (var k = 0; k < ings.length; k++)
        if (gruposQueSubenProteina.contains(ings[k].alimento.grupo) && ings[k].proteinaPor100 >= 8) k,
    ]..sort((a, b) => _proteinaPorKcal(ings[b]).compareTo(_proteinaPorKcal(ings[a])));
    final subidas = <int>{};
    for (final k in fuentes) {
      final falta = metaProteina - proteina();
      if (falta <= 0) break;
      final ing = ings[k];
      final tope = ing.ajustable ? ing.maximo : ing.cantidad * topeSubaProteina;
      if (tope <= cantidades[k]) continue;
      final suma = (falta / (ing.proteinaPor100 / 100)).clamp(0.0, tope - cantidades[k]);
      cantidades[k] += suma;
      maximos[k] = tope > maximos[k] ? tope : maximos[k];
      // Lo que subió por la proteína no vuelve a bajar por las kcal.
      minimos[k] = cantidades[k];
      subidas.add(k);
    }
    if (subidas.isNotEmpty) {
      // Las kcal de más salen del resto: aceite, cereales, pan…
      final resto = [for (final k in ajustables) if (!subidas.contains(k)) k];
      _acercarKcal(ings, cantidades, minimos, maximos, resto, meta, tolerancia, kcal, soloBajar: true);
      for (final k in subidas) {
        // Al redondear no se pierde lo que se buscó.
        cantidades[k] = _redondearArriba(cantidades[k]).clamp(ings[k].minimo, maximos[k]).toDouble();
      }
    }
  }

  return RecetaAjustada(
    receta: receta,
    ingredientes: [
      for (var k = 0; k < ings.length; k++) IngredienteAjustado(ings[k], cantidades[k]),
    ],
    meta: meta,
    tolerancia: tolerancia,
    personalizacion: personalizacion,
    metaProteina: metaProteina,
  );
}

double _proteinaPorKcal(Ingrediente i) => i.kcalPor100 <= 0 ? double.infinity : i.proteinaPor100 / i.kcalPor100;

/// Mueve los ingredientes [indices] hacia [meta] kcal (ver [ajustarReceta]).
void _acercarKcal(
  List<Ingrediente> ings,
  List<double> cantidades,
  List<double> minimos,
  List<double> maximos,
  List<int> indices,
  double meta,
  double tolerancia,
  double Function() kcal, {
  bool soloBajar = false,
}) {
  var diferencia = meta - kcal();
  if (diferencia.abs() <= tolerancia * meta) return;
  if (diferencia > 0 && soloBajar) return;

  if (diferencia < 0) {
    final orden = [...indices]..sort((a, b) => ings[b].kcalPorUnidad.compareTo(ings[a].kcalPorUnidad));
    for (final k in orden) {
      if (diferencia >= 0) break;
      final ing = ings[k];
      final recortable = (cantidades[k] - minimos[k]) * ing.kcalPorUnidad;
      if (recortable <= 0) continue;
      final recorte = recortable < -diferencia ? recortable : -diferencia;
      cantidades[k] -= recorte / ing.kcalPorUnidad;
      diferencia += recorte;
    }
  } else {
    final margen = indices.fold<double>(0, (s, k) => s + (maximos[k] - cantidades[k]) * ings[k].kcalPorUnidad);
    if (margen > 0) {
      final t = (diferencia / margen).clamp(0.0, 1.0);
      for (final k in indices) {
        cantidades[k] += t * (maximos[k] - cantidades[k]);
      }
    }
  }

  for (final k in indices) {
    cantidades[k] = _redondear(cantidades[k]).clamp(minimos[k], maximos[k]).toDouble();
  }
}

/// Redondea a cantidades que se pueden medir en la cocina.
double _redondear(double cantidad) =>
    cantidad >= 20 ? (cantidad / 5).round() * 5.0 : cantidad.roundToDouble();

/// Como [_redondear], pero sin quedar por debajo.
double _redondearArriba(double cantidad) =>
    cantidad >= 20 ? (cantidad / 5).ceil() * 5.0 : cantidad.ceilToDouble();
