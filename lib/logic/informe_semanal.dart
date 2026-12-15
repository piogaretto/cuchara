import '../models/perfil.dart';
import 'analisis_dia.dart';
import 'nutrientes.dart';

/// Un día de la semana en el informe.
class DiaDelInforme {
  const DiaDelInforme({required this.fecha, required this.kcal, required this.registrado});

  final DateTime fecha;
  final double kcal;

  /// Si la persona anotó algo ese día. Los días sin nada no cuentan para
  /// los promedios: no comer nada y no anotar no son lo mismo.
  final bool registrado;
}

class InformeSemanal {
  const InformeSemanal({required this.dias, required this.promedios, required this.metaKcal});

  final List<DiaDelInforme> dias;

  /// El promedio por día registrado de cada nutriente, contra lo que se
  /// necesita en un día. Vacío si no hay días registrados.
  final List<ResultadoNutriente> promedios;

  final double metaKcal;

  int get diasRegistrados => dias.where((d) => d.registrado).length;

  double get kcalPromedio {
    final r = dias.where((d) => d.registrado);
    return r.isEmpty ? 0 : r.fold<double>(0, (s, d) => s + d.kcal) / r.length;
  }

  /// Lo que hay que alcanzar y quedó más lejos (por debajo de [umbral]),
  /// de lo que menos se cubrió a lo que más.
  List<ResultadoNutriente> faltantes({double umbral = 0.7, int cuantos = 5}) {
    final r = promedios
        .where((p) => p.meta.tipo == TipoMeta.alcanzar && (p.fraccion ?? 1) < umbral)
        .toList()
      ..sort((a, b) => a.fraccion!.compareTo(b.fraccion!));
    return r.take(cuantos).toList();
  }

  /// Límites o máximos tolerables que se pasaron en promedio. Lo que
  /// conviene evitar del todo (trans) cuenta desde medio gramo: menos que
  /// eso es lo que traen naturalmente la leche o la carne.
  List<ResultadoNutriente> excesos() => promedios
      .where((p) => p.pasaMaximo || (p.pasaLimite && (p.meta.valor != 0 || p.total >= 0.5)))
      .toList();
}

/// Arma el informe a partir de lo que se comió cada día ([consumosPorDia],
/// en el mismo orden que [fechas]; vacío si ese día no se anotó nada).
InformeSemanal armarInforme(List<DateTime> fechas, List<List<Consumo>> consumosPorDia, Perfil perfil, double metaKcal) {
  final dias = <DiaDelInforme>[];
  final analisis = <List<ResultadoNutriente>>[];
  for (var i = 0; i < fechas.length; i++) {
    final c = consumosPorDia[i];
    dias.add(DiaDelInforme(
      fecha: fechas[i],
      kcal: c.fold<double>(0, (s, x) => s + x.alimento.kcalPor100 * x.cantidad / 100),
      registrado: c.isNotEmpty,
    ));
    if (c.isNotEmpty) analisis.add(analizarDia(c, perfil));
  }
  final promedios = analisis.isEmpty
      ? <ResultadoNutriente>[]
      : [
          for (var j = 0; j < analisis.first.length; j++)
            ResultadoNutriente(
              nutriente: analisis.first[j].nutriente,
              meta: analisis.first[j].meta,
              total: analisis.fold<double>(0, (s, a) => s + a[j].total) / analisis.length,
              sinDato: {for (final a in analisis) ...a[j].sinDato},
            ),
        ];
  return InformeSemanal(dias: dias, promedios: promedios, metaKcal: metaKcal);
}
