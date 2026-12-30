import 'dart:math';

import '../models/diario.dart';
import '../models/perfil.dart';
import '../models/peso.dart';

/// Una pesada por día, de la más vieja a la más nueva. Si ese día hay una
/// anotada a mano, vale esa; si no, la primera de Health Connect (la de la
/// mañana, que es la más comparable de un día a otro).
List<RegistroPeso> unaPorDia(Iterable<RegistroPeso> manuales, Iterable<RegistroPeso> deHealthConnect) {
  final porDia = <String, RegistroPeso>{};
  final hc = deHealthConnect.toList()..sort((a, b) => a.fecha.compareTo(b.fecha));
  for (final r in hc) {
    porDia.putIfAbsent(claveFecha(r.fecha), () => RegistroPeso(fecha: soloFecha(r.fecha), kg: r.kg, origen: r.origen));
  }
  for (final r in manuales) {
    porDia[claveFecha(r.fecha)] = RegistroPeso(fecha: soloFecha(r.fecha), kg: r.kg);
  }
  return porDia.values.toList()..sort((a, b) => a.fecha.compareTo(b.fecha));
}

int _dias(DateTime a, DateTime b) => soloFecha(b).difference(soloFecha(a)).inHours ~/ 24;

/// La tendencia: un promedio móvil que suaviza el agua, la sal y lo que
/// pesa la comida del día (media móvil exponencial, 10 % por día, como en
/// "The Hacker's Diet"). Un día sin pesarse cuenta como un día que pasa.
List<(DateTime, double)> tendencia(List<RegistroPeso> porDia) {
  final salida = <(DateTime, double)>[];
  double? t;
  DateTime? antes;
  for (final r in porDia) {
    if (t == null) {
      t = r.kg;
    } else {
      final a = 1 - pow(0.9, max(1, _dias(antes!, r.fecha)));
      t = t + a * (r.kg - t);
    }
    antes = r.fecha;
    salida.add((r.fecha, t));
  }
  return salida;
}

/// Días que se miran para el ritmo y lo mínimo que hace falta para creerle.
const ventanaRitmo = 21;
const diasMinimosRitmo = 14;
const pesadasMinimasRitmo = 6;

/// Cuántos kilos por semana se está bajando (negativo) o subiendo, por
/// mínimos cuadrados sobre las pesadas de las últimas tres semanas. null si
/// no alcanzan: al menos 6 pesadas en 14 días o más.
double? ritmoSemanal(List<RegistroPeso> porDia, DateTime hoy) {
  final desde = soloFecha(hoy).subtract(const Duration(days: ventanaRitmo));
  final ventana = porDia.where((r) => !r.fecha.isBefore(desde) && !r.fecha.isAfter(hoy)).toList();
  if (ventana.length < pesadasMinimasRitmo) return null;
  if (_dias(ventana.first.fecha, ventana.last.fecha) < diasMinimosRitmo) return null;
  final xs = [for (final r in ventana) _dias(ventana.first.fecha, r.fecha).toDouble()];
  final ys = [for (final r in ventana) r.kg];
  final mx = xs.reduce((a, b) => a + b) / xs.length;
  final my = ys.reduce((a, b) => a + b) / ys.length;
  var num = 0.0, den = 0.0;
  for (var i = 0; i < xs.length; i++) {
    num += (xs[i] - mx) * (ys[i] - my);
    den += (xs[i] - mx) * (xs[i] - mx);
  }
  return den == 0 ? null : num / den * 7;
}

/// El ritmo que se busca, en kg por semana, para el objetivo. Bajar: medio
/// por ciento del peso por semana (cuida el músculo, Helms 2014). Subir: un
/// cuarto, para que sea sobre todo músculo (Iraki 2019). Con otro [ritmo],
/// la mitad o más: hasta 0,75 % bajando y 0,5 % subiendo.
double ritmoBuscado(Objetivo objetivo, double pesoKg, [Ritmo ritmo = Ritmo.normal]) =>
    pesoKg *
    switch ((objetivo, ritmo)) {
      (Objetivo.mantener, _) => 0,
      (Objetivo.bajar, Ritmo.tranquilo) => -0.0025,
      (Objetivo.bajar, Ritmo.normal) => -0.005,
      (Objetivo.bajar, Ritmo.rapido) => -0.0075,
      (Objetivo.subir, Ritmo.tranquilo) => 0.00125,
      (Objetivo.subir, Ritmo.normal) => 0.0025,
      (Objetivo.subir, Ritmo.rapido) => 0.005,
    };

/// kcal que hay entre un kilo de peso de más o de menos (Wishnofsky).
const kcalPorKilo = 7700;

/// Hasta cuánto se corrige la meta en total y en una semana.
const ajusteMaximo = 500.0;
const pasoMaximo = 200.0;

/// Por debajo de esto no se baja la meta de un día sin entrenar.
const metaMinima = 1200.0;

/// El ajuste nuevo de la meta (kcal por día) después de una semana más.
///
/// Si se baja (o sube) más lento de lo buscado, la meta baja (o sube); si
/// va más rápido, al revés. Se corrige la mitad de la diferencia por
/// semana, que la balanza tarda en mostrar los cambios y no conviene
/// sobrerreaccionar. Una diferencia chica (0,15 % del peso por semana) no
/// mueve nada.
double nuevoAjuste({required Perfil perfil, required double ritmo, required double pesoKg}) {
  final buscado = ritmoBuscado(perfil.objetivo, pesoKg, perfil.ritmo);
  final diferencia = buscado - ritmo;
  final actual = perfil.ajusteKcal;
  if (diferencia.abs() < 0.0015 * pesoKg) return actual;
  final paso = (diferencia * kcalPorKilo / 7 / 2).clamp(-pasoMaximo, pasoMaximo);
  final sinAjuste = perfil.gastoBase * perfil.factor;
  final piso = min(0.0, metaMinima - sinAjuste);
  final nuevo = (actual + paso).clamp(max(-ajusteMaximo, piso), ajusteMaximo);
  return (nuevo / 10).round() * 10;
}
