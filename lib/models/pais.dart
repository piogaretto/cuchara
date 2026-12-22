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
  );

  const Pais({
    required this.codigo,
    required this.nombre,
    required this.idioma,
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

  /// Código ISO 3166 (UY, AR, BR).
  final String codigo;
  final String nombre;

  /// Idioma de la interfaz y del contenido: 'es' o 'pt'.
  final String idioma;

  /// Signo de la moneda: "$" o "R$".
  final String simbolo;

  /// Código ISO 4217 de la moneda.
  final String moneda;

  /// Cómo se nombra la moneda en una frase: "en pesos", "en reales".
  final String nombreMoneda;

  /// JSON con el precio de referencia de cada alimento, en esta moneda.
  final String archivoPrecios;

  /// JSON con los nombres de alimentos y recetas que en este país se dicen
  /// distinto (en Argentina, batata y no boniato; en Brasil, todo en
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

  static Pais? porCodigo(String? codigo) {
    for (final p in values) {
      if (p.codigo == codigo) return p;
    }
    return null;
  }

  /// El país según el idioma y la región del teléfono, sin pedir ubicación:
  /// primero una región que la app conozca (es-AR, pt-BR, es-UY); si no hay,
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
    final paso = crudo >= 100000 ? 10000.0 : crudo >= 10000 ? 1000.0 : crudo >= 1000 ? 100.0 : 50.0;
    final redondo = (crudo / paso).round() * paso;
    return redondo.clamp(presupuestoMinimo, presupuestoMaximo);
  }
}

/// El país con el que se arma la interfaz ahora mismo. Lo fija la raíz de la
/// app cada vez que cambia (ver `main.dart`) y lo leen los formatos de
/// moneda y las traducciones, que no tienen acceso a los providers.
Pais paisActual = Pais.uruguay;
