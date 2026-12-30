/// Lo que Cuchara le pasa a otras apps (Samsung Health, Google Health,
/// Strava…) por Health Connect: lo que se comió y el peso anotado a mano.
library;

import '../models/dia.dart';
import '../models/diario.dart';
import '../models/peso.dart';
import '../models/receta.dart';
import 'analisis_dia.dart';
import 'nutrientes.dart';

/// Cuántos días para atrás se mantienen al día en Health Connect: alcanza
/// para lo que se corrige en el diario sin reescribir la historia.
const diasCompartidos = 14;

const _prefijoComida = 'cuchara-comida-';
const _prefijoPeso = 'cuchara-peso-';

/// Algo para escribir en Health Connect. El [id] es siempre el mismo para el
/// mismo día y comida, así escribirlo de nuevo lo reemplaza.
sealed class RegistroCompartido {
  const RegistroCompartido({required this.id, required this.inicio, required this.fin});

  final String id;
  final DateTime inicio;
  final DateTime fin;

  /// Cambia solo si cambia el contenido: si es igual a la última enviada, no
  /// se escribe de nuevo.
  String get firma;
}

class ComidaCompartida extends RegistroCompartido {
  const ComidaCompartida({
    required super.id,
    required super.inicio,
    required super.fin,
    required this.tipo,
    required this.nombre,
    required this.nutrientes,
  });

  /// null para los alimentos sueltos: el diario no dice en qué comida fueron.
  final TipoComida? tipo;
  final String nombre;

  /// Por clave de `alimentos.json`, en kcal (energía) o gramos (el resto).
  /// Lo que la base no sabe de ningún alimento no está.
  final Map<String, double> nutrientes;

  @override
  String get firma => [
        nombre,
        for (final c in nutrientes.keys.toList()..sort()) '$c=${nutrientes[c]!.toStringAsPrecision(4)}',
      ].join('|');
}

class PesoCompartido extends RegistroCompartido {
  const PesoCompartido({required super.id, required super.inicio, required this.kg}) : super(fin: inicio);

  final double kg;

  @override
  String get firma => kg.toStringAsFixed(1);
}

/// Las fechas (`aaaa-mm-dd`) que se comparten, la de hoy primero.
List<String> fechasCompartidas(DateTime hoy) =>
    [for (var i = 0; i < diasCompartidos; i++) claveFecha(DateTime(hoy.year, hoy.month, hoy.day - i))];

String idComida(String fecha, TipoComida? tipo) => '$_prefijoComida$fecha-${tipo?.name ?? 'sueltos'}';
String idPeso(String fecha) => '$_prefijoPeso$fecha';

bool esIdDeComida(String id) => id.startsWith(_prefijoComida);

/// La fecha que lleva un id de los de arriba.
String fechaDeId(String id) {
  final resto = id.substring(esIdDeComida(id) ? _prefijoComida.length : _prefijoPeso.length);
  return resto.substring(0, 10);
}

/// El diario no guarda la hora: se usa la habitual de cada comida.
DateTime _horaDe(TipoComida? tipo, DateTime dia) {
  final (hora, minuto) = switch (tipo) {
    TipoComida.desayuno => (8, 0),
    TipoComida.almuerzo => (12, 30),
    TipoComida.merienda => (17, 0),
    TipoComida.cena => (21, 0),
    TipoComida.snack => (15, 30),
    null => (12, 0),
  };
  return DateTime(dia.year, dia.month, dia.day, hora, minuto);
}

const _loQueDura = Duration(minutes: 15);

/// Nunca en el futuro: si la hora habitual no llegó, vale la de ahora.
DateTime _sinPasarse(DateTime d, DateTime ahora, Duration dura) =>
    d.add(dura).isAfter(ahora) ? ahora.subtract(dura) : d;

double _enGramos(double v, String unidad) => switch (unidad) {
      'mg' => v / 1000,
      'µg' => v / 1000000,
      _ => v,
    };

