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

/// De dónde viene la receta: las oficiales vienen con la app; las de
/// [usuario] las sube la comunidad y se bajan del servidor.
enum OrigenReceta { oficial, usuario }

/// Estado de publicación de una receta de la comunidad. Las oficiales están
/// siempre publicadas.
enum EstadoReceta {
  borrador('Borrador'),
  pendiente('En revisión'),
  publicada('Publicada'),
  rechazada('Rechazada');

  const EstadoReceta(this.etiqueta);
  final String etiqueta;
}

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
    this.autorNombre,
    this.meGusta = 0,
    this.motivoRechazo,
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

  /// Solo en recetas de la comunidad.
  final String? autorNombre;
  final int meGusta;
  final String? motivoRechazo;

  bool get esDeComunidad => origen == OrigenReceta.usuario;

  double get kcal => ingredientes.fold(0, (s, i) => s + i.kcal);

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
        autorNombre: autorNombre,
        meGusta: meGusta,
        motivoRechazo: motivoRechazo,
      );

  /// La misma receta con otro contador de me gusta (para mostrar al instante
  /// el que acaba de dar la persona).
  Receta conMeGusta(int n) => Receta(
        id: id,
        titulo: titulo,
        descripcion: descripcion,
        tipoComida: tipoComida,
        ingredientes: ingredientes,
        pasos: pasos,
        etiquetas: etiquetas,
        tiempoMinutos: tiempoMinutos,
        rinde: rinde,
        autorId: autorId,
        origen: origen,
        estado: estado,
        autorNombre: autorNombre,
        meGusta: n,
        motivoRechazo: motivoRechazo,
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
