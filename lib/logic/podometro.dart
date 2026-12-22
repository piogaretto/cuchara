/// Los pasos de hoy, casi en el momento. Junta tres fuentes, sin sumar dos
/// veces lo mismo:
///
/// - el contador del teléfono: exacto y sigue contando con Cuchara cerrada,
///   pero cuenta desde que se prendió el teléfono y puede tardar unos segundos;
/// - el detector del teléfono: avisa cada paso enseguida, y vale hasta que
///   el contador lo incluye;
/// - Health Connect: el total del día (también del reloj), que otras apps
///   mandan con demora.
///
/// Health Connect y el teléfono cuentan los mismos pasos: nunca se suman,
/// vale el mayor.
library;

import 'dart:math';

import '../models/diario.dart';

class Podometro {
  const Podometro({
    required this.fecha,
    this.total = 0,
    this.contador,
    this.cuando,
    this.sueltos = const [],
    this.leido,
    this.enVivo = false,
  });

  const Podometro.vacio() : this(fecha: '');

  /// El día (`aaaa-mm-dd`) al que corresponde [total].
  final String fecha;

  /// Los pasos del día hasta la última lectura del contador.
  final int total;

  /// La última lectura del contador del teléfono, y cuándo fue.
  final int? contador;
  final DateTime? cuando;

  /// Pasos que avisó el detector y el contador todavía no incluye, por su
  /// marca de tiempo (nanosegundos desde que se prendió el teléfono).
  final List<int> sueltos;

  /// Total de Health Connect que llegó antes que la primera lectura del
  /// contador: se compara cuando esa llegue.
  final int? leido;

  /// Si [contador] se leyó desde que se abrió la app.
  final bool enVivo;

  int get pasos => max(total + sueltos.length, leido ?? 0);

  Podometro _copiar({int? total, List<int>? sueltos, int? Function()? leido, bool? enVivo}) => Podometro(
        fecha: fecha,
        total: total ?? this.total,
        contador: contador,
        cuando: cuando,
        sueltos: sueltos ?? this.sueltos,
        leido: leido == null ? this.leido : leido(),
        enVivo: enVivo ?? this.enVivo,
      );

  /// Los pasos arrancan de cero cada día; la lectura del contador se guarda.
  Podometro enDia(DateTime ahora) {
    final hoy = claveFecha(ahora);
    return hoy == fecha ? this : Podometro(fecha: hoy, contador: contador, cuando: cuando, enVivo: enVivo);
  }

  /// Llegó una lectura del contador. [encendido]: cuándo se prendió el teléfono.
  Podometro conContador(int valor, {required int nanos, required DateTime ahora, required DateTime encendido}) {
    final p = enDia(ahora);
    final antes = p.contador;
    final cuando = p.cuando;
    final reinicio = antes != null && (valor < antes || (cuando != null && encendido.isAfter(cuando)));
    final int nuevos;
    if (antes != null && !reinicio && (p.enVivo || (cuando != null && claveFecha(cuando) == p.fecha))) {
      nuevos = valor - antes;
    } else if (claveFecha(encendido) == p.fecha || (reinicio && cuando != null && claveFecha(cuando) == p.fecha)) {
      // Se prendió hoy: todo lo que lleva contado es de hoy.
      nuevos = valor;
    } else {
      // No se sabe qué parte es de hoy: eso lo trae Health Connect.
      nuevos = p.sueltos.length;
    }
    return Podometro(
      fecha: p.fecha,
      total: max(p.total + nuevos, p.leido ?? 0),
      contador: valor,
      cuando: ahora,
      sueltos: [for (final s in p.sueltos) if (s > nanos) s],
      enVivo: true,
    );
  }

  /// El detector avisó un paso.
  Podometro conPaso({required int nanos, required DateTime ahora}) {
    final p = enDia(ahora);
    return p._copiar(sueltos: [...p.sueltos, nanos]);
  }

  /// Health Connect dice que hoy van [pasosDelDia].
  Podometro conHealthConnect(int pasosDelDia, DateTime ahora) {
    final p = enDia(ahora);
    if (!p.enVivo) return p._copiar(leido: () => max(pasosDelDia, p.leido ?? 0));
    return p._copiar(total: max(p.total, pasosDelDia - p.sueltos.length));
  }

  /// Se deja de escuchar el sensor. Los sueltos se descartan: la próxima
  /// lectura del contador ya los trae.
  Podometro enPausa() => Podometro(
        fecha: fecha,
        total: contador == null ? pasos : max(total, leido ?? 0),
        contador: contador,
        cuando: cuando,
      );

  factory Podometro.fromJson(Map<String, dynamic> json) => Podometro(
        fecha: json['fecha'] as String,
        total: json['total'] as int,
        contador: json['contador'] as int?,
        cuando: json['cuando'] == null ? null : DateTime.fromMillisecondsSinceEpoch(json['cuando'] as int),
      );

  Map<String, dynamic> toJson() => {
        'fecha': fecha,
        'total': total,
        if (contador != null) 'contador': contador,
        if (cuando != null) 'cuando': cuando!.millisecondsSinceEpoch,
      };
}
