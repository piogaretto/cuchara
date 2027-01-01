import '../l10n/traducir.dart';
import 'necesidad.dart';

enum Objetivo {
  bajar('Bajar de peso', 0.80),
  mantener('Mantener', 1.00),
  subir('Subir de peso', 1.12);

  const Objetivo(this._etiqueta, this.factor);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;

  /// Multiplicador sobre el gasto total del día.
  final double factor;

  /// El multiplicador para ir a ese [ritmo]. Subir: entre unas 150 y 500 kcal
  /// más por día (el NHS recomienda de 300 a 500, de a poco).
  double factorCon(Ritmo ritmo) => switch ((this, ritmo)) {
        (bajar, Ritmo.tranquilo) => 0.90,
        (bajar, Ritmo.rapido) => 0.75,
        (subir, Ritmo.tranquilo) => 1.06,
        (subir, Ritmo.rapido) => 1.20,
        _ => factor,
      };
}

/// Qué tan rápido se quiere bajar o subir. No cambia nada al mantener.
enum Ritmo {
  tranquilo('Tranquilo'),
  normal('Normal'),
  rapido('Rápido');

  const Ritmo(this._etiqueta);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
}

/// Cuánto y cómo entrena la persona. Cambia cómo se reparten las calorías
/// (la proteína por kilo y, con ella, los carbohidratos y las grasas) y, si
/// no se sabe cuánto gasta entrenando, cuántas se suman (ver
/// [Perfil.gastoExtra]).
///
/// [horas] por semana y [met] son los de una persona típica de cada grupo,
/// con los MET del Compendium of Physical Activities: caminar a buen ritmo
/// 4,3, pesas y circuitos 5, trotar, pedalear o nadar 8.
enum Actividad {
  sedentaria('Poca', 'Poco movimiento, sin entrenar.', horas: 0, met: 1),
  moderada('Moderada', 'Caminás o hacés algo de ejercicio 2 o 3 veces por semana.', horas: 3, met: 4.3),
  fuerza('Fuerza', 'Pesas, calistenia o crossfit, 3 veces por semana o más.', horas: 4, met: 5),
  resistencia('Resistencia', 'Correr, bici o natación, varias horas por semana.', horas: 5, met: 8);

  const Actividad(this._etiqueta, this._descripcion, {required this.horas, required this.met});
  final double horas;
  final double met;
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
  final String _descripcion;
  String get descripcion => _descripcion.tr;

  /// Gramos de proteína por kilo de peso que se sugieren por defecto.
  /// Poca: RDA (0,8). Moderada: 1,2, el piso para activos (ACSM/AND/DC 2016).
  /// Resistencia: 1,4 (ISSN 2017: 1,4–2,0). Fuerza: 1,8, cerca de 1,6 g/kg,
  /// donde deja de sumar músculo (Morton 2018), y 2,0 si se está bajando de
  /// peso, para cuidar el músculo en déficit (Helms 2014).
  double proteinaSugerida(Objetivo objetivo) => switch (this) {
        Actividad.sedentaria => 0.8,
        Actividad.moderada => 1.2,
        Actividad.resistencia => 1.4,
        Actividad.fuerza => objetivo == Objetivo.bajar ? 2.0 : 1.8,
      };
}

/// Sexo biológico: las tablas de requerimientos (DRI) cambian según él.
enum Sexo {
  mujer('Mujer'),
  hombre('Hombre');

  const Sexo(this._etiqueta);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
}

class Perfil {
  const Perfil({
    required this.gastoBase,
    this.gastoExtraPuesto,
    Objetivo objetivo = Objetivo.mantener,
    this.sexo,
    this.edad,
    this.pesoKg,
    this.alturaCm,
    this.presupuestoMensual,
    this.actividad = Actividad.sedentaria,
    this.proteinaPorKg,
    this.ajusteKcal = 0,
    this.ritmo = Ritmo.normal,
    this.necesidades = const {},
  }) : objetivoElegido = objetivo;

  /// Lo que la persona gasta en un día normal (metabolismo + vida diaria), en kcal.
  final double gastoBase;

  /// Gasto adicional (entrenamiento, deporte) en kcal por día, si se sabe: a
  /// mano o según Health Connect. null: se estima con la [actividad].
  final double? gastoExtraPuesto;

  /// El gasto adicional que se usa. Uno solo: si hay un número, la actividad
  /// no suma nada encima.
  double get gastoExtra => gastoExtraPuesto ?? gastoPorActividad;

  /// Lo que suma la [actividad] en un día promedio, de a 10 kcal. Descuenta
  /// lo que se gastaría igual en reposo, que ya está en el gasto base.
  double get gastoPorActividad =>
      (actividad.horas / 7 * (actividad.met - 1) * reposoPorHora / 10).roundToDouble() * 10;

  /// Lo que la persona eligió. Para las cuentas vale [objetivo].
  final Objetivo objetivoElegido;

  /// El objetivo que se usa. Antes de los 18 no se busca bajar de peso: se
  /// está creciendo, y restringir sin un profesional tiene riesgos (ver
  /// docs/necesidades.md).
  Objetivo get objetivo => bajarSiendoMenor ? Objetivo.mantener : objetivoElegido;

