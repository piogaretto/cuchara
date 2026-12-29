import 'dart:ui' show Locale;

/// Países donde funciona la app. Cada uno trae su moneda, sus precios de
/// referencia y el idioma de la interfaz y de las recetas.
enum Pais {
  uruguay(
    codigo: 'UY',
    nombre: 'Uruguay',
    idioma: 'es',
    simbolo: r'$',
    moneda: 'UYU',
    nombreMoneda: 'pesos',
    archivoPrecios: 'assets/precios.json',
    dondePrecios: 'súper de Montevideo',
    factor: 1,
    montosSugeridos: [4000, 6000, 9000, 13000, 20000],
    presupuestoMinimo: 1500,
    presupuestoMaximo: 200000,
  ),
  argentina(
    codigo: 'AR',
    nombre: 'Argentina',
    idioma: 'es',
    simbolo: r'$',
    moneda: 'ARS',
    nombreMoneda: 'pesos',
    archivoPrecios: 'assets/precios_ar.json',
    archivoContenido: 'assets/contenido_ar.json',
    dondePrecios: 'súper de Buenos Aires',
    factor: 30,
    montosSugeridos: [120000, 180000, 270000, 400000, 600000],
    presupuestoMinimo: 45000,
    presupuestoMaximo: 6000000,
  ),
  brasil(
    codigo: 'BR',
    nombre: 'Brasil',
    idioma: 'pt',
    simbolo: r'R$',
    moneda: 'BRL',
    nombreMoneda: 'reales',
    archivoPrecios: 'assets/precios_br.json',
    archivoContenido: 'assets/contenido_pt.json',
    dondePrecios: 'supermercado de São Paulo',
    factor: 0.094,
    montosSugeridos: [400, 600, 850, 1200, 1900],
    presupuestoMinimo: 150,
    presupuestoMaximo: 20000,
  ),
  chile(
    codigo: 'CL',
    nombre: 'Chile',
    idioma: 'es',
    tuteo: true,
    // "Meriendas" y "merendar" solo aparecen como verbo: "¿Qué meriendas hoy?".
    palabras: {'soja': 'soya', 'merienda': 'once', 'meriendas': 'tomas de once', 'merendar': 'tomar de once'},
    simbolo: r'$',
    moneda: 'CLP',
    nombreMoneda: 'pesos',
    archivoPrecios: 'assets/precios_cl.json',
    archivoContenido: 'assets/contenido_cl.json',
    dondePrecios: 'súper de Santiago',
    factor: 21,
    montosSugeridos: [85000, 130000, 190000, 270000, 420000],
    presupuestoMinimo: 30000,
    presupuestoMaximo: 4000000,
  ),
  paraguay(
    codigo: 'PY',
    nombre: 'Paraguay',
    idioma: 'es',
    simbolo: 'Gs.',
    moneda: 'PYG',
    nombreMoneda: 'guaraníes',
    archivoPrecios: 'assets/precios_py.json',
    archivoContenido: 'assets/contenido_py.json',
    dondePrecios: 'súper de Asunción',
    factor: 150,
    montosSugeridos: [600000, 900000, 1350000, 2000000, 3000000],
    presupuestoMinimo: 220000,
    presupuestoMaximo: 30000000,
  ),
  bolivia(
    codigo: 'BO',
    nombre: 'Bolivia',
    idioma: 'es',
    tuteo: true,
    palabras: {'soja': 'soya'},
    simbolo: 'Bs',
    moneda: 'BOB',
    nombreMoneda: 'bolivianos',
    archivoPrecios: 'assets/precios_bo.json',
    archivoContenido: 'assets/contenido_bo.json',
    dondePrecios: 'súper de Bolivia',
    factor: 0.18,
    montosSugeridos: [750, 1100, 1600, 2400, 3600],
    presupuestoMinimo: 250,
    presupuestoMaximo: 36000,
  ),
  peru(
    codigo: 'PE',
    nombre: 'Perú',
    idioma: 'es',
    tuteo: true,
    palabras: {
      'soja': 'soya', 'la merienda': 'el lonche', 'merienda': 'lonche', //
      'meriendas': 'tomas de lonche', 'merendar': 'tomar de lonche', //
    },
    simbolo: 'S/',
    moneda: 'PEN',
    nombreMoneda: 'soles',
    archivoPrecios: 'assets/precios_pe.json',
    archivoContenido: 'assets/contenido_pe.json',
    dondePrecios: 'súper de Lima',
    factor: 0.068,
    montosSugeridos: [270, 400, 600, 850, 1300],
    presupuestoMinimo: 100,
    presupuestoMaximo: 13000,
  ),
  espana(
    codigo: 'ES',
    nombre: 'España',
    idioma: 'es',
    tuteo: true,
    palabras: {
      'acá': 'aquí', 'recién arranca': 'acaba de empezar', 'a la mañana': 'por la mañana', //
      'almacén': 'despensa', 'verdulería': 'frutería', 'básquetbol': 'baloncesto', //
      'porción': 'ración', 'porciones': 'raciones', //
      'agregar': 'añadir', 'agrega': 'añade', 'destildar': 'desmarcar', 'tilda': 'marca', //
      'desanotarla': 'quitarla', 'sacar': 'quitar', 'sacarla': 'quitarla', 'sacarlo': 'quitarlo', //
      'sacando': 'quitando', 'saca': 'quita', 'sacamos': 'quitamos', 'sacaste': 'quitaste', //
    },
    simbolo: '€',
    moneda: 'EUR',
    nombreMoneda: 'euros',
    archivoPrecios: 'assets/precios_es.json',
    archivoContenido: 'assets/contenido_es.json',
    dondePrecios: 'súper de España',
    factor: 0.0155,
    montosSugeridos: [80, 120, 170, 240, 350],
    presupuestoMinimo: 30,
    presupuestoMaximo: 3000,
  );

