import '../models/ingrediente.dart';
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
  });

  /// La receta sobre la que se ajustó (ya personalizada, si hubo cambios).
  final Receta receta;

  /// Lo que se cambió por preferencias antes de ajustar, si algo.
  final RecetaPersonalizada? personalizacion;
  final List<IngredienteAjustado> ingredientes;
  final double meta;
  final double tolerancia;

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


/// Adapta las cantidades de los ingredientes ajustables para acercar la
/// receta a [meta] kcal por porción.
///
/// - Para BAJAR calorías recorta primero los ingredientes más densos
///   (aceite, cereales…), cada uno hasta su mínimo, hasta llegar a la meta.
/// - Para SUBIR calorías agranda todos los ajustables en la misma proporción
///   de su margen hasta el máximo, para que el plato quede equilibrado.
/// - Los ingredientes no ajustables (p. ej. la proteína) nunca se tocan.
/// - Si la meta queda fuera de lo posible, devuelve la versión más cercana.
RecetaAjustada ajustarReceta(
  Receta receta,
  double meta, {
  double tolerancia = 0.05,
  RecetaPersonalizada? personalizacion,
}) {
  final cantidades = [for (final i in receta.ingredientes) i.cantidad];
  var diferencia = meta - receta.kcal;

  if (diferencia.abs() > tolerancia * meta) {
    final ajustables = [
      for (var k = 0; k < receta.ingredientes.length; k++)
        if (receta.ingredientes[k].ajustable &&
            receta.ingredientes[k].kcalPorUnidad > 0)
          k,
    ];

    if (diferencia < 0) {
      ajustables.sort((a, b) => receta.ingredientes[b].kcalPorUnidad
          .compareTo(receta.ingredientes[a].kcalPorUnidad));
      for (final k in ajustables) {
        if (diferencia >= 0) break;
        final ing = receta.ingredientes[k];
        final recortable = (cantidades[k] - ing.minimo) * ing.kcalPorUnidad;
        if (recortable <= 0) continue;
        final recorte = recortable < -diferencia ? recortable : -diferencia;
        cantidades[k] -= recorte / ing.kcalPorUnidad;
        diferencia += recorte;
      }
    } else {
      final margen = ajustables.fold<double>(
        0,
        (s, k) =>
            s +
            (receta.ingredientes[k].maximo - cantidades[k]) *
                receta.ingredientes[k].kcalPorUnidad,
      );
      if (margen > 0) {
        final t = (diferencia / margen).clamp(0.0, 1.0);
        for (final k in ajustables) {
          final ing = receta.ingredientes[k];
          cantidades[k] += t * (ing.maximo - cantidades[k]);
        }
      }
    }

    for (final k in ajustables) {
      final ing = receta.ingredientes[k];
      cantidades[k] =
          _redondear(cantidades[k]).clamp(ing.minimo, ing.maximo).toDouble();
    }
  }

  return RecetaAjustada(
    receta: receta,
    ingredientes: [
      for (var k = 0; k < receta.ingredientes.length; k++)
        IngredienteAjustado(receta.ingredientes[k], cantidades[k]),
    ],
    meta: meta,
    tolerancia: tolerancia,
    personalizacion: personalizacion,
  );
}

/// Redondea a cantidades que se pueden medir en la cocina.
double _redondear(double cantidad) =>
    cantidad >= 20 ? (cantidad / 5).round() * 5.0 : cantidad.roundToDouble();