  bool get menor => edad != null && edad! < 18;

  /// Eligió bajar de peso y es menor (de antes de que no se pudiera).
  bool get bajarSiendoMenor => menor && objetivoElegido == Objetivo.bajar;

  // Datos del cuerpo: opcionales para las recetas, necesarios para "Mi día".
  final Sexo? sexo;
  final int? edad;
  final double? pesoKg;
  final double? alturaCm;

  /// Lo que la persona quiere gastar en comida por mes, en pesos uruguayos,
  /// solo para ella. null: sin límite, las recetas quedan como son.
  final double? presupuestoMensual;

  final Actividad actividad;

  /// Proteína por kilo elegida a mano. null: la sugerida para la actividad.
  final double? proteinaPorKg;

  /// Corrección de la meta, en kcal por día, según cómo viene el peso
  /// (ver logic/peso.dart). Negativa si se baja más lento de lo buscado.
  final double ajusteKcal;

  /// Qué tan rápido quiere bajar o subir.
  final Ritmo ritmo;

  /// Cómo come, sus alergias, su salud: lo que la app tiene en cuenta
  /// además del peso (ver `models/necesidad.dart`).
  final Set<Necesidad> necesidades;

  bool get embarazo => necesidades.any((n) => n.esEmbarazo);
  bool get lactancia => necesidades.contains(Necesidad.lactancia);

  /// Durante el embarazo y la lactancia no se busca bajar ni subir: la meta
  /// es el gasto más lo que pide la etapa, y la balanza no la corrige.
  bool get gestante => embarazo || lactancia;

  /// La balanza no corrige la meta: en estas etapas el peso cambia por otras
  /// razones (el embarazo, crecer).
  bool get sinBalanza => gestante || menor;

  /// kcal por día que suma la etapa (DRI, IOM 2005): nada en el primer
  /// trimestre, 340 en el segundo, 452 en el tercero y 330 dando el pecho.
  double get kcalEtapa => necesidades.contains(Necesidad.embarazo2)
      ? 340
      : necesidades.contains(Necesidad.embarazo3)
          ? 452
          : lactancia
              ? 330
              : 0;

  /// Multiplicador sobre el gasto del día.
  double get factor => gestante ? 1 : objetivo.factorCon(ritmo);

  /// Índice de masa corporal; null sin peso o altura.
  double? get imc => pesoKg == null || alturaCm == null ? null : pesoKg! / (alturaCm! * alturaCm! / 10000);

  /// Quiere bajar aunque ya está por debajo de un peso saludable (IMC menor
  /// a 18,5 en adultos, OMS).
  bool get noConvieneBajar => objetivo == Objetivo.bajar && (edad ?? 18) >= 18 && (imc ?? 99) < 18.5;

  /// La proteína que se sugiere, por kilo: la de la actividad, y al menos la
  /// de la etapa (DRI: 1,1 en el embarazo, 1,3 dando el pecho).
  double get proteinaSugerida {
    final a = actividad.proteinaSugerida(gestante ? Objetivo.mantener : objetivo);
    final minimo = embarazo ? 1.1 : lactancia ? 1.3 : 0.0;
    return a < minimo ? minimo : a;
  }

  /// La proteína por kilo que se usa para las metas.
  double get proteinaGPorKg => proteinaPorKg ?? proteinaSugerida;

  Perfil _copiar({double? gastoBase, Objetivo? objetivo, double? gastoExtra, double? pesoKg, double? ajusteKcal, double? Function()? presupuesto}) => Perfil(
        gastoBase: gastoBase ?? this.gastoBase,
        gastoExtraPuesto: gastoExtra ?? gastoExtraPuesto,
        objetivo: objetivo ?? objetivoElegido,
        sexo: sexo,
        edad: edad,
        pesoKg: pesoKg ?? this.pesoKg,
        alturaCm: alturaCm,
        presupuestoMensual: presupuesto == null ? presupuestoMensual : presupuesto(),
        actividad: actividad,
        proteinaPorKg: proteinaPorKg,
        ajusteKcal: ajusteKcal ?? this.ajusteKcal,
        ritmo: ritmo,
        necesidades: necesidades,
      );

  /// El mismo perfil con otro presupuesto (null: sin límite).
  Perfil conPresupuesto(double? mensual) => _copiar(presupuesto: () => mensual);

  /// El mismo perfil con el objetivo que se usa como elegido: la persona ya
  /// vio que no se busca bajar de peso antes de los 18.
  Perfil get conObjetivoDeSuEdad => _copiar(objetivo: objetivo);

  /// El mismo perfil con otro gasto extra (ej.: lo entrenado hoy según
  /// Health Connect).
  Perfil conGastoExtra(double extra) => _copiar(gastoExtra: extra);

  /// El mismo perfil con el peso de la balanza y la meta corregida.
  Perfil conPeso({double? pesoKg, double? ajusteKcal}) => _copiar(pesoKg: pesoKg, ajusteKcal: ajusteKcal);