  const Pais({
    required this.codigo,
    required this.nombre,
    required this.idioma,
    this.tuteo = false,
    this.palabras = const {},
    required this.simbolo,
    required this.moneda,
    required this.nombreMoneda,
    required this.archivoPrecios,
    this.archivoContenido,
    required this.dondePrecios,
    required this.factor,
    required this.montosSugeridos,
    required this.presupuestoMinimo,
    required this.presupuestoMaximo,
  });

  /// Código ISO 3166 (UY, AR, BR, CL, PY, BO, PE, ES).
  final String codigo;
  final String nombre;

  /// Idioma de la interfaz y del contenido: 'es' o 'pt'.
  final String idioma;

  /// Si a la persona se le habla de tú y no de vos (ver `l10n/es_tu.dart`).
  final bool tuteo;

  /// Palabras o frases cortas de la interfaz que acá se dicen distinto, en minúscula.
  /// Las de alimentos y recetas van en [archivoContenido].
  final Map<String, String> palabras;

  /// Signo de la moneda: "$", "R$", "Gs.", "Bs", "S/" o "€".
  final String simbolo;

  /// Código ISO 4217 de la moneda.
  final String moneda;

  /// Cómo se nombra la moneda en una frase: "en pesos", "en reales".
  final String nombreMoneda;

  /// JSON con el precio de referencia de cada alimento, en esta moneda.
  final String archivoPrecios;

  /// JSON con los nombres de alimentos y recetas que en este país se dicen
  /// distinto (en Argentina, batata; en Chile, camote; en Brasil, todo en
  /// portugués). null en Uruguay: es como están escritos el catálogo y las
  /// recetas.
  final String? archivoContenido;

  /// De dónde salen los precios de referencia, para explicarlo.
  final String dondePrecios;

  /// Cuánto de esta moneda equivale, en el súper, a un peso uruguayo: la
  /// mediana entre los alimentos con precio publicado en los dos países
  /// (`relacionConUruguay` en el JSON de precios, redondeada).
  /// Sirve para pasar un presupuesto o un umbral de un país a otro.
  final double factor;

  /// Montos rápidos por mes en la hoja de presupuesto, de ajustado a holgado.
  final List<double> montosSugeridos;
  final double presupuestoMinimo;
  final double presupuestoMaximo;

  /// Si la moneda se escribe con centavos en precios chicos (en Brasil un
  /// plato sale R$ 4,50; en pesos los centavos no se usan).
  bool get conCentavos => factor < 1;

  /// Cómo se escriben los números: "1.250,50", y en Perú "1,250.50".
  String get decimal => this == Pais.peru ? '.' : ',';
  String get miles => this == Pais.peru ? ',' : '.';

  /// Si el signo va después del número: "4,50 €".
  bool get simboloDespues => this == Pais.espana;

  /// [numero] con el signo de la moneda, sin que el renglón corte entre los dos.
  String conSimbolo(String numero) => simboloDespues ? '$numero\u00A0$simbolo' : '$simbolo\u00A0$numero';

  static Pais? porCodigo(String? codigo) {
    for (final p in values) {
      if (p.codigo == codigo) return p;
    }
    return null;
  }

  /// El país según el idioma y la región del teléfono, sin pedir ubicación:
  /// primero una región que la app conozca (es-AR, pt-BR, es-CL); si no hay,
  /// portugués lleva a Brasil; si no, Uruguay.
  static Pais detectar(Iterable<Locale> locales) {
    for (final l in locales) {
      final p = porCodigo(l.countryCode?.toUpperCase());
      if (p != null) return p;
    }
    for (final l in locales) {
      if (l.languageCode == 'pt') return Pais.brasil;
    }
    return Pais.uruguay;
  }

  /// Pasa un monto de [desde] a este país, redondeado a un número cómodo.
  double convertir(double monto, Pais desde) {
    if (desde == this) return monto;
    final crudo = monto / desde.factor * factor;
    final paso = crudo >= 100000 ? 10000.0 : crudo >= 10000 ? 1000.0 : crudo >= 1000 ? 100.0 : factor < 0.05 ? 10.0 : 50.0;
    final redondo = (crudo / paso).round() * paso;
    return redondo.clamp(presupuestoMinimo, presupuestoMaximo);
  }
}

/// El país con el que se arma la interfaz ahora mismo. Lo fija la raíz de la
/// app cada vez que cambia (ver `main.dart`) y lo leen los formatos de
/// moneda y las traducciones, que no tienen acceso a los providers.
Pais paisActual = Pais.uruguay;
