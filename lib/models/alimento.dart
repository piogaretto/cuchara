import 'medida.dart';

/// Un alimento del catálogo, con sus valores cada 100 g (o 100 ml).
///
/// El [grupo] dice qué papel cumple en una receta (leche, cereal, proteína
/// principal…). Solo se reemplaza un alimento por otro del MISMO grupo, así
/// la receta sigue teniendo sentido: la leche de un batido puede pasar a
/// bebida de almendras, nunca a carne.
/// Género y número gramatical: masculino, femenino y sus plurales.
enum Genero { m, f, mp, fp }

class Alimento {
  const Alimento({
    required this.id,
    required this.nombre,
    required this.grupo,
    required this.unidad,
    required this.kcalPor100,
    this.proteinaPor100 = 0,
    this.carbohidratosPor100 = 0,
    this.grasaPor100 = 0,
    this.nutrientes = const {},
    this.precioPorKg,
    this.fuentePrecio,
    this.genero = Genero.m,
    String? forma,
    this.coccion,
    this.medidas = const [],
    this.contiene = const {},
    String? medidaInicial,
  }) : _forma = forma, // ignore: prefer_initializing_formals
        _medidaInicial = medidaInicial; // ignore: prefer_initializing_formals

  final String id;
  final String nombre;
  final String grupo;
  final String unidad;
  final double kcalPor100;
  final double proteinaPor100;
  final double carbohidratosPor100;
  final double grasaPor100;

  /// Todos los nutrientes cada 100 g/ml, por clave (ver `logic/nutrientes.dart`).
  /// Si una clave no está, la base de datos no tiene ese dato para el alimento.
  final Map<String, double> nutrientes;

  /// Precio aproximado en Uruguay, en pesos por kg (o por litro si se mide
  /// en ml). Sale de `assets/precios.json`; null si no hay dato.
  final double? precioPorKg;

  /// De dónde sale el precio, para mostrarlo: "Disco, 15/12/2026".
  final String? fuentePrecio;

  /// Género y número del nombre, para que los pasos de una receta digan
  /// "la pechuga" o "el tofu" según el alimento que quede
  /// (ver `logic/pasos.dart`). En portugués sale de `contenido_pt.json`.
  final Genero genero;

  /// Cómo se cocina, dentro del [grupo]: solo se reemplaza por alimentos de
  /// la misma forma (una pechuga por un filet de merluza, no por carne
  /// picada; huevos enteros no por claras). Sin dato, es el grupo.
  String get forma => _forma ?? grupo;
  final String? _forma;

  /// Minutos de hervor, para los pasos que dicen cuánto se cocina
  /// (`{tiempo id=…}`): si entra en lugar de otro, se usa el suyo.
  final int? coccion;

  /// En qué se puede contar además de por peso: chico, mediano, taza… Salen
  /// de `assets/medidas.json`.
  final List<Medida> medidas;

  /// Lo que lleva que alguien puede tener que evitar: gluten, leche, carne…
  /// Sale de `assets/contiene.json` (ver `models/necesidad.dart`).
  final Set<String> contiene;

  /// Lo cargó la persona, con los datos del paquete.
  bool get esPropio => id.startsWith(prefijoPropio);
  static const prefijoPropio = 'propio-';

  Medida? medida(String clave) => medidas.where((m) => m.clave == clave).firstOrNull;

  /// La que se usa normalmente: un huevo mediano, una rebanada de pan. null
  /// si lo normal es pesarlo (la carne, el arroz crudo).
  Medida? get medidaInicial => _medidaInicial == null ? null : medida(_medidaInicial);
  final String? _medidaInicial;

  /// Pesos que cuesta [cantidad] g o ml. 0 si no hay precio.
  double costoPara(double cantidad) => cantidad * (precioPorKg ?? 0) / 1000;

  Alimento conPrecio(double? precio, [String? fuente]) => Alimento(
        id: id,
        nombre: nombre,
        grupo: grupo,
        unidad: unidad,
        kcalPor100: kcalPor100,
        proteinaPor100: proteinaPor100,
        carbohidratosPor100: carbohidratosPor100,
        grasaPor100: grasaPor100,
        nutrientes: nutrientes,
        precioPorKg: precio,
        fuentePrecio: fuente,
        genero: genero,
        forma: _forma,
        coccion: coccion,
        medidas: medidas,
        contiene: contiene,
        medidaInicial: _medidaInicial,
      );

  factory Alimento.fromJson(Map<String, dynamic> json) => Alimento(
        id: json['id'] as String,
        nombre: json['nombre'] as String,
        grupo: json['grupo'] as String,
        unidad: json['unidad'] as String? ?? 'g',
        kcalPor100: (json['kcalPor100'] as num).toDouble(),
        proteinaPor100: (json['proteinaPor100'] as num?)?.toDouble() ?? 0,
        carbohidratosPor100: (json['carbohidratosPor100'] as num?)?.toDouble() ?? 0,
        grasaPor100: (json['grasaPor100'] as num?)?.toDouble() ?? 0,
        genero: Genero.values.byName(json['genero'] as String? ?? 'm'),
        forma: json['forma'] as String?,
        coccion: json['coccion'] as int?,
        medidas: [
          for (final e in (json['medidas'] as Map<String, dynamic>? ?? const {}).entries)
            Medida(e.key, (e.value as num).toDouble()),
        ],
        medidaInicial: json['medidaInicial'] as String?,
        contiene: {...(json['contiene'] as List? ?? const []).cast<String>()},
        nutrientes: {
          for (final e in (json['nutrientes'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: (e.value as num).toDouble(),
        },
      );
}

class Catalogo {
  Catalogo(Iterable<Alimento> alimentos)
      : _porId = {for (final a in alimentos) a.id: a};

  final Map<String, Alimento> _porId;

  Iterable<Alimento> get todos => _porId.values;

  Alimento? buscar(String id) => _porId[id];

  Alimento obtener(String id) {
    final a = _porId[id];
    if (a == null) throw ArgumentError('El alimento "$id" no está en el catálogo');
    return a;
  }

  /// Alimentos que pueden reemplazar a [id]: mismo grupo, misma unidad y
  /// misma [Alimento.forma], del más parecido al menos parecido (calorías y
  /// proteína). Con [formas], las de esas formas; con [cualquierForma], todo
  /// el grupo: para las recetas con pasos propios para el reemplazo
  /// (`formasAdmitidas` en `logic/pasos.dart`).
  List<Alimento> alternativas(String id, {bool cualquierForma = false, Set<String>? formas}) {
    final base = obtener(id);
    final lista = _porId.values
        .where((a) =>
            a.id != id &&
            a.grupo == base.grupo &&
            a.unidad == base.unidad &&
            (cualquierForma || (formas ?? {base.forma}).contains(a.forma)))
        .toList();
    double distancia(Alimento a) =>
        (a.kcalPor100 - base.kcalPor100).abs() / 100 +
        (a.proteinaPor100 - base.proteinaPor100).abs() / 10;
    lista.sort((a, b) => distancia(a).compareTo(distancia(b)));
    return lista;
  }
}