/// Lo que suman [consumos], en las unidades de [ComidaCompartida.nutrientes].
Map<String, double> _sumar(List<Consumo> consumos) {
  double total(double Function(Consumo) por100) => consumos.fold(0, (s, c) => s + por100(c) * c.cantidad / 100);
  final suma = {
    'energia': total((c) => c.alimento.kcalPor100),
    'proteina': total((c) => c.alimento.proteinaPor100),
    'carbohidratos': total((c) => c.alimento.carbohidratosPor100),
    'grasa': total((c) => c.alimento.grasaPor100),
  };
  for (final n in nutrientes) {
    if (n.suma != null || suma.containsKey(n.clave)) continue;
    if (!consumos.any((c) => c.alimento.nutrientes[n.clave] != null)) continue;
    suma[n.clave] = _enGramos(total((c) => c.alimento.nutrientes[n.clave] ?? 0), n.unidad);
  }
  return suma;
}

/// Las comidas de un día del diario, una por tipo (los alimentos sueltos van
/// juntos). null si alguna entrada no se pudo resolver (por ejemplo, una
/// receta de la comunidad sin conexión): mejor no tocar ese día que mandarlo
/// a medias.
List<ComidaCompartida>? comidasCompartidas({
  required String fecha,
  required List<EntradaDia> entradas,
  required List<List<Consumo>> consumos,
  required Map<String, Receta> recetas,
  required DateTime ahora,
}) {
  if (consumos.length != entradas.length || consumos.any((c) => c.isEmpty)) return null;
  final porTipo = <TipoComida?, (List<String>, List<Consumo>)>{};
  for (final (i, e) in entradas.indexed) {
    final receta = e is EntradaReceta ? recetas[e.recetaId] : null;
    final (nombres, todo) = porTipo.putIfAbsent(e is EntradaAlimento ? e.comida : receta?.tipoComida, () => ([], []));
    nombres.add(receta?.titulo ?? consumos[i].first.alimento.nombre);
    todo.addAll(consumos[i]);
  }
  final dia = fechaDeClave(fecha);
  return [
    for (final MapEntry(key: tipo, value: (nombres, todo)) in porTipo.entries)
      () {
        final inicio = _sinPasarse(_horaDe(tipo, dia), ahora, _loQueDura);
        return ComidaCompartida(
          id: idComida(fecha, tipo),
          inicio: inicio,
          fin: inicio.add(_loQueDura),
          tipo: tipo,
          nombre: nombres.join(', '),
          nutrientes: _sumar(todo),
        );
      }(),
  ];
}

/// Las pesadas a mano de las [fechas] que se comparten.
List<PesoCompartido> pesosCompartidos(List<RegistroPeso> pesadas, List<String> fechas, DateTime ahora) => [
      for (final p in pesadas)
        if (p.aMano && fechas.contains(claveFecha(p.fecha)))
          PesoCompartido(
            id: idPeso(claveFecha(p.fecha)),
            inicio: _sinPasarse(DateTime(p.fecha.year, p.fecha.month, p.fecha.day, 8), ahora, Duration.zero),
            kg: p.kg,
          ),
    ];

/// Qué quiere compartir la persona y qué se mandó ya.
class AjusteCompartir {
  const AjusteCompartir({this.comidas = false, this.peso = false, this.enviado = const {}});

  final bool comidas;
  final bool peso;

  /// La firma de lo último que se escribió, por id.
  final Map<String, String> enviado;

  bool get activo => comidas || peso;

  AjusteCompartir copiar({bool? comidas, bool? peso, Map<String, String>? enviado}) => AjusteCompartir(
        comidas: comidas ?? this.comidas,
        peso: peso ?? this.peso,
        enviado: enviado ?? this.enviado,
      );

  Map<String, dynamic> toJson() => {'comidas': comidas, 'peso': peso, 'enviado': enviado};

  static AjusteCompartir fromJson(Map<String, dynamic> j) => AjusteCompartir(
        comidas: j['comidas'] as bool? ?? false,
        peso: j['peso'] as bool? ?? false,
        enviado: (j['enviado'] as Map<String, dynamic>? ?? const {}).cast<String, String>(),
      );
}
