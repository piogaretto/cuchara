import '../models/alimento.dart';
import '../models/dia.dart';
import '../models/perfil.dart';
import '../models/preferencias.dart';
import '../models/receta.dart';
import 'ajustador_receta.dart';
import 'macros.dart';
import 'nutrientes.dart';
import 'personalizador.dart';
import 'presupuesto.dart';

/// Una cantidad de un alimento que efectivamente se come.
class Consumo {
  const Consumo(this.alimento, this.cantidad);

  final Alimento alimento;
  final double cantidad;
}

/// Lo que se come en una entrada del día, ya resuelto a alimentos y cantidades.
/// Vacío si la receta o el alimento ya no existen.
List<Consumo> consumosDe(
  EntradaDia entrada, {
  required Map<String, Receta> recetas,
  required Catalogo catalogo,
  required Preferencias preferencias,
  Perfil? perfil,
  Map<TipoComida, MetaComida>? metas,
}) {
  switch (entrada) {
    case EntradaAlimento(:final alimentoId, :final cantidad):
      final a = catalogo.buscar(alimentoId);
      return a == null ? const [] : [Consumo(a, cantidad)];
    case EntradaReceta(:final recetaId, :final porciones, :final paraVos, :final metaKcal, :final metaProteina, :final enCasa):
      final receta = recetas[recetaId];
      if (receta == null) return const [];
      if (paraVos) {
        final p = personalizar(receta, preferencias, catalogo,
            presupuesto: presupuestoPorComida(perfil, receta.tipoComida), enCasa: enCasa);
        if (p.disponible) {
          // Con metas fijas (ya se comió), las de ese momento; si no, la
          // meta de hoy de esa comida o, sin eso, la normal del perfil.
          final meta = metaKcal != null
              ? MetaComida(metaKcal, metaProteina)
              : metas?[entrada.comida ?? receta.tipoComida];
          final ajustada = meta != null && perfil == null
              ? ajustarReceta(p.receta, meta.kcal, metaProteina: meta.proteina)
              : perfil == null
                  ? null
                  : adaptarParaPerfil(receta, perfil, preferencias: preferencias, catalogo: catalogo, meta: meta, comida: entrada.comida, enCasa: enCasa);
          final ingredientes = ajustada == null
              ? [for (final i in p.receta.ingredientes) Consumo(i.alimento, i.cantidad)]
              : [for (final i in ajustada.ingredientes) Consumo(i.ingrediente.alimento, i.cantidad)];
          return [for (final c in ingredientes) Consumo(c.alimento, c.cantidad * porciones)];
        }
      }
      return [for (final i in receta.ingredientes) Consumo(i.alimento, i.cantidad * porciones)];
  }
}

class ResultadoNutriente {
  const ResultadoNutriente({required this.nutriente, required this.total, required this.meta, required this.sinDato});

  final Nutriente nutriente;
  final double total;
  final Meta meta;

  /// Alimentos del día para los que la base de datos no tiene este nutriente:
  /// el total real puede ser algo mayor.
  final Set<String> sinDato;

  /// total / meta. null si no hay valor de referencia.
  double? get fraccion =>
      (meta.valor == null || meta.valor == 0) ? null : total / meta.valor!;

  bool get pasaMaximo => meta.maximo != null && total > meta.maximo!;
  bool get pasaLimite => meta.tipo == TipoMeta.limitar && meta.valor != null && total > meta.valor!;
}

/// Suma todos los nutrientes de lo que se come y los compara con lo que la
/// persona necesita. [perfil] debe tener datos corporales; sin perfil, solo
/// los totales, sin metas.
List<ResultadoNutriente> analizarDia(List<Consumo> consumos, Perfil? perfil) {
  return [
    for (final n in nutrientes)
      () {
        var total = 0.0;
        final sinDato = <String>{};
        for (final c in consumos) {
          if (c.cantidad <= 0) continue;
          for (final clave in n.claves) {
            final v = c.alimento.nutrientes[clave];
            if (v == null) {
              sinDato.add(c.alimento.nombre);
            } else {
              total += v * c.cantidad / 100;
            }
          }
        }
        return ResultadoNutriente(nutriente: n, total: total, meta: perfil == null ? Meta.sinReferencia : n.meta(perfil), sinDato: sinDato);
      }(),
  ];
}
