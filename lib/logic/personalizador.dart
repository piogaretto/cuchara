import '../models/alimento.dart';
import '../models/ingrediente.dart';
import '../models/preferencias.dart';
import 'a_gusto.dart';
import 'necesidades.dart';
import '../models/receta.dart';
import 'pasos.dart';
import 'texto.dart';
import '../l10n/traducir.dart';
import '../models/pais.dart';

/// Un ingrediente que se cambió o se sacó por una preferencia, o que se
/// cambió por otro más barato para entrar en el presupuesto.
class CambioPorPreferencia {
  const CambioPorPreferencia({required this.original, required this.nuevo, required this.motivo}) : enCasa = false;

  /// Cambio por precio: [nuevo] es del mismo grupo, en la cantidad que da
  /// las mismas calorías.
  const CambioPorPreferencia.porPrecio({required this.original, required Ingrediente this.nuevo})
      : motivo = null,
        enCasa = false;

  /// Cambio por lo que hay en casa ("Con lo que tengo").
  const CambioPorPreferencia.enCasa({required this.original, required Ingrediente this.nuevo})
      : motivo = null,
        enCasa = true;

  final Ingrediente original;

  /// null: el ingrediente se sacó.
  final Ingrediente? nuevo;

  /// null si el cambio fue por precio o por lo que hay en casa.
  final Motivo? motivo;
  final bool enCasa;

  bool get quitado => nuevo == null;
  bool get porPrecio => motivo == null && !enCasa;

  /// Pesos que se ahorran por porción (solo tiene sentido si es por precio).
  double get ahorro => original.costo - (nuevo?.costo ?? 0);
}

/// La receta después de aplicar lo que la persona no come.
class RecetaPersonalizada {
  const RecetaPersonalizada({
    required this.original,
    required this.receta,
    required this.cambios,
    required this.bloqueantes,
    this.presupuesto,
    this._porNecesidad = false,
  });

  final Receta original;
  final bool _porNecesidad;

  /// Pesos para una porción de esta comida, si la persona cargó un
  /// presupuesto.
  final double? presupuesto;

  /// La receta con los reemplazos hechos y los opcionales evitados fuera.
  final Receta receta;
  final List<CambioPorPreferencia> cambios;

  /// Ingredientes que la persona evita, que la receta necesita y que no
  /// tienen reemplazo elegido. Si hay alguno, la receta no se ofrece.
  final List<Ingrediente> bloqueantes;

  bool get disponible => bloqueantes.isEmpty;

  /// No está disponible por las necesidades de la persona, no por algo que
  /// marcó ella.
  bool get bloqueadaPorNecesidad => _porNecesidad;
  bool get fuePersonalizada => cambios.isNotEmpty;
  bool get fueAbaratada => cambios.any((c) => c.porPrecio);

  /// "bebida de almendras en vez de leche descremada y sin miel".
  String get resumen => enumerar([
        for (final c in cambios)
          c.quitado
              ? 'sin ${minuscula(c.original.nombre)}'.tr
              : '${minuscula(c.nuevo!.nombre)} en vez de ${minuscula(c.original.nombre)}'.tr,
      ]);

  /// Busca qué pasó con un ingrediente de la receta original.
  CambioPorPreferencia? cambioDe(Ingrediente original) {
    for (final c in cambios) {
      if (identical(c.original, original)) return c;
    }
    return null;
  }
}

