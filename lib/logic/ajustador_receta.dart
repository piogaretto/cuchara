import '../models/alimento.dart';
import '../models/ingrediente.dart';
import '../models/perfil.dart';
import '../models/preferencias.dart';
import 'calculo_calorico.dart';
import 'macros.dart';
import 'necesidades.dart';
import '../models/receta.dart';
import 'personalizador.dart';
import 'presupuesto.dart';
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
    this.desajuste = 0,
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

  /// Cuánto se aleja de lo que la persona necesita además de las kcal y la
  /// proteína: poco sodio, mucho hierro… (ver [desajusteNecesidades]).
  final double desajuste;

  double get kcalOriginal => receta.kcal;
  double get kcal => ingredientes.fold(0, (s, i) => s + i.kcal);
  double get proteina => ingredientes.fold(0, (s, i) => s + i.proteina);
  double get carbohidratos => ingredientes.fold(0, (s, i) => s + i.carbohidratos);
  double get grasa => ingredientes.fold(0, (s, i) => s + i.grasa);

  /// Pesos que cuesta una porción tal como queda.
  double get costo => ingredientes.fold(0, (s, i) => s + i.costo);

  /// Se pasa de lo que la persona quiere gastar en esta comida (con un 10 %
  /// de margen, porque los precios son aproximados).
  bool get excedePresupuesto => excesoPresupuesto > 0;

  /// Cuánto se pasa del presupuesto de la comida, más allá del 10 % de
  /// margen: 0 si entra, 0,5 si cuesta la mitad más que eso.
  double get excesoPresupuesto {
    final p = personalizacion?.presupuesto;
    if (p == null || p <= 0) return 0;
    final exceso = costo / (p * 1.1) - 1;
    return exceso > 0.001 ? exceso : 0;
  }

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

  /// Qué tan buena opción es para esta comida, mirando las tres cosas: las
  /// kcal, la proteína y el presupuesto. 0 = perfecta. Pasarse del
  /// presupuesto pesa el doble: si cuesta un 25 % más de lo que entra, es
  /// como si le faltara la mitad de la proteína.
  ///
  /// Lo que necesita por su salud o su día a día se suma aparte.
  double get puntaje => encaje + 2 * excesoPresupuesto + desajuste;

  RecetaAjustada _conDesajuste(double d) => RecetaAjustada(
        receta: receta,
        ingredientes: ingredientes,
        meta: meta,
        tolerancia: tolerancia,
        personalizacion: personalizacion,
        metaProteina: metaProteina,
        desajuste: d,
      );

  /// Llega a las kcal y a la proteína de la comida.
  bool get alcanzoMetas => alcanzoMeta && alcanzoProteina;
  bool get fueAjustada => ingredientes.any((i) => i.cambio);

  /// Qué se tocó, en palabras: "menos granola y sin miel".
  String get resumenCambios {
    final partes = <String>[];
    for (final i in ingredientes.where((i) => i.cambio)) {
      final nombre = minuscula(i.ingrediente.nombre);
      if (i.cantidadOriginal == 0) {
        partes.add('con $nombre'.tr);
      } else if (i.cantidad == 0) {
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

/// Un refuerzo de proteína: un ingrediente opcional que en la receta va en
/// 0 (la proteína de soja de la avena, el gluten del pan) y que solo se
/// suma si a la comida le falta proteína, hasta su máximo. Sirve sobre todo
/// con poco presupuesto, cuando lo que entra son las recetas baratas, que
/// suelen quedarse cortas de proteína.
bool esRefuerzo(Ingrediente i) => i.opcional && i.ajustable && i.cantidad == 0 && i.maximo > 0;

/// Cuánto puede alejarse una receta de las kcal y la proteína de la comida
/// (en [RecetaAjustada.encaje]) para entrar en el presupuesto.
const _margenAlAbaratar = 0.05;

/// La receta lista para esa comida: con lo que la persona no come
/// cambiado, ajustada a las kcal y la proteína ([meta] o, sin eso, la
/// normal del perfil) y, si cargó presupuesto, dentro de él.
///
/// Abaratar se hace sobre la receta base, pero ajustar puede agrandar las
/// cantidades (más proteína, más kcal) y volver a pasarla del presupuesto.
/// Entonces, si la versión ajustada se pasa, se vuelve a abaratar apuntando
/// más abajo, en proporción, y se ajusta de nuevo, mientras mejore y no se
/// aleje de las metas ([_margenAlAbaratar]). Así una
/// receta con pollo que queda cara al subir la proteína pasa a soja o
/// gluten, con la misma proteína, y entra.
RecetaAjustada adaptarParaPerfil(
  Receta receta,
  Perfil perfil, {
  required Preferencias preferencias,
  required Catalogo catalogo,
  MetaComida? meta,
  TipoComida? comida,
  Map<String, String>? enCasa,
}) {
  final tipo = receta.tipoComida;
  // [comida]: si se va a comer en otra, apunta a la meta de esa.
  final va = comida ?? tipo;
  final m = meta ?? MetaComida(metaPorComida(perfil, va), metaProteinaPorComida(perfil, va));
  final presupuesto = enCasa != null ? null : presupuestoPorComida(perfil, tipo);
  RecetaAjustada adaptar(double? apuntarA) {
    final p = personalizar(receta, preferencias, catalogo, presupuesto: presupuesto, apuntarA: apuntarA, enCasa: enCasa);
    final a = ajustarReceta(p.receta, m.kcal, metaProteina: m.proteina, personalizacion: p);
    final d = desajusteNecesidades(receta, [for (final i in a.ingredientes) (i.ingrediente.alimento, i.cantidad)], perfil);
    return d == 0 ? a : a._conDesajuste(d);
  }

  var a = adaptar(null);
  if (presupuesto == null || presupuesto <= 0 || !a.personalizacion!.disponible) return a;
  final tope = a.encaje + _margenAlAbaratar;
  var apuntar = presupuesto;
  for (var i = 0; i < 4 && a.costo > presupuesto; i++) {
    apuntar *= presupuesto / a.costo;
    final otra = adaptar(apuntar);
    if (otra.puntaje >= a.puntaje - 0.001 || otra.encaje > tope) break;
    a = otra;
  }
  return a;
}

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

  // Los refuerzos de proteína no se mueven por las kcal: solo por la
  // proteína, más abajo.
  final ajustables = [
    for (var k = 0; k < ings.length; k++)
      if (ings[k].ajustable && ings[k].kcalPorUnidad > 0 && !esRefuerzo(ings[k])) k,
  ];

  _acercarKcal(ings, cantidades, minimos, maximos, ajustables, meta, tolerancia, kcal);

  if (metaProteina != null && metaProteina > 0 && proteina() < metaProteina) {
    // Fuentes de proteína que pueden crecer, la más magra primero. Los
    // refuerzos, al final: primero se agranda lo que la receta ya tiene.
    bool fuente(Ingrediente i) => gruposQueSubenProteina.contains(i.alimento.grupo) && i.proteinaPor100 >= 8;
    int masMagra(int a, int b) => _proteinaPorKcal(ings[b]).compareTo(_proteinaPorKcal(ings[a]));
    final fuentes = [
      ...[for (var k = 0; k < ings.length; k++) if (fuente(ings[k]) && !esRefuerzo(ings[k])) k]..sort(masMagra),
      ...[for (var k = 0; k < ings.length; k++) if (fuente(ings[k]) && esRefuerzo(ings[k])) k]..sort(masMagra),
    ];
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

/// Entre qué recetas sortean los dados de una comida: las que encajan casi
/// tan bien como la mejor (hasta 0,10 más de [RecetaAjustada.puntaje], o sea
/// a lo sumo un 10 % lejos de las kcal, de la proteína o del presupuesto),
/// y al menos las 3 primeras, para que los dados siempre tengan algo
/// distinto que mostrar. [ordenadas] viene de la mejor a la peor.
List<RecetaAjustada> paraSortear(List<RecetaAjustada> ordenadas) {
  if (ordenadas.length <= 3) return ordenadas;
  final tope = ordenadas.first.puntaje + 0.10;
  final buenas = ordenadas.where((a) => a.puntaje <= tope).toList();
  return buenas.length >= 3 ? buenas : ordenadas.take(3).toList();
}
