import '../models/perfil.dart';
import '../models/receta.dart';
import '../l10n/traducir.dart';
import 'macros.dart';

/// Los momentos del día en que la app puede avisar. Por defecto solo el
/// almuerzo y la cena: dos avisos por día, a horas en que se decide qué
/// comer, y nunca de madrugada.
enum MomentoAviso {
  desayuno(TipoComida.desayuno, 8 * 60 + 30, false),
  almuerzo(TipoComida.almuerzo, 12 * 60, true),
  merienda(TipoComida.merienda, 17 * 60, false),
  cena(TipoComida.cena, 20 * 60, true);

  const MomentoAviso(this.comida, this.minutosPorDefecto, this.activoPorDefecto);

  final TipoComida comida;

  /// Minutos desde la medianoche.
  final int minutosPorDefecto;
  final bool activoPorDefecto;

  /// "¿Qué almorzás hoy?"
  String get pregunta => switch (this) {
    desayuno => '¿Qué desayunás hoy?'.tr,
    almuerzo => '¿Qué almorzás hoy?'.tr,
    merienda => '¿Qué merendás hoy?'.tr,
    cena => '¿Qué cenás hoy?'.tr,
  };

  /// "almorzar", para "Mirá qué almorzar".
  String get verbo => switch (this) {
    desayuno => 'desayunar'.tr,
    almuerzo => 'almorzar'.tr,
    merienda => 'merendar'.tr,
    cena => 'cenar'.tr,
  };
}

/// Qué recordatorios quiere la persona y a qué hora.
class AjustesRecordatorios {
  const AjustesRecordatorios({this.activos = false, this.ofrecidos = false, this.momentos = const {}});

  /// El interruptor general. Apagado hasta que la persona los pide.
  final bool activos;

  /// Si ya se le ofrecieron en Para vos (para no volver a mostrar la tarjeta).
  final bool ofrecidos;

  /// Lo que la persona cambió de cada momento; lo demás, por defecto.
  final Map<MomentoAviso, ({bool activo, int minutos})> momentos;

  bool activo(MomentoAviso m) => momentos[m]?.activo ?? m.activoPorDefecto;
  int minutos(MomentoAviso m) => momentos[m]?.minutos ?? m.minutosPorDefecto;

  AjustesRecordatorios copiar({bool? activos, bool? ofrecidos}) => AjustesRecordatorios(
    activos: activos ?? this.activos,
    ofrecidos: ofrecidos ?? this.ofrecidos,
    momentos: momentos,
  );

  AjustesRecordatorios conMomento(MomentoAviso m, {bool? activo, int? minutos}) => AjustesRecordatorios(
    activos: activos,
    ofrecidos: ofrecidos,
    momentos: {...momentos, m: (activo: activo ?? this.activo(m), minutos: minutos ?? this.minutos(m))},
  );

  Map<String, dynamic> toJson() => {
    'activos': activos,
    'ofrecidos': ofrecidos,
    'momentos': {
      for (final e in momentos.entries) e.key.name: {'activo': e.value.activo, 'minutos': e.value.minutos},
    },
  };

  factory AjustesRecordatorios.fromJson(Map<String, dynamic> j) {
    final momentos = <MomentoAviso, ({bool activo, int minutos})>{};
    final crudo = j['momentos'];
    if (crudo is Map) {
      for (final m in MomentoAviso.values) {
        final x = crudo[m.name];
        if (x is Map && x['activo'] is bool && x['minutos'] is int) {
          momentos[m] = (activo: x['activo'] as bool, minutos: (x['minutos'] as int).clamp(0, 24 * 60 - 1));
        }
      }
    }
    return AjustesRecordatorios(activos: j['activos'] == true, ofrecidos: j['ofrecidos'] == true, momentos: momentos);
  }
}

/// "12:30".
String horaLegible(int minutos) =>
    '${(minutos ~/ 60).toString().padLeft(2, '0')}:${(minutos % 60).toString().padLeft(2, '0')}';

/// Lo que ya se comió hoy, según el diario.
class EstadoDeHoy {
  const EstadoDeHoy({
    required this.fecha,
    required this.perfilHoy,
    required this.perfil,
    this.hechas = const {},
    this.kcalComidas = 0,
    this.proteinaComida = 0,
  });

  /// El día al que corresponde (solo la fecha).
  final DateTime fecha;