/// Aplica las [preferencias] a una receta:
///
/// - Con reemplazo elegido a mano, se usa ese alimento si es del mismo grupo
///   y la persona no lo evita también.
/// - Si no, salvo que la persona pidió no reemplazarlo, la app elige el
///   reemplazo del mismo grupo que mejor encaja en esta receta
///   ([reemplazoAutomatico]).
/// - Sin reemplazo posible, un ingrediente opcional se saca y uno que la
///   receta necesita la deja bloqueada.
///
/// Con [presupuesto] (pesos por porción), si la receta sale más cara se
/// cambian ingredientes por otros del mismo grupo más baratos (pollo por soja
/// texturizada, arroz integral por blanco…) hasta que entre o no haya más
/// cambios posibles. Con un presupuesto holgado no se toca nada.
///
/// [apuntarA] baja el precio al que se apunta al abaratar, sin cambiar el
/// presupuesto de la comida: lo usa [adaptarParaPerfil] cuando la receta,
/// una vez ajustada, sale más cara que la base.
///
/// [enCasa] son los cambios elegidos en "Con lo que tengo" (id original → id
/// del que hay). Con eso no se abarata: lo más barato es lo que ya se tiene.
RecetaPersonalizada personalizar(
  Receta receta,
  Preferencias preferencias,
  Catalogo catalogo, {
  double? presupuesto,
  double? apuntarA,
  Map<String, String>? enCasa,
}) {
  if (enCasa != null) presupuesto = null;
  final ingredientes = <Ingrediente>[];
  final cambios = <CambioPorPreferencia>[];
  final bloqueantes = <Ingrediente>[];
  final lugar = LugarEnReceta(receta);

  for (final ing in receta.ingredientes) {
    final tiene = enCasa == null ? null : catalogo.buscar(enCasa[ing.alimento.id] ?? '');
    if (tiene != null && !ing.fijo && !preferencias.containsKey(tiene.id) && tiene.grupo == ing.alimento.grupo) {
      final nuevo = ing.equivalenteCon(tiene);
      ingredientes.add(nuevo);
      cambios.add(CambioPorPreferencia.enCasa(original: ing, nuevo: nuevo));
      continue;
    }
    final pref = preferencias[ing.alimento.id];
    if (pref == null) {
      ingredientes.add(ing);
      continue;
    }
    final manual = reemplazoValido(ing.alimento, pref, preferencias, catalogo, lugar: lugar.de(ing));
    // Por una necesidad solo se cambia lo que no hace al plato: a un
    // vegetariano se le ofrecen recetas sin carne, no un asado de tofu.
    final porNecesidad = pref.motivo == Motivo.necesidad;
    var nuevo = ing.fijo || (porNecesidad && !cambiablePorNecesidad(ing))
        ? null
        : manual != null
            ? ing.conAlimento(manual)
            : pref.sinReemplazo
                ? null
                : reemplazoAutomatico(ing, preferencias, catalogo,
                    conPresupuesto: presupuesto != null, lugar: lugar.de(ing));
    if (nuevo != null && porNecesidad && !_sigueSiendo(receta.titulo, ing, nuevo)) nuevo = null;
    if (nuevo != null) {
      ingredientes.add(nuevo);
      cambios.add(CambioPorPreferencia(original: ing, nuevo: nuevo, motivo: pref.motivo));
    } else if (ing.opcional) {
      cambios.add(CambioPorPreferencia(original: ing, nuevo: null, motivo: pref.motivo));
    } else {
      ingredientes.add(ing);
      bloqueantes.add(ing);
    }
  }

  // Lo que los pasos piden sin que esté en la lista también cuenta para quien
  // no puede comerlo. Si solo no le gusta, no se pierde la receta.
  final aGusto = preferencias[alergenoAGusto];
  if (aGusto != null && aGusto.motivo != Motivo.noMeGusta && aGusto.reemplazoId == null && nombraAlergenoAGusto(receta)) {
    bloqueantes.add(Ingrediente(alimento: catalogo.obtener(alergenoAGusto), cantidad: 0));
  }

  if (presupuesto != null && bloqueantes.isEmpty) {
    _abaratar(ingredientes, cambios, apuntarA ?? presupuesto, preferencias, catalogo, receta.titulo, lugar);
  }

  return RecetaPersonalizada(
    original: receta,
    receta: cambios.isEmpty ? receta : receta.conIngredientes(ingredientes),
    cambios: cambios,
    bloqueantes: bloqueantes,
    presupuesto: presupuesto,
    porNecesidad: bloqueantes.any((i) => preferencias[i.alimento.id]?.motivo == Motivo.necesidad),
  );
}

