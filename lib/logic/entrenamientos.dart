/// Cuántas calorías gastó la persona entrenando en un día, a partir de lo que
/// otras apps (Hevy, Samsung Health…) anotaron en Health Connect.
///
/// Solo cuentan los entrenamientos (sesiones de ejercicio). Lo que se mueve
/// en el resto del día (caminar, pasos) ya está en el gasto diario del
/// perfil, así que sumarlo sería contarlo dos veces.
library;

/// Un entrenamiento que anotó alguna app.
class SesionEjercicio {
  SesionEjercicio({
    required this.inicio,
    required this.fin,
    required this.origen,
    this.nombre = 'Entrenamiento',
    this.kcalTotales,
    this.met,
  });

  final DateTime inicio;
  final DateTime fin;

  /// Paquete de la app que lo anotó (com.hevy, com.sec.android.app.shealth…).
  final String origen;

  /// Qué deporte fue, en palabras.
  final String nombre;

  /// Calorías totales del entrenamiento que anotó la misma app (incluyen lo
  /// que el cuerpo gasta igual en reposo). null si no anotó.
  final double? kcalTotales;

  /// Intensidad típica del deporte: cuántas veces el gasto en reposo. Sirve
  /// para calcular las calorías si la app no las anotó. null si no se sabe.
  final double? met;

  Duration get duracion => fin.difference(inicio);
}

/// Un registro de calorías activas (lo gastado por encima del reposo).
class RegistroCalorias {
  const RegistroCalorias({required this.inicio, required this.fin, required this.origen, required this.kcal});

  final DateTime inicio;
  final DateTime fin;
  final String origen;
  final double kcal;
}

/// Un entrenamiento ya contado.
class Entrenamiento {
  const Entrenamiento({required this.sesion, required this.kcal, required this.estimado, this.porDeporte = false});

  final SesionEjercicio sesion;

  /// Calorías por encima del reposo que se suman a la meta.
  final double kcal;

  /// true si la app solo anotó calorías totales y se les restó el reposo, o
  /// si no anotó ninguna ([porDeporte]).
  final bool estimado;

  /// true si la app no anotó calorías y salen del deporte y la duración.
  final bool porDeporte;
}

class ResumenEntrenamientos {
  const ResumenEntrenamientos(this.entrenamientos);

  static const vacio = ResumenEntrenamientos([]);

  /// Los que cuentan, del más temprano al más tarde. Si dos apps anotaron el
  /// mismo entrenamiento, queda uno solo.
  final List<Entrenamiento> entrenamientos;

  double get kcal => entrenamientos.fold(0, (s, e) => s + e.kcal);
}

/// Cuánto se superponen dos intervalos.
Duration _cruce(DateTime a0, DateTime a1, DateTime b0, DateTime b1) {
  final ini = a0.isAfter(b0) ? a0 : b0;
  final fin = a1.isBefore(b1) ? a1 : b1;
  return fin.isAfter(ini) ? fin.difference(ini) : Duration.zero;
}

/// Calorías por encima del reposo de cada entrenamiento del día, sin
/// contar dos veces lo mismo.
///
/// - Calorías activas de la misma app dentro del entrenamiento: se usan esas
///   (si un registro cae en parte afuera, solo cuenta la parte de adentro).
/// - Si la app solo anotó calorías totales (Hevy hace eso), se les resta lo
///   que el cuerpo gasta en reposo durante ese rato: [reposoPorHora].
/// - Si no anotó calorías (pasa con algunos relojes), se calculan con la
///   intensidad típica del deporte ([SesionEjercicio.met]) y la duración.
/// - Si dos apps anotaron el mismo entrenamiento (se pisan más de la mitad
///   del más corto), cuenta el de más calorías, y uno con calorías anotadas
///   antes que uno calculado por el deporte.
ResumenEntrenamientos contarEntrenamientos(
  List<SesionEjercicio> sesiones,
  List<RegistroCalorias> activas, {
  required double reposoPorHora,
}) {
  final contados = <Entrenamiento>[];
  for (final s in sesiones) {
    if (!s.fin.isAfter(s.inicio)) continue;
    var activa = 0.0;
    var hayActiva = false;
    for (final r in activas) {
      if (r.origen != s.origen) continue;
      final largo = r.fin.difference(r.inicio);
      final cruce = _cruce(s.inicio, s.fin, r.inicio, r.fin);
      if (largo <= Duration.zero) {
        // Registro de un instante: cuenta entero si cae adentro.
        if (!r.inicio.isBefore(s.inicio) && !r.inicio.isAfter(s.fin)) {
          activa += r.kcal;
          hayActiva = true;
        }
        continue;
      }
      if (cruce == Duration.zero) continue;
      activa += r.kcal * cruce.inMilliseconds / largo.inMilliseconds;
      hayActiva = true;
    }
    final Entrenamiento e;
    if (hayActiva && activa > 0) {
      e = Entrenamiento(sesion: s, kcal: activa, estimado: false);
    } else if (s.kcalTotales case final total?) {
      final reposo = reposoPorHora * s.duracion.inSeconds / 3600;
      e = Entrenamiento(sesion: s, kcal: (total - reposo).clamp(0, double.infinity).toDouble(), estimado: true);
    } else if (s.met case final met?) {
      final kcal = (met - 1) * reposoPorHora * s.duracion.inSeconds / 3600;
      e = Entrenamiento(sesion: s, kcal: kcal, estimado: true, porDeporte: true);
    } else {
      e = Entrenamiento(sesion: s, kcal: 0, estimado: false);
    }
    contados.add(e);
  }

  // El mismo entrenamiento anotado por dos apps: queda el que trae calorías
  // de verdad y, entre esos, el de más.
  contados.sort((a, b) => a.porDeporte == b.porDeporte ? b.kcal.compareTo(a.kcal) : (a.porDeporte ? 1 : -1));
  final quedan = <Entrenamiento>[];
  for (final e in contados) {
    final repetido = quedan.any((q) {
      final cruce = _cruce(e.sesion.inicio, e.sesion.fin, q.sesion.inicio, q.sesion.fin);
      final corto = e.sesion.duracion < q.sesion.duracion ? e.sesion.duracion : q.sesion.duracion;
      return q.sesion.origen != e.sesion.origen && cruce * 2 > corto;
    });
    if (!repetido) quedan.add(e);
  }
  quedan.sort((a, b) => a.sesion.inicio.compareTo(b.sesion.inicio));
  return ResumenEntrenamientos(quedan);
}
