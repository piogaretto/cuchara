import '../models/alimento.dart';
import '../models/ingrediente.dart';
import '../models/preferencias.dart';
import '../models/receta.dart';
import 'texto.dart';

/// Un ingrediente que se cambió o se sacó por una preferencia.
class CambioPorPreferencia {
  const CambioPorPreferencia({required this.original, required this.nuevo, required this.motivo});

  final Ingrediente original;

  /// null: el ingrediente se sacó.
  final Ingrediente? nuevo;
  final Motivo motivo;

  bool get quitado => nuevo == null;
}

/// La receta después de aplicar lo que la persona no come.
class RecetaPersonalizada {
  const RecetaPersonalizada({
    required this.original,
    required this.receta,
    required this.cambios,
    required this.bloqueantes,
  });

  final Receta original;

  /// La receta con los reemplazos hechos y los opcionales evitados fuera.
  final Receta receta;
  final List<CambioPorPreferencia> cambios;

  /// Ingredientes que la persona evita, que la receta necesita y que no
  /// tienen reemplazo elegido. Si hay alguno, la receta no se ofrece.
  final List<Ingrediente> bloqueantes;

  bool get disponible => bloqueantes.isEmpty;
  bool get fuePersonalizada => cambios.isNotEmpty;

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
RecetaPersonalizada personalizar(
  Receta receta,
  Preferencias preferencias,
  Catalogo catalogo,
) {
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

  return RecetaPersonalizada(
    original: receta,
    receta: cambios.isEmpty ? receta : receta.conIngredientes(ingredientes),
    cambios: cambios,
    bloqueantes: bloqueantes,
  );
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