  /// El perfil de hoy: con Health Connect, suma lo entrenado.
  final Perfil perfilHoy;

  /// El perfil de un día cualquiera, para los días que vienen.
  final Perfil perfil;
  final Set<TipoComida> hechas;
  final double kcalComidas;
  final double proteinaComida;
}

/// Un recordatorio para mostrar a una hora.
class Aviso {
  const Aviso({required this.id, required this.cuando, required this.titulo, required this.cuerpo});

  final int id;
  final DateTime cuando;
  final String titulo;
  final String cuerpo;

  @override
  String toString() => '$cuando · $titulo · $cuerpo';
}

/// Menos que esto de proteína no vale un aviso de "te faltan".
const proteinaMinimaParaAvisar = 10.0;

/// Los avisos de los próximos [dias] días a partir de [ahora].
///
/// Hoy, con lo que ya se anotó: si falta proteína, "Te faltan 35 g de
/// proteína para tu objetivo"; si la comida ya se anotó, no se avisa. Los
/// días siguientes todavía no tienen nada anotado: el aviso pregunta qué se
/// come y cuánta proteína le toca a esa comida. Cada vez que se abre la app
/// o se anota algo se vuelven a armar, así que el de hoy queda al día.
List<Aviso> planificarAvisos(AjustesRecordatorios ajustes, EstadoDeHoy? hoy, DateTime ahora, {int dias = 7}) {
  if (!ajustes.activos || hoy == null) return const [];
  final avisos = <Aviso>[];
  final fechaHoy = DateTime(ahora.year, ahora.month, ahora.day);
  final esHoy = hoy.fecha == fechaHoy;
  for (var d = 0; d < dias; d++) {
    final fecha = DateTime(fechaHoy.year, fechaHoy.month, fechaHoy.day + d);
    final conDiario = d == 0 && esHoy;
    final perfil = conDiario ? hoy.perfilHoy : hoy.perfil;
    final hechas = conDiario ? hoy.hechas : const <TipoComida>{};
    final comidas = conDiario ? hoy.kcalComidas : 0.0;
    final proteina = conDiario ? hoy.proteinaComida : 0.0;
    final metas = metasDeHoy(perfil, hechas: hechas, kcalComidas: comidas, proteinaComida: proteina);
    for (final m in MomentoAviso.values) {
      if (!ajustes.activo(m)) continue;
      final min = ajustes.minutos(m);
      final cuando = DateTime(fecha.year, fecha.month, fecha.day, min ~/ 60, min % 60);
      if (!cuando.isAfter(ahora)) continue;
      // Ya la anotó (el snack ocupa el lugar de la merienda).
      if (hechas.contains(m.comida) || (m == MomentoAviso.merienda && hechas.contains(TipoComida.snack))) continue;
      final texto = _texto(
        m,
        perfil,
        metas[m.comida]!,
        anotoAlgo: hechas.isNotEmpty || comidas > 0,
        proteinaComida: proteina,
      );
      if (texto == null) continue;
      avisos.add(Aviso(id: d * 10 + m.index, cuando: cuando, titulo: texto.$1, cuerpo: texto.$2));
    }
  }
  return avisos;
}

(String, String)? _texto(
  MomentoAviso m,
  Perfil perfil,
  MetaComida meta, {
  required bool anotoAlgo,
  required double proteinaComida,
}) {
  final metaDia = perfil.pesoKg == null ? null : macrosDe(perfil).proteina;
  if (anotoAlgo && metaDia != null) {
    final falta = metaDia - proteinaComida;
    if (falta >= proteinaMinimaParaAvisar) {
      return (
        'Te faltan ${falta.round()} g de proteína para tu objetivo'.tr,
        'Mirá qué ${m.verbo} para llegar: las recetas ya vienen con las cantidades.'.tr,
      );
    }
    // Ya llegó a la proteína del día: un aviso más suave.
    return (m.pregunta, 'Ya llegaste a la proteína de hoy. Mirá qué te queda para ${m.verbo}.'.tr);
  }
  final p = meta.proteina;
  return (
    m.pregunta,
    p == null
        ? 'Tus recetas ya vienen ajustadas a tu objetivo.'.tr
        : 'Para tu objetivo te tocan unos ${p.round()} g de proteína. Mirá las recetas para ${m.verbo}.'.tr,
  );
}
