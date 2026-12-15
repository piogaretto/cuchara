import 'alimento.dart';
import 'ingrediente.dart';

enum TipoComida {
  desayuno('Desayuno'),
  almuerzo('Almuerzo'),
  merienda('Merienda'),
  cena('Cena'),
  snack('Snack');

  const TipoComida(this.etiqueta);
  final String etiqueta;
}

/// De dónde viene la receta. Hoy solo existen las oficiales (del autor);
/// [usuario] queda reservado para cuando la gente pueda subir las suyas.
enum OrigenReceta { oficial, usuario }

/// Estado de publicación. Pensado para moderar recetas de usuarios a futuro.
enum EstadoReceta { borrador, pendiente, publicada }

class Receta {
  const Receta({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.tipoComida,
    required this.ingredientes,
    required this.pasos,
    this.etiquetas = const [],
    this.tiempoMinutos,
    this.rinde = 1,
    this.autorId = 'autor',
    this.origen = OrigenReceta.oficial,
    this.estado = EstadoReceta.publicada,
  });

  final String id;
  final String titulo;
  final String descripcion;
  final TipoComida tipoComida;

  /// Ingredientes con cantidades para UNA porción.
  final List<Ingrediente> ingredientes;
  final List<String> pasos;
  final List<String> etiquetas;
  final int? tiempoMinutos;

  /// Cuántas porciones salen de la receta tal como se escribe. En el JSON las
  /// cantidades son de la receta entera; acá ya están divididas por porción.
  final int rinde;

  final String autorId;
  final OrigenReceta origen;
  final EstadoReceta estado;

  double get kcal => ingredientes.fold(0, (s, i) => s + i.kcal);

  /// Pesos que cuesta una porción, con los precios del catálogo.
  double get costo => ingredientes.fold(0, (s, i) => s + i.costo);

  Receta conIngredientes(List<Ingrediente> nuevos) => Receta(
        id: id,
        titulo: titulo,
        descripcion: descripcion,
        tipoComida: tipoComida,
        ingredientes: nuevos,
        pasos: pasos,
        etiquetas: etiquetas,
        tiempoMinutos: tiempoMinutos,
        rinde: rinde,
        autorId: autorId,
        origen: origen,
        estado: estado,
      );

  factory Receta.fromJson(Map<String, dynamic> json, Catalogo catalogo) {
    final rinde = json['rinde'] as int? ?? 1;
    return Receta(
        id: json['id'] as String,
        titulo: json['titulo'] as String,
        descripcion: json['descripcion'] as String? ?? '',
        tipoComida: TipoComida.values.byName(json['tipoComida'] as String),
        ingredientes: (json['ingredientes'] as List)
            .map((e) => Ingrediente.fromJson(e as Map<String, dynamic>, catalogo, rinde: rinde))
            .toList(),
        pasos: (json['pasos'] as List? ?? []).cast<String>(),
        etiquetas: (json['etiquetas'] as List? ?? []).cast<String>(),
        tiempoMinutos: json['tiempoMinutos'] as int?,
        rinde: rinde,
        autorId: json['autorId'] as String? ?? 'autor',
        origen: OrigenReceta.values.byName(json['origen'] as String? ?? 'oficial'),
        estado:
            EstadoReceta.values.byName(json['estado'] as String? ?? 'publicada'),
      );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'descripcion': descripcion,
        'tipoComida': tipoComida.name,
        'rinde': rinde,
        'ingredientes': ingredientes.map((i) => i.toJson(rinde: rinde)).toList(),
        'pasos': pasos,
        'etiquetas': etiquetas,
        'tiempoMinutos': tiempoMinutos,
        'autorId': autorId,
        'origen': origen.name,
        'estado': estado.name,
      };
}