/// Palabras de un título, también en singular ("zapallitos" → "zapallito").
Set<String> palabrasDe(String titulo) => {
      for (final p in normalizar(titulo).split(RegExp('[^a-z]+')))
        if (p.length > 2) ...[p, p.replaceFirst(RegExp(r'e?s$'), ''), p.replaceFirst(RegExp(r's$'), '')],
    };

String _primeraPalabra(Ingrediente i) => normalizar(i.alimento.nombre).split(RegExp('[^a-z]+')).first;

/// Si con [nuevo] la receta sigue siendo la que dice el título: los fideos
/// de arroz siguen siendo "Fideos con…", el queso crema de una "Tarta de
/// ricota" no.
bool _sigueSiendo(String titulo, Ingrediente ing, Ingrediente nuevo) =>
    !palabrasDe(titulo).contains(_primeraPalabra(ing)) || _primeraPalabra(ing) == _primeraPalabra(nuevo);

/// Ahorro mínimo por porción para que valga la pena cambiar: 2 pesos
/// uruguayos, pasados a la moneda del país.
double get _ahorroMinimo => 2.0 * paisActual.factor;

/// Cambia, de a uno, ingredientes por otros más baratos de su grupo hasta
/// que la porción cueste [presupuesto] o menos. En cada paso, si algún
/// cambio solo ya alcanza, elige el que menos se aleja de la receta (el de
/// menor ahorro: con un presupuesto medio, pollo entero antes que soja); si
/// ninguno alcanza, el que más ahorra. No toca lo que ya cambió una
/// preferencia ni usa alimentos que la persona evita.
///
/// Para que el plato siga siendo el que dice el nombre, no cambia lo que
/// está en el título (los fideos de "Fideos con boloñesa", la banana de
/// "Avena con cacao y banana"), salvo la proteína principal, que se cambia
/// por la misma proteína (pollo por soja) y es lo que más ahorra.
void _abaratar(
  List<Ingrediente> ingredientes,
  List<CambioPorPreferencia> cambios,
  double presupuesto,
  Preferencias preferencias,
  Catalogo catalogo,
  String titulo,
  LugarEnReceta lugar,
) {
  final tocados = {for (final c in cambios) c.nuevo?.alimento.id};
  final enTitulo = palabrasDe(titulo);
  bool daNombre(Ingrediente i) =>
      !gruposProteicos.contains(i.alimento.grupo) &&
      enTitulo.contains(_primeraPalabra(i));
  // El gluten amasado con harina es la masa (pan proteico, pizza): con soja
  // texturizada no leva ni se estira.
  final hayMasa = ingredientes.any((i) => i.alimento.grupo == 'harina');
  bool esMasa(Ingrediente i) => hayMasa && i.alimento.id == 'gluten-trigo';
  double costo() => ingredientes.fold(0, (s, i) => s + i.costo);

  while (costo() > presupuesto) {
    final falta = costo() - presupuesto;
    (int, Ingrediente, double)? alcanza;
    (int, Ingrediente, double)? mayor;
    for (var k = 0; k < ingredientes.length; k++) {
      final ing = ingredientes[k];
      if (ing.fijo ||
          tocados.contains(ing.alimento.id) ||
          ing.alimento.precioPorKg == null ||
          daNombre(ing) ||
          esMasa(ing)) {
        continue;
      }
      final aca = lugar.de(ing);
      for (final alt in catalogo.alternativas(ing.alimento.id, cualquierForma: aca.cualquierForma, formas: aca.formas)) {
        if (alt.precioPorKg == null || preferencias.containsKey(alt.id)) continue;
        if (aca.ocupados.contains(alt.id) || ingredientes.any((i) => i.alimento.id == alt.id)) continue;
        final nuevo = ing.equivalenteCon(alt);
        // Más barato, pero no a costa de volver la receta más pesada
        // (leche entera en vez de descremada).
        if (nuevo.kcal > ing.kcal * 1.25 + 5) continue;
        final ahorro = ing.costo - nuevo.costo;
        if (ahorro < _ahorroMinimo) continue;
        if (ahorro >= falta && (alcanza == null || ahorro < alcanza.$3)) alcanza = (k, nuevo, ahorro);
        if (mayor == null || ahorro > mayor.$3) mayor = (k, nuevo, ahorro);
      }
    }
    final elegido = alcanza ?? mayor;
    if (elegido == null) break;
    final (k, nuevo, _) = elegido;
    cambios.add(CambioPorPreferencia.porPrecio(original: ingredientes[k], nuevo: nuevo));
    tocados.add(nuevo.alimento.id);
    ingredientes[k] = nuevo;
  }
}

