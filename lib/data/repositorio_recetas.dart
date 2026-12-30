import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../l10n/traducir.dart';
import '../models/alimento.dart';
import '../models/pais.dart';
import '../models/receta.dart';

/// Fuente de alimentos y recetas. Hoy hay una sola implementación que lee
/// los JSON incluidos en la app; cuando existan recetas de usuarios se suma
/// una implementación remota (Firebase/Supabase) sin tocar las pantallas.
///
/// [pais] elige los precios (en su moneda) y el idioma de los nombres de
/// alimentos y recetas.
abstract class RepositorioRecetas {
  Future<Catalogo> catalogo([Pais pais = Pais.uruguay]);
  Future<List<Receta>> todas(Catalogo catalogo, [Pais pais = Pais.uruguay]);
}

class RepositorioRecetasAsset implements RepositorioRecetas {
  @override
  Future<Catalogo> catalogo([Pais pais = Pais.uruguay]) async => parsearCatalogo(
        await rootBundle.loadString('assets/alimentos.json'),
        await rootBundle.loadString(pais.archivoPrecios),
        await _contenido(pais),
        await rootBundle.loadString('assets/medidas.json'),
        await rootBundle.loadString('assets/contiene.json'),
      );

  @override
  Future<List<Receta>> todas(Catalogo catalogo, [Pais pais = Pais.uruguay]) async =>
      parsearRecetas(await rootBundle.loadString('assets/recetas.json'), catalogo, await _contenido(pais));

  Future<String?> _contenido(Pais pais) async {
    final archivo = pais.archivoContenido;
    return archivo == null ? null : rootBundle.loadString(archivo);
  }
}

/// [precios] es el contenido de uno de los `assets/precios*.json`: precio por
/// kg (o litro) de cada alimento en la moneda del país, con su fuente y
/// fecha. [contenido] es el de [Pais.archivoContenido] (los nombres que en ese
/// país cambian) o null para dejarlos como en Uruguay. [medidas] es el de
/// `assets/medidas.json`: cuánto pesa cada medida casera. [contiene] es el de
/// `assets/contiene.json`: qué alimentos llevan gluten, leche, carne…
Catalogo parsearCatalogo(String texto, [String? precios, String? contenido, String? medidas, String? contiene]) {
  final contienePorId = contiene == null ? const <String, dynamic>{} : jsonDecode(contiene) as Map<String, dynamic>;
  final medidasPorId = medidas == null ? const <String, dynamic>{} : jsonDecode(medidas) as Map<String, dynamic>;
  final datos = precios == null ? const <String, dynamic>{} : jsonDecode(precios) as Map<String, dynamic>;
  final porId = datos['precios'] as Map<String, dynamic>? ?? const {};
  final fuentes = datos['fuentes'] as Map<String, dynamic>? ?? const {};
  final traduccion = contenido == null ? const <String, dynamic>{} : jsonDecode(contenido) as Map<String, dynamic>;
  final nombres = traduccion['alimentos'] as Map<String, dynamic>? ?? const {};
  final generos = traduccion['generos'] as Map<String, dynamic>? ?? const {};
  String? fuente(String? clave) {
    final f = fuentes[clave] as Map<String, dynamic>?;
    if (f == null) return null;
    final fecha = (f['fecha'] as String?)?.split('-').reversed.join('/');
    return clave == 'estimado' ? 'estimado, sin precio publicado a la vista'.tr : '${f['nombre']}, $fecha';
  }

  return Catalogo(
    (jsonDecode(texto) as List).map((e) {
      final json = e as Map<String, dynamic>;
      final id = json['id'];
      final a = Alimento.fromJson({
        ...json,
        if (nombres[id] != null) 'nombre': nombres[id],
        if (generos[id] != null) 'genero': generos[id],
        if (medidasPorId[id] case final Map<String, dynamic> m) ...{'medidas': m['medidas'], 'medidaInicial': m['inicial']},
        'contiene': ?contienePorId[id],
      });
      final p = porId[a.id] as Map<String, dynamic>?;
      return p == null ? a : a.conPrecio((p['porKg'] as num).toDouble(), fuente(p['fuente'] as String?));
    }),
  );
}

/// Con [contenido], el título, la descripción, los pasos y las etiquetas de
/// cada receta salen de ahí. Lo que no está queda como en recetas.json: el
/// de Argentina trae solo lo que se dice distinto.
List<Receta> parsearRecetas(String texto, Catalogo catalogo, [String? contenido]) {
  final lista = jsonDecode(texto) as List;
  final traduccion = contenido == null ? null : jsonDecode(contenido) as Map<String, dynamic>;
  final recetas = traduccion?['recetas'] as Map<String, dynamic>? ?? const {};
  final etiquetas = traduccion?['etiquetas'] as Map<String, dynamic>? ?? const {};
  return lista
      .map((e) {
        final json = e as Map<String, dynamic>;
        final t = recetas[json['id']] as Map<String, dynamic>?;
        if (t == null) return Receta.fromJson(json, catalogo);
        return Receta.fromJson({
          ...json,
          for (final campo in const ['titulo', 'descripcion', 'pasos'])
            if (t[campo] != null) campo: t[campo],
          if (t['pasos'] != null) 'pasosEscritos': json['pasos'],
          'etiquetas': [for (final x in json['etiquetas'] as List? ?? const []) etiquetas[x] ?? x],
        }, catalogo);
      })
      .where((r) => r.estado == EstadoReceta.publicada)
      .toList();
}