  /// kcal que el cuerpo gasta por hora en reposo. Con los datos del cuerpo,
  /// Mifflin-St Jeor; si no, el gasto diario sin el 20 % de la vida diaria.
  double get reposoPorHora => (metabolismoBasal ?? gastoBase / 1.2) / 24;

  /// kcal de moverse en el día que [gastoBase] ya incluye: lo que tiene por
  /// encima del reposo.
  double get movimientoIncluido {
    final m = gastoBase - reposoPorHora * 24;
    return m > 0 ? m : 0;
  }

  /// Alcanza para calcular requerimientos de nutrientes.
  bool get tieneDatosCorporales => sexo != null && edad != null && pesoKg != null;

  /// Gasto en reposo estimado con Mifflin-St Jeor, si hay datos.
  double? get metabolismoBasal {
    if (sexo == null || edad == null || pesoKg == null || alturaCm == null) return null;
    final base = 10 * pesoKg! + 6.25 * alturaCm! - 5 * edad!;
    return sexo == Sexo.hombre ? base + 5 : base - 161;
  }

  /// Hasta la 1.18 el gasto extra vacío se guardaba como 0: ahora se estima
  /// con la actividad. Salvo que la balanza ya haya corregido la meta: esa
  /// corrección incluye lo que se gasta entrenando.
  static double? _extraDe(Map<String, dynamic> json) {
    final v = (json['gastoExtra'] as num?)?.toDouble();
    if (v == 0 && json['extraPuesto'] != true && ((json['ajusteKcal'] as num?) ?? 0) == 0) return null;
    return v;
  }

  /// Lo que se gasta en un día sin entrenar, según el cuerpo: Mifflin-St Jeor
  /// × 1,2 (actividad baja; el entrenamiento va aparte, en el gasto extra).
  /// Esa fórmula es de adultos y se queda corta en quien crece: antes de los
  /// 18 va la de las DRI de energía 2023 para 14 a 18 años con poca actividad.
  double? get gastoBaseEstimado {
    if (metabolismoBasal == null) return null;
    if (!menor) return metabolismoBasal! * 1.2;
    return sexo == Sexo.hombre
        ? -447.51 + 3.68 * edad! + 13.01 * alturaCm! + 13.15 * pesoKg! + 20
        : 55.59 - 22.25 * edad! + 8.43 * alturaCm! + 17.07 * pesoKg! + 20;
  }

  /// Hasta la 1.19 el gasto de un menor se calculaba con la fórmula de
  /// adultos. Si el guardado es ese (o casi, por el peso que cambió desde
  /// entonces) y no uno puesto a mano, pasa a ser el de su edad.
  Perfil get _conGastoDeSuEdad =>
      menor && metabolismoBasal != null && (gastoBase - metabolismoBasal! * 1.2).abs() <= 50
          ? _copiar(gastoBase: gastoBaseEstimado!.roundToDouble())
          : this;

  factory Perfil.fromJson(Map<String, dynamic> json) => Perfil(
        gastoBase: (json['gastoBase'] as num).toDouble(),
        gastoExtraPuesto: _extraDe(json),
        objetivo: Objetivo.values.byName(json['objetivo'] as String? ?? 'mantener'),
        sexo: json['sexo'] == null ? null : Sexo.values.byName(json['sexo'] as String),
        edad: json['edad'] as int?,
        pesoKg: (json['pesoKg'] as num?)?.toDouble(),
        alturaCm: (json['alturaCm'] as num?)?.toDouble(),
        presupuestoMensual: (json['presupuestoMensual'] as num?)?.toDouble(),
        actividad: Actividad.values.asNameMap()[json['actividad']] ?? Actividad.sedentaria,
        proteinaPorKg: (json['proteinaPorKg'] as num?)?.toDouble(),
        ajusteKcal: (json['ajusteKcal'] as num?)?.toDouble() ?? 0,
        ritmo: Ritmo.values.asNameMap()[json['ritmo']] ?? Ritmo.normal,
        necesidades: {
          for (final n in json['necesidades'] as List? ?? const []) ?Necesidad.values.asNameMap()[n],
        },
      )._conGastoDeSuEdad;

  Map<String, dynamic> toJson() => {
        'gastoBase': gastoBase,
        if (gastoExtraPuesto != null) ...{'gastoExtra': gastoExtraPuesto, 'extraPuesto': true},
        'objetivo': objetivoElegido.name,
        if (sexo != null) 'sexo': sexo!.name,
        if (edad != null) 'edad': edad,
        if (pesoKg != null) 'pesoKg': pesoKg,
        if (alturaCm != null) 'alturaCm': alturaCm,
        if (presupuestoMensual != null) 'presupuestoMensual': presupuestoMensual,
        'actividad': actividad.name,
        if (proteinaPorKg != null) 'proteinaPorKg': proteinaPorKg,
        if (ajusteKcal != 0) 'ajusteKcal': ajusteKcal,
        if (ritmo != Ritmo.normal) 'ritmo': ritmo.name,
        // Siempre en el mismo orden, para poder comparar dos perfiles.
        if (necesidades.isNotEmpty) 'necesidades': [for (final n in Necesidad.values) if (necesidades.contains(n)) n.name],
      };
}
