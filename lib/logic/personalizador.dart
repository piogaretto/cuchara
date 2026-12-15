import '../models/alimento.dart';
import '../models/ingrediente.dart';
import '../models/preferencias.dart';
import '../models/receta.dart';
import 'texto.dart';

/// Un ingrediente que se cambió o se sacó por una preferencia, o que se
/// cambió por otro más barato para entrar en el presupuesto.
class CambioPorPreferencia {
  const CambioPorPreferencia({required this.original, required this.nuevo, required this.motivo});

  /// Cambio por precio: [nuevo] es del mismo grupo, en la cantidad que da
  /// las mismas calorías.
  const CambioPorPreferencia.porPrecio({required this.original, required Ingrediente this.nuevo})
      : motivo = null;

  final Ingrediente original;

  /// null: el ingrediente se sacó.
  final Ingrediente? nuevo;

  /// null si el cambio fue por precio.
  final Motivo? motivo;

  bool get quitado => nuevo == null;
  bool get porPrecio => motivo == null;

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
  });

  final Receta original;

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
  bool get fuePersonalizada => cambios.isNotEmpty;
  bool get fueAbaratada => cambios.any((c) => c.porPrecio);

  /// "bebida de almendras en vez de leche descremada y sin miel".
  String get resumen => enumerar([
        for (final c in cambios)
          c.quitado
              ? 'sin ${minuscula(c.original.nombre)}'
              : '${minuscula(c.nuevo!.nombre)} en vez de ${minuscula(c.original.nombre)}',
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
/// - Con reemplazo elegido, se usa ese alimento si es del mismo grupo y la
///   persona no lo evita también; si no, se trata como "evitar".
/// - Al evitar un ingrediente opcional, se saca.
/// - Al evitar uno que la receta necesita, la receta queda bloqueada.
///
/// Con [presupuesto] (pesos por porción), si la receta sale más cara se
/// cambian ingredientes por otros del mismo grupo más baratos (pollo por soja
/// texturizada, arroz integral por blanco…) hasta que entre o no haya más
/// cambios posibles. Con un presupuesto holgado no se toca nada.
RecetaPersonalizada personalizar(
  Receta receta,
  Preferencias preferencias,
  Catalogo catalogo, {
  double? presupuesto,
}) {
  final ingredientes = <Ingrediente>[];
  final cambios = <CambioPorPreferencia>[];
  final bloqueantes = <Ingrediente>[];

  for (final ing in receta.ingredientes) {
    final pref = preferencias[ing.alimento.id];
    if (pref == null) {
      ingredientes.add(ing);
      continue;
    }
    final reemplazo = reemplazoValido(ing.alimento, pref, preferencias, catalogo);
    if (reemplazo != null) {
      final nuevo = ing.conAlimento(reemplazo);
      ingredientes.add(nuevo);
      cambios.add(CambioPorPreferencia(original: ing, nuevo: nuevo, motivo: pref.motivo));
    } else if (ing.opcional) {
      cambios.add(CambioPorPreferencia(original: ing, nuevo: null, motivo: pref.motivo));
    } else {
      ingredientes.add(ing);
      bloqueantes.add(ing);
    }
  }

  if (presupuesto != null && bloqueantes.isEmpty) {
    _abaratar(ingredientes, cambios, presupuesto, preferencias, catalogo);
  }

  return RecetaPersonalizada(
    original: receta,
    receta: cambios.isEmpty ? receta : receta.conIngredientes(ingredientes),
    cambios: cambios,
    bloqueantes: bloqueantes,
    presupuesto: presupuesto,
  );
}

/// Ahorro mínimo, en pesos por porción, para que valga la pena cambiar.
const _ahorroMinimo = 2.0;

/// Cambia, de a uno, ingredientes por otros más baratos de su grupo hasta
/// que la porción cueste [presupuesto] o menos. En cada paso, si algún
/// cambio solo ya alcanza, elige el que menos se aleja de la receta (el de
/// menor ahorro: con un presupuesto medio, pollo entero antes que soja); si
/// ninguno alcanza, el que más ahorra. No toca lo que ya cambió una
/// preferencia ni usa alimentos que la persona evita.
void _abaratar(
  List<Ingrediente> ingredientes,
  List<CambioPorPreferencia> cambios,
  double presupuesto,
  Preferencias preferencias,
  Catalogo catalogo,
) {
  final tocados = {for (final c in cambios) c.nuevo?.alimento.id};
  double costo() => ingredientes.fold(0, (s, i) => s + i.costo);

  while (costo() > presupuesto) {
    final falta = costo() - presupuesto;
    (int, Ingrediente, double)? alcanza;
    (int, Ingrediente, double)? mayor;
    for (var k = 0; k < ingredientes.length; k++) {
      final ing = ingredientes[k];
      if (tocados.contains(ing.alimento.id) || ing.alimento.precioPorKg == null) continue;
      for (final alt in catalogo.alternativas(ing.alimento.id)) {
        if (alt.precioPorKg == null || preferencias.containsKey(alt.id)) continue;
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

/// El reemplazo elegido para [alimento], si todavía tiene sentido usarlo.
Alimento? reemplazoValido(
  Alimento alimento,
  PreferenciaAlimento pref,
  Preferencias preferencias,
  Catalogo catalogo,
) {
  final id = pref.reemplazoId;
  if (id == null) return null;
  final otro = catalogo.buscar(id);
  if (otro == null ||
      otro.grupo != alimento.grupo ||
      otro.unidad != alimento.unidad ||
      preferencias.containsKey(otro.id)) {
    return null;
  }
  return otro;
}
