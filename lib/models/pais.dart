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
  ecuador(
    codigo: 'EC',
    nombre: 'Ecuador',
    idioma: 'es',
    tuteo: true,
    // En Ecuador la merienda es la cena.
    palabras: {
      'soja': 'soya',
      'la merienda': 'el refrigerio',
      'merienda': 'refrigerio',
      'meriendas': 'comes de refrigerio',
      'merendar': 'comer de refrigerio',
    },
    simbolo: r'$',
    moneda: 'USD',
    nombreMoneda: 'dólares',
    archivoPrecios: 'assets/precios_ec.json',
    archivoContenido: 'assets/contenido_ec.json',
    dondePrecios: 'tiendas online de Ecuador',
    factor: 0.0194,
    montosSugeridos: [80, 120, 175, 250, 400],
    presupuestoMinimo: 30,
    presupuestoMaximo: 4000,
  ),
  colombia(
    codigo: 'CO',
    nombre: 'Colombia',
    idioma: 'es',
    tuteo: true,
    palabras: {'soja': 'soya'},
    simbolo: r'$',
    moneda: 'COP',
    nombreMoneda: 'pesos',
    archivoPrecios: 'assets/precios_co.json',
    archivoContenido: 'assets/contenido_co.json',
    dondePrecios: 'súper de Bogotá',
    factor: 74,
    montosSugeridos: [300000, 450000, 650000, 950000, 1500000],
    presupuestoMinimo: 110000,
    presupuestoMaximo: 15000000,
  ),
  nicaragua(
    codigo: 'NI',
    nombre: 'Nicaragua',
    idioma: 'es',
    palabras: {'soja': 'soya', 'tildá': 'marcá', 'destildar': 'desmarcar', 'freezá': 'congelá'},
    simbolo: r'C$',
    moneda: 'NIO',
    nombreMoneda: 'córdobas',
    archivoPrecios: 'assets/precios_ni.json',
    archivoContenido: 'assets/contenido_ni.json',
    dondePrecios: 'súper de Managua',
    factor: 1.07,
    montosSugeridos: [4000, 6500, 9500, 14000, 21000],
    presupuestoMinimo: 1600,
    presupuestoMaximo: 210000,
  ),
  honduras(
    codigo: 'HN',
    nombre: 'Honduras',
    idioma: 'es',
    palabras: {'soja': 'soya', 'tildá': 'marcá', 'destildar': 'desmarcar', 'freezá': 'congelá'},
    simbolo: 'L',
    moneda: 'HNL',
    nombreMoneda: 'lempiras',
    archivoPrecios: 'assets/precios_hn.json',
    archivoContenido: 'assets/contenido_hn.json',
    dondePrecios: 'súper de Tegucigalpa',
    factor: 0.44,
    montosSugeridos: [1800, 2600, 4000, 5700, 8800],
    presupuestoMinimo: 650,
    presupuestoMaximo: 88000,
  ),
  elSalvador(
    codigo: 'SV',
    nombre: 'El Salvador',
    idioma: 'es',
    palabras: {'soja': 'soya', 'tildá': 'marcá', 'destildar': 'desmarcar', 'freezá': 'congelá'},
    simbolo: r'$',
    moneda: 'USD',
    nombreMoneda: 'dólares',
    archivoPrecios: 'assets/precios_sv.json',
    archivoContenido: 'assets/contenido_sv.json',
    dondePrecios: 'súper de San Salvador',
    factor: 0.0199,
    montosSugeridos: [80, 120, 180, 260, 400],
    presupuestoMinimo: 30,
    presupuestoMaximo: 4000,
  ),
  guatemala(
    codigo: 'GT',
    nombre: 'Guatemala',
    idioma: 'es',
    palabras: {
      'soja': 'soya', 'tildá': 'marcá', 'destildar': 'desmarcar', 'freezá': 'congelá', //
      'merienda': 'refacción', 'meriendas': 'refacciones', 'merendar': 'refaccionar', 'merendás': 'refaccionás',
    },
    simbolo: 'Q',
    moneda: 'GTQ',
    nombreMoneda: 'quetzales',
    archivoPrecios: 'assets/precios_gt.json',
    archivoContenido: 'assets/contenido_gt.json',
    dondePrecios: 'súper de Ciudad de Guatemala',
    factor: 0.173,
    montosSugeridos: [700, 1000, 1500, 2200, 3400],
    presupuestoMinimo: 250,
    presupuestoMaximo: 35000,
  ),
  // Los comercios marcan en dólares; en bolívares los precios cambiarían cada semana.
  venezuela(
    codigo: 'VE',
    nombre: 'Venezuela',
    idioma: 'es',
    tuteo: true,
    palabras: {'soja': 'soya', 'destildar': 'desmarcar'},
    simbolo: '\$',
    moneda: 'USD',
    nombreMoneda: 'dólares',
    archivoPrecios: 'assets/precios_ve.json',
    archivoContenido: 'assets/contenido_ve.json',
    dondePrecios: 'súper de Venezuela',
    factor: 0.02,
    montosSugeridos: [80, 120, 180, 260, 400],
    presupuestoMinimo: 30,
    presupuestoMaximo: 4000,
  ),
  panama(
    codigo: 'PA',
    nombre: 'Panamá',
    idioma: 'es',
    tuteo: true,
    palabras: {'soja': 'soya', 'destildar': 'desmarcar'},
    simbolo: 'B/.',
    moneda: 'PAB',
    nombreMoneda: 'balboas',
    archivoPrecios: 'assets/precios_pa.json',
    archivoContenido: 'assets/contenido_pa.json',
    dondePrecios: 'súper de Panamá',
    factor: 0.022,
    montosSugeridos: [90, 130, 200, 290, 440],
    presupuestoMinimo: 35,
    presupuestoMaximo: 4400,
  ),
  costaRica(
    codigo: 'CR',
    nombre: 'Costa Rica',
    idioma: 'es',
    palabras: {'soja': 'soya', 'tildá': 'marcá', 'destildar': 'desmarcar', 'freezá': 'congelá'},
    simbolo: '₡',
    moneda: 'CRC',
    nombreMoneda: 'colones',
    archivoPrecios: 'assets/precios_cr.json',
    archivoContenido: 'assets/contenido_cr.json',
    dondePrecios: 'súper de Costa Rica',
    factor: 12,
    montosSugeridos: [48000, 72000, 110000, 160000, 240000],
    presupuestoMinimo: 18000,
    presupuestoMaximo: 2400000,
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
  ),
  mexico(
    codigo: 'MX',
    nombre: 'México',
    idioma: 'es',
    tuteo: true,
    palabras: {'soja': 'soya', 'acá': 'aquí'},
    simbolo: r'$',
    moneda: 'MXN',
    nombreMoneda: 'pesos',
    archivoPrecios: 'assets/precios_mx.json',
    archivoContenido: 'assets/contenido_mx.json',
    dondePrecios: 'súper de Ciudad de México',
    factor: 0.41,
    montosSugeridos: [1700, 2500, 3700, 5300, 8200],
    presupuestoMinimo: 600,
    presupuestoMaximo: 82000,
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

  /// Código ISO 3166 (UY, AR, BR, CL…).
  final String codigo;
  final String nombre;

  /// Idioma de la interfaz y del contenido: 'es' o 'pt'.
  final String idioma;

  /// Si a la persona se le habla de tú y no de vos (ver `l10n/es_tu.dart`).
  final bool tuteo;

  /// Palabras o frases cortas de la interfaz que acá se dicen distinto, en minúscula.
  /// Las de alimentos y recetas van en [archivoContenido].
  final Map<String, String> palabras;

  /// Signo de la moneda: "$", "R$", "Gs.", "Bs", "S/", "B/."….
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

  /// Cómo se escriben los números: "1.250,50", y en Perú, México, Panamá y
  /// Centroamérica (Costa Rica no), "1,250.50".
  String get decimal => _conPunto ? '.' : ',';
  String get miles => _conPunto ? ',' : '.';
  bool get _conPunto => const {peru, nicaragua, honduras, elSalvador, guatemala, panama, mexico}.contains(this);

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
    final paso = crudo >= 100000 ? 10000.0 : crudo >= 10000 ? 1000.0 : crudo >= 1000 ? 100.0 : crudo >= 300 ? 50.0 : 10.0;
    final redondo = (crudo / paso).round() * paso;
    return redondo.clamp(presupuestoMinimo, presupuestoMaximo);
  }
}

/// El país con el que se arma la interfaz ahora mismo. Lo fija la raíz de la
/// app cada vez que cambia (ver `main.dart`) y lo leen los formatos de
/// moneda y las traducciones, que no tienen acceso a los providers.
Pais paisActual = Pais.uruguay;
