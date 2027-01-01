import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../logic/producto.dart';
import '../models/pais.dart';

/// No se pudo preguntar: sin conexión, o la base no contesta.
class SinRespuesta implements Exception {
  const SinRespuesta();
}

/// Dónde se buscan los productos por su código de barras.
abstract class BuscadorProductos {
  /// El producto, aunque le falten datos; null si no está. Tira
  /// [SinRespuesta] si no se pudo preguntar.
  Future<Producto?> buscar(String codigo);
}

/// Open Food Facts: libre, gratis y sin clave. Solo se le manda el código.
/// Deja leer 15 productos por minuto a cada teléfono, de sobra para escanear.
class OpenFoodFacts implements BuscadorProductos {
  const OpenFoodFacts({this.cliente});

  final http.Client? cliente;

  @override
  Future<Producto?> buscar(String codigo) async {
    final idioma = paisActual.idioma == 'pt' ? 'pt' : 'es';
    final c = cliente ?? http.Client();
    try {
      // La 3.5 cambió cómo vienen los nutrientes; pidiendo la 3.4 los sigue
      // mandando como siempre.
      final r = await c.get(
        Uri.https('world.openfoodfacts.org', '/api/v3.4/product/$codigo.json', {
          'fields': 'product_name,product_name_$idioma,brands,quantity,product_quantity_unit,'
              'serving_size,serving_quantity,serving_quantity_unit,nutriments',
        }),
        headers: {'User-Agent': await _quienPregunta()},
      ).timeout(const Duration(seconds: 12));
      if (r.statusCode == 404) return null;
      if (r.statusCode != 200) throw const SinRespuesta();
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final producto = j['product'];
      return producto is Map<String, dynamic> && producto.isNotEmpty
          ? Producto.deOpenFoodFacts(codigo, producto, idioma: idioma)
          : null;
    } on SinRespuesta {
      rethrow;
    } catch (e) {
      debugPrint('Open Food Facts: $e');
      throw const SinRespuesta();
    } finally {
      if (cliente == null) c.close();
    }
  }

  /// Piden que cada app diga cuál es.
  static Future<String> _quienPregunta() async {
    try {
      return 'Cuchara/${(await PackageInfo.fromPlatform()).version}';
    } catch (_) {
      return 'Cuchara';
    }
  }
}

final buscadorProductosProvider = Provider<BuscadorProductos>((ref) => const OpenFoodFacts());
