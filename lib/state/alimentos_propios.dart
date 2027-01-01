import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/alimento.dart';
import 'providers.dart';

/// De qué base salió un alimento que no copió la persona.
enum FuenteAlimento {
  openFoodFacts,

  /// Salió de ahí, y la persona comparó o corrigió los números.
  openFoodFactsRevisado,
}

/// Un alimento que no está en el catálogo: lo cargó la persona o lo trajo al
/// escanear un paquete.
class AlimentoPropio {
  const AlimentoPropio(this.alimento, {this.oculto = false, this.codigo, this.fuente});

  final Alimento alimento;

  /// Borrado: no aparece al buscar, pero lo que ya se anotó con él sigue bien.
  final bool oculto;

  /// El código de barras del paquete (ver `leerCodigo`), para reconocerlo la
  /// próxima vez.
  final String? codigo;

  /// null si los números los copió la persona.
  final FuenteAlimento? fuente;

  AlimentoPropio conOculto(bool oculto) => AlimentoPropio(alimento, oculto: oculto, codigo: codigo, fuente: fuente);

  /// Los valores son cada 100 g o ml, como en las etiquetas. [porcion] es lo
  /// que pesa una porción, si el paquete lo dice.
  factory AlimentoPropio.nuevo({
    required String id,
    required String nombre,
    required String unidad,
    required double kcal,
    required double proteina,
    required double carbohidratos,
    required double grasa,
    double? fibra,
    double? azucares,
    double? saturadas,
    double? sodio,
    double? porcion,
    String? codigo,
    FuenteAlimento? fuente,
  }) =>
      AlimentoPropio.fromJson({
        'id': id,
        'nombre': nombre,
        // Un grupo para él solo: nunca reemplaza a otro en una receta.
        'grupo': id,
        'unidad': unidad,
        'kcalPor100': kcal,
        'proteinaPor100': proteina,
        'carbohidratosPor100': carbohidratos,
        'grasaPor100': grasa,
        if (porcion != null) ...{
          'medidas': {'porcion': porcion},
          'medidaInicial': 'porcion',
        },
        'nutrientes': {
          'energia': kcal,
          'proteina': proteina,
          'carbohidratos': carbohidratos,
          'grasa': grasa,
          'fibra': ?fibra,
          'azucares': ?azucares,
          'saturadas': ?saturadas,
          'sodio': ?sodio,
        },
        'codigo': ?codigo,
        'fuente': ?fuente?.name,
      });

  factory AlimentoPropio.fromJson(Map<String, dynamic> json) =>
      AlimentoPropio(
        Alimento.fromJson(json),
        oculto: json['oculto'] == true,
        codigo: json['codigo'] as String?,
        fuente: FuenteAlimento.values.asNameMap()[json['fuente']],
      );

  Map<String, dynamic> toJson() => {
        'id': alimento.id,
        'nombre': alimento.nombre,
        'grupo': alimento.grupo,
        'unidad': alimento.unidad,
        'kcalPor100': alimento.kcalPor100,
        'proteinaPor100': alimento.proteinaPor100,
        'carbohidratosPor100': alimento.carbohidratosPor100,
        'grasaPor100': alimento.grasaPor100,
        if (alimento.medidas.isNotEmpty) ...{
          'medidas': {for (final m in alimento.medidas) m.clave: m.gramos},
          'medidaInicial': alimento.medidaInicial?.clave,
        },
        'nutrientes': alimento.nutrientes,
        'codigo': ?codigo,
        'fuente': ?fuente?.name,
        if (oculto) 'oculto': true,
      };
}

class AlimentosPropiosNotifier extends AsyncNotifier<List<AlimentoPropio>> {
  @override
  Future<List<AlimentoPropio>> build() async => [
        for (final j in await ref.read(repositorioPerfilProvider).cargarAlimentosPropios()) AlimentoPropio.fromJson(j),
      ];

  /// Lo suma o, si ya estaba, lo cambia.
  Future<void> guardar(AlimentoPropio a) async {
    final actual = state.value ?? await future;
    final i = actual.indexWhere((x) => x.alimento.id == a.alimento.id);
    final nuevos = i >= 0 ? ([...actual]..[i] = a) : [...actual, a];
    state = AsyncData(nuevos);
    await ref.read(repositorioPerfilProvider).guardarAlimentosPropios([for (final x in nuevos) x.toJson()]);
  }
}

final alimentosPropiosProvider =
    AsyncNotifierProvider<AlimentosPropiosNotifier, List<AlimentoPropio>>(AlimentosPropiosNotifier.new);

/// Los que la persona borró: no se ofrecen al buscar.
final propiosOcultosProvider = Provider<Set<String>>((ref) => {
      for (final a in ref.watch(alimentosPropiosProvider).value ?? const <AlimentoPropio>[])
        if (a.oculto) a.alimento.id,
    });
