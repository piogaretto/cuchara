import 'dart:async';

import 'package:recetas/data/comunidad.dart';
import 'package:recetas/models/alimento.dart';
import 'package:recetas/models/receta.dart';

/// Comunidad falsa con las mismas reglas que la base: solo moderación publica.
class ComunidadEnMemoria implements RepositorioComunidad {
  ComunidadEnMemoria({List<Receta> recetas = const [], this.cuenta});

  Cuenta? cuenta;
  final Map<String, Receta> recetas = {};
  final Set<String> meGusta = {};
  final Set<String> guardadasIds = {};
  final List<(String, MotivoReporte)> reportes = [];
  final _cambios = StreamController<Cuenta?>.broadcast();
  int _sig = 1;

  void sembrar(List<Receta> lista) {
    for (final r in lista) {
      recetas[r.id] = r;
    }
  }

  @override
  bool get disponible => true;
  @override
  Cuenta? get cuentaActual => cuenta;

  @override
  Stream<Cuenta?> cambiosDeCuenta() async* {
    yield cuenta;
    yield* _cambios.stream;
  }

  void _entrar(Cuenta? c) {
    cuenta = c;
    _cambios.add(c);
  }

  @override
  Future<void> ingresar(String email, String clave) async {
    if (clave != 'clave-buena') throw const ErrorComunidad('El email o la contraseña no coinciden.');
    _entrar(Cuenta(id: 'yo', nombre: 'Juan', email: email));
  }

  @override
  Future<bool> crearCuenta(String nombre, String email, String clave) async {
    _entrar(Cuenta(id: 'yo', nombre: nombre, email: email));
    return false;
  }

  @override
  Future<void> recuperarClave(String email) async {}
  @override
  Future<void> cambiarClaveConCodigo(String email, String codigo, String nueva) async {}
  @override
  Future<void> salir() async => _entrar(null);
  @override
  Future<void> borrarCuenta() async {
    recetas.removeWhere((_, r) => r.autorId == cuenta?.id);
    _entrar(null);
  }

  bool _visible(Receta r) =>
      r.estado == EstadoReceta.publicada || r.autorId == cuenta?.id || (cuenta?.esModerador ?? false);

  @override
  Future<List<Receta>> explorar(Catalogo catalogo, OrdenComunidad orden) async {
    final l = recetas.values.where((r) => r.estado == EstadoReceta.publicada).toList();
    if (orden == OrdenComunidad.populares) l.sort((a, b) => b.meGusta.compareTo(a.meGusta));
    return l;
  }

  @override
  Future<List<Receta>> mias(Catalogo catalogo) async =>
      recetas.values.where((r) => r.autorId == cuenta?.id).toList();

  @override
  Future<List<Receta>> guardadas(Catalogo catalogo) async => [
        for (final id in guardadasIds)
          if (recetas[id] case final r? when r.estado == EstadoReceta.publicada) r,
      ];

  @override
  Future<List<Receta>> pendientes(Catalogo catalogo) async =>
      recetas.values.where((r) => r.estado == EstadoReceta.pendiente && _visible(r)).toList();

  @override
  Future<Set<String>> idsMeGusta() async => {...meGusta};
  @override
  Future<Set<String>> idsGuardadas() async => {...guardadasIds};

  @override
  Future<void> ponerMeGusta(String recetaId, bool valor) async {
    final r = recetas[recetaId]!;
    if (valor && meGusta.add(recetaId)) recetas[recetaId] = r.conMeGusta(r.meGusta + 1);
    if (!valor && meGusta.remove(recetaId)) recetas[recetaId] = r.conMeGusta(r.meGusta - 1);
  }

  @override
  Future<void> ponerGuardada(String recetaId, bool valor) async =>
      valor ? guardadasIds.add(recetaId) : guardadasIds.remove(recetaId);

  @override
  Future<Receta> guardarReceta(Receta receta, Catalogo catalogo, {required bool enviar}) async {
    final c = cuenta;
    if (c == null) throw const ErrorComunidad('Tenés que entrar con tu cuenta.');
    final id = receta.id.isEmpty ? 'nueva-${_sig++}' : receta.id;
    final r = Receta(
      id: id,
      titulo: receta.titulo,
      descripcion: receta.descripcion,
      tipoComida: receta.tipoComida,
      ingredientes: receta.ingredientes,
      pasos: receta.pasos,
      etiquetas: receta.etiquetas,
      tiempoMinutos: receta.tiempoMinutos,
      rinde: receta.rinde,
      autorId: c.id,
      autorNombre: c.nombre,
      origen: OrigenReceta.usuario,
      estado: enviar ? EstadoReceta.pendiente : EstadoReceta.borrador,
    );
    recetas[id] = r;
    return r;
  }

  @override
  Future<void> borrarReceta(String id) async => recetas.remove(id);

  @override
  Future<void> reportar(String recetaId, MotivoReporte motivo, String? detalle) async =>
      reportes.add((recetaId, motivo));

  @override
  Future<void> moderar(String recetaId, {required bool publicar, String? motivo}) async {
    if (!(cuenta?.esModerador ?? false)) throw const ErrorComunidad('No.');
    final r = recetas[recetaId]!;
    recetas[recetaId] = Receta(
      id: r.id,
      titulo: r.titulo,
      descripcion: r.descripcion,
      tipoComida: r.tipoComida,
      ingredientes: r.ingredientes,
      pasos: r.pasos,
      etiquetas: r.etiquetas,
      tiempoMinutos: r.tiempoMinutos,
      rinde: r.rinde,
      autorId: r.autorId,
      autorNombre: r.autorNombre,
      origen: r.origen,
      estado: publicar ? EstadoReceta.publicada : EstadoReceta.rechazada,
      motivoRechazo: motivo,
    );
  }
}