/// El alimento del mismo grupo que mejor cumple el papel de [ing] en la
/// receta, en la cantidad equivalente ([Ingrediente.equivalenteCon]): el que
/// menos cambia la proteína y las calorías de ese ingrediente, y entre
/// parecidos, el más barato (con presupuesto, el precio pesa más). Nunca
/// uno que la persona también evita. null si no hay ninguno.
Ingrediente? reemplazoAutomatico(
  Ingrediente ing,
  Preferencias preferencias,
  Catalogo catalogo, {
  bool conPresupuesto = false,
  Lugar lugar = const Lugar(),
}) {
  double prote(Ingrediente i) => i.cantidad * i.proteinaPor100 / 100;
  (Ingrediente, double)? mejor;
  for (final alt in catalogo.alternativas(ing.alimento.id, cualquierForma: lugar.cualquierForma, formas: lugar.formas)) {
    if (preferencias.containsKey(alt.id) || lugar.ocupados.contains(alt.id)) continue;
    final nuevo = ing.equivalenteCon(alt);
    final dKcal = (nuevo.kcal - ing.kcal).abs() / (ing.kcal < 20 ? 20 : ing.kcal);
    final dProte = (prote(nuevo) - prote(ing)).abs() / (prote(ing) < 5 ? 5 : prote(ing));
    final base = ing.costo <= 0 ? 1.0 : ing.costo;
    final dCosto = (nuevo.costo - ing.costo) / base;
    final puntaje = dKcal + dProte + (conPresupuesto ? 1.0 : 0.3) * dCosto;
    if (mejor == null || puntaje < mejor.$2) mejor = (nuevo, puntaje);
  }
  return mejor?.$1;
}

/// El reemplazo elegido para [alimento], si todavía tiene sentido usarlo.
Alimento? reemplazoValido(
  Alimento alimento,
  PreferenciaAlimento pref,
  Preferencias preferencias,
  Catalogo catalogo, {
  Lugar lugar = const Lugar(),
}) {
  final id = pref.reemplazoId;
  if (id == null) return null;
  final otro = catalogo.buscar(id);
  if (otro == null ||
      otro.grupo != alimento.grupo ||
      otro.unidad != alimento.unidad ||
      !lugar.admite(alimento, otro) ||
      lugar.ocupados.contains(otro.id) ||
      preferencias.containsKey(otro.id)) {
    return null;
  }
  return otro;
}

/// Qué reemplazos admite un ingrediente en su receta.
class Lugar {
  const Lugar({this.ocupados = const {}, this.cualquierForma = false, this.formas});

  /// Alimentos que la receta ya trae: usarlos de reemplazo repetiría un
  /// ingrediente ("la papa y la papa").
  final Set<String> ocupados;

  /// Si la receta tiene pasos para cualquier reemplazo (`{sino id}`).
  final bool cualquierForma;

  /// Las formas de alimento que la receta sabe cocinar ahí; null, la del
  /// original.
  final Set<String>? formas;

  bool admite(Alimento original, Alimento otro) =>
      cualquierForma || (formas ?? {original.forma}).contains(otro.forma);
}

class LugarEnReceta {
  LugarEnReceta(this._receta) : _ocupados = {for (final i in _receta.ingredientes) i.alimento.id};

  final Receta _receta;
  final Set<String> _ocupados;

  Lugar de(Ingrediente ing) {
    final formas = formasAdmitidas(_receta.pasos, ing);
    return Lugar(ocupados: _ocupados, cualquierForma: formas == null, formas: formas);
  }
}
