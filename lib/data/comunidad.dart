import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config_supabase.dart';

import '../models/alimento.dart';
import '../models/ingrediente.dart';
import '../models/receta.dart';
import '../l10n/traducir.dart';

/// La persona con su cuenta de la comunidad.
class Cuenta {
  const Cuenta({required this.id, required this.nombre, this.email, this.esModerador = false});

  final String id;
  final String nombre;
  final String? email;
  final bool esModerador;
}

/// Estrellas de una receta: suma y cantidad de calificaciones.
class Puntaje {
  const Puntaje(this.suma, this.cantidad);
  static const nada = Puntaje(0, 0);

  final int suma;
  final int cantidad;

  double get promedio => cantidad == 0 ? 0 : suma / cantidad;

  /// Para ordenar: promedio "bayesiano", que arranca como si tuviera 3 votos
  /// de 3,5 estrellas. Así una receta con un solo 5 no le gana a una con
  /// cuarenta votos de 4,8.
  double get ranking => (suma + 3 * 3.5) / (cantidad + 3);

  Puntaje mas(int estrellas, {int votos = 1}) => Puntaje(suma + estrellas, cantidad + votos);
}

enum MotivoReporte {
  spam('Spam o publicidad'),
  ofensiva('Ofensiva'),
  peligrosa('Peligrosa para la salud'),
  incorrecta('Datos o cantidades incorrectos'),
  otro('Otro motivo');

  const MotivoReporte(this._etiqueta);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
}

/// Un error para mostrarle a la persona tal cual.
class ErrorComunidad implements Exception {
  const ErrorComunidad(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// Cuentas y recetas de la comunidad. Las pantallas solo conocen esta
/// interfaz: la implementación real habla con Supabase y en los tests se usa
/// una en memoria.
abstract class RepositorioComunidad {
  /// false si la app se compiló sin servidor: no se muestra nada de comunidad.
  bool get disponible;

  Cuenta? get cuentaActual;

  /// Quién tiene la sesión abierta en este teléfono, sin preguntarle al
  /// servidor: se sabe también sin conexión. null si nadie entró.
  String? get usuarioId;

  /// Emite cada vez que alguien entra o sale.
  Stream<Cuenta?> cambiosDeCuenta();

  Future<void> ingresar(String email, String clave);

  /// true si se puede entrar con la cuenta de Google del teléfono.
  bool get conGoogle;

  /// Elige una cuenta de Google y entra (o crea la cuenta la primera vez).
  /// Si la persona cancela, termina sin error y sin sesión.
  Future<void> entrarConGoogle();

  /// Devuelve true si hace falta confirmar el email antes de entrar.
  Future<bool> crearCuenta(String nombre, String email, String clave);
  /// Manda un código de 6 dígitos al email para cambiar la contraseña.
  Future<void> recuperarClave(String email);
  Future<void> cambiarClaveConCodigo(String email, String codigo, String nueva);
  Future<void> salir();
  Future<void> borrarCuenta();

  /// Todas las publicadas, de la más nueva a la más vieja.
  Future<List<Receta>> explorar(Catalogo catalogo);
  Future<List<Receta>> mias(Catalogo catalogo);
  Future<List<Receta>> guardadas(Catalogo catalogo);
  Future<List<Receta>> pendientes(Catalogo catalogo);

  Future<Set<String>> idsGuardadas();
  Future<void> ponerGuardada(String recetaId, bool valor);

  /// Estrellas de todas las recetas calificadas, por [Receta.ref].
  Future<Map<String, Puntaje>> puntajes();

  /// Las estrellas que puso la persona, por [Receta.ref].
  Future<Map<String, int>> misEstrellas();

  /// De 1 a 5, o null para sacar la calificación.
  Future<void> calificar(String ref, int? estrellas);

  /// Crea (si [receta] no tiene id) o actualiza. [enviar] la manda a revisión;
  /// si no, queda privada.
  Future<Receta> guardarReceta(Receta receta, Catalogo catalogo, {required bool enviar});
  Future<void> borrarReceta(String id);

  Future<void> reportar(String recetaId, MotivoReporte motivo, String? detalle);
  Future<void> moderar(String recetaId, {required bool publicar, String? motivo});

  /// La receta propia pasa a privada, o se manda a revisión para compartirla.
  Future<void> cambiarVisibilidad(String recetaId, {required bool compartir});
}

/// La app sin servidor configurado.
class ComunidadDesactivada implements RepositorioComunidad {
  const ComunidadDesactivada();

  @override
  bool get disponible => false;
  @override
  Cuenta? get cuentaActual => null;
  @override
  String? get usuarioId => null;
  @override
  Stream<Cuenta?> cambiosDeCuenta() => Stream.value(null);

  Never _no() => throw ErrorComunidad('La comunidad no está disponible en esta versión.'.tr);

  @override
  Future<void> ingresar(String email, String clave) async => _no();
  @override
  bool get conGoogle => false;
  @override
  Future<void> entrarConGoogle() async => _no();
  @override
  Future<bool> crearCuenta(String nombre, String email, String clave) async => _no();
  @override
  Future<void> recuperarClave(String email) async => _no();
  @override
  Future<void> cambiarClaveConCodigo(String email, String codigo, String nueva) async => _no();
  @override
  Future<void> salir() async {}
  @override
  Future<void> borrarCuenta() async => _no();
  @override
  Future<List<Receta>> explorar(Catalogo catalogo) async => const [];
  @override
  Future<List<Receta>> mias(Catalogo catalogo) async => const [];
  @override
  Future<List<Receta>> guardadas(Catalogo catalogo) async => const [];
  @override
  Future<List<Receta>> pendientes(Catalogo catalogo) async => const [];
  @override
  Future<Set<String>> idsGuardadas() async => const {};
  @override
  Future<void> ponerGuardada(String recetaId, bool valor) async => _no();
  @override
  Future<Map<String, Puntaje>> puntajes() async => const {};
  @override
  Future<Map<String, int>> misEstrellas() async => const {};
  @override
  Future<void> calificar(String ref, int? estrellas) async => _no();
  @override
  Future<Receta> guardarReceta(Receta receta, Catalogo catalogo, {required bool enviar}) async => _no();
  @override
  Future<void> borrarReceta(String id) async => _no();
  @override
  Future<void> reportar(String recetaId, MotivoReporte motivo, String? detalle) async => _no();
  @override
  Future<void> moderar(String recetaId, {required bool publicar, String? motivo}) async => _no();
  @override
  Future<void> cambiarVisibilidad(String recetaId, {required bool compartir}) async => _no();
}

// ─── Conversión entre filas de la base y Receta ──────────────────────────────

// Hay más de una relación recetas↔perfiles (autor y guardadas): se nombra la del autor.
const _columnas = '*, autor:perfiles!recetas_autor_id_fkey(nombre)';

/// Convierte una fila de `recetas`. Devuelve null si usa un alimento que esta
/// versión de la app no conoce (la subieron con una versión más nueva).
///
/// Como en assets/recetas.json, las cantidades guardadas son de la receta
/// entera, que da `rinde` porciones; acá se pasan a una porción.
Receta? recetaDeFila(Map<String, dynamic> f, Catalogo catalogo) {
  final rinde = f['rinde'] as int? ?? 1;
  final ingredientes = <Ingrediente>[];
  for (final e in (f['ingredientes'] as List)) {
    final m = e as Map<String, dynamic>;
    if (catalogo.buscar(m['alimento'] as String? ?? '') == null) return null;
    ingredientes.add(Ingrediente.fromJson(m, catalogo, rinde: rinde));
  }
  return Receta(
    id: f['id'] as String,
    titulo: f['titulo'] as String,
    descripcion: f['descripcion'] as String? ?? '',
    tipoComida: TipoComida.values.byName(f['tipo_comida'] as String),
    ingredientes: ingredientes,
    pasos: (f['pasos'] as List? ?? const []).cast<String>(),
    etiquetas: (f['etiquetas'] as List? ?? const []).cast<String>(),
    tiempoMinutos: f['tiempo_minutos'] as int?,
    rinde: rinde,
    autorId: f['autor_id'] as String,
    origen: OrigenReceta.usuario,
    estado: EstadoReceta.values.byName(f['estado'] as String),
    autorNombre: (f['autor'] as Map<String, dynamic>?)?['nombre'] as String?,
    motivoRechazo: f['motivo_rechazo'] as String?,
  );
}

Map<String, dynamic> filaDeReceta(Receta r, {required bool enviar}) => {
      'titulo': r.titulo.trim(),
      'descripcion': r.descripcion.trim(),
      'tipo_comida': r.tipoComida.name,
      'tiempo_minutos': r.tiempoMinutos,
      'etiquetas': r.etiquetas,
      'rinde': r.rinde,
      'ingredientes': r.ingredientes.map((i) => i.toJson(rinde: r.rinde)).toList(),
      'pasos': r.pasos,
      'estado': enviar ? EstadoReceta.pendiente.name : EstadoReceta.borrador.name,
    };

/// La fila entera, como la devuelve la base: para la copia del teléfono.
Map<String, dynamic> filaCompletaDeReceta(Receta r) => {
      ...filaDeReceta(r, enviar: false),
      'id': r.id,
      'autor_id': r.autorId,
      'estado': r.estado.name,
      if (r.autorNombre != null) 'autor': {'nombre': r.autorNombre},
      'motivo_rechazo': ?r.motivoRechazo,
    };

List<Receta> _convertir(List<dynamic> filas, Catalogo catalogo) => [
      for (final f in filas) ?recetaDeFila(f as Map<String, dynamic>, catalogo),
    ];

// ─── Supabase ────────────────────────────────────────────────────────────────

class ComunidadSupabase implements RepositorioComunidad {
  ComunidadSupabase(this._db);

  final SupabaseClient _db;
  Cuenta? _cuenta;

  @override
  bool get disponible => true;

  @override
  Cuenta? get cuentaActual => _cuenta;

  @override
  String? get usuarioId => _db.auth.currentUser?.id;

  String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw ErrorComunidad('Tenés que entrar con tu cuenta.'.tr);
    return id;
  }

  Future<Cuenta?> _cargarCuenta(User? user) async {
    if (user == null) return _cuenta = null;
    try {
      final p = await _db.from('perfiles').select('nombre, es_moderador').eq('id', user.id).maybeSingle();
      return _cuenta = Cuenta(
        id: user.id,
        email: user.email,
        nombre: p?['nombre'] as String? ?? user.email ?? 'Vos'.tr,
        esModerador: p?['es_moderador'] as bool? ?? false,
      );
    } catch (_) {
      // Sin conexión: igual está adentro, con lo que sabemos de la sesión.
      return _cuenta = Cuenta(id: user.id, email: user.email, nombre: user.email ?? 'Vos'.tr);
    }
  }

  @override
  Stream<Cuenta?> cambiosDeCuenta() async* {
    yield await _cargarCuenta(_db.auth.currentUser);
    // Sin conexión, renovar la sesión falla y el error llega por acá: la
    // persona sigue adentro.
    await for (final evento in _db.auth.onAuthStateChange.handleError((_) {})) {
      if (evento.event case AuthChangeEvent.signedIn || AuthChangeEvent.signedOut || AuthChangeEvent.userUpdated) {
        yield await _cargarCuenta(evento.session?.user);
      }
    }
  }

  Future<T> _traducir<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on AuthException catch (e) {
      throw ErrorComunidad(_mensajeAuth(e));
    } on PostgrestException catch (e) {
      // Los raise de la base (P0001) ya vienen escritos para la persona.
      throw ErrorComunidad(e.code == 'P0001' ? e.message : 'No se pudo completar. Probá de nuevo en un rato.'.tr);
    } on ErrorComunidad {
      rethrow;
    } catch (_) {
      throw ErrorComunidad('No hay conexión. Probá de nuevo en un rato.'.tr);
    }
  }

  String _mensajeAuth(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('token') && (m.contains('expired') || m.contains('invalid'))) {
      return 'El código no es válido o ya venció. Pedí otro.'.tr;
    }
    if (m.contains('invalid login')) return 'El email o la contraseña no coinciden.'.tr;
    if (m.contains('already registered')) return 'Ya hay una cuenta con ese email. Probá entrar.'.tr;
    if (m.contains('email not confirmed')) return 'Falta confirmar el email: revisá tu correo.'.tr;
    if (m.contains('password')) return 'La contraseña tiene que tener al menos 6 caracteres.'.tr;
    if (m.contains('rate limit')) return 'Demasiados intentos. Esperá unos minutos.'.tr;
    return 'No se pudo entrar: ${e.message}'.tr;
  }

  @override
  Future<void> ingresar(String email, String clave) =>
      _traducir(() => _db.auth.signInWithPassword(email: email.trim(), password: clave));

  @override
  Future<bool> crearCuenta(String nombre, String email, String clave) => _traducir(() async {
        final r = await _db.auth.signUp(email: email.trim(), password: clave, data: {'nombre': nombre.trim()});
        return r.session == null;
      });

  @override
  Future<void> recuperarClave(String email) => _traducir(() => _db.auth.resetPasswordForEmail(email.trim()));

  @override
  Future<void> cambiarClaveConCodigo(String email, String codigo, String nueva) => _traducir(() async {
        await _db.auth.verifyOTP(email: email.trim(), token: codigo.trim(), type: OtpType.recovery);
        await _db.auth.updateUser(UserAttributes(password: nueva));
      });

  @override
  bool get conGoogle => googleWebClientId.isNotEmpty && defaultTargetPlatform == TargetPlatform.android;

  Future<void>? _googleListo;

  @override
  Future<void> entrarConGoogle() async {
    final google = GoogleSignIn.instance;
    try {
      await (_googleListo ??= google.initialize(serverClientId: googleWebClientId));
      final cuenta = await google.authenticate();
      final idToken = cuenta.authentication.idToken;
      if (idToken == null) throw ErrorComunidad('Google no devolvió la cuenta. Probá de nuevo.'.tr);
      // Supabase comprueba la firma del token y que sea para nuestro cliente
      // web; la primera vez crea la cuenta (y el trigger, el perfil).
      await _traducir(() => _db.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken));
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) {
        return;
      }
      _googleListo = null;
      throw ErrorComunidad(e.code == GoogleSignInExceptionCode.clientConfigurationError ||
              e.code == GoogleSignInExceptionCode.providerConfigurationError
          ? 'Entrar con Google todavía no está configurado en esta versión.'.tr
          : 'No se pudo entrar con Google. Probá de nuevo.'.tr);
    }
  }

  @override
  Future<void> salir() async {
    if (_googleListo != null) {
      // Si no, la próxima vez Google entra directo con la misma cuenta.
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    await _db.auth.signOut();
  }

  @override
  Future<void> borrarCuenta() => _traducir(() async {
        await _db.rpc<void>('borrar_mi_cuenta');
        await salir();
      });

  @override
  Future<List<Receta>> explorar(Catalogo catalogo) => _traducir(() async {
        final filas = await _db
            .from('recetas')
            .select(_columnas)
            .eq('estado', 'publicada')
            .order('publicada_en', ascending: false)
            .limit(500);
        return _convertir(filas, catalogo);
      });

  @override
  Future<List<Receta>> mias(Catalogo catalogo) => _traducir(() async {
        final filas =
            await _db.from('recetas').select(_columnas).eq('autor_id', _uid).order('actualizada_en', ascending: false);
        return _convertir(filas, catalogo);
      });

  @override
  Future<List<Receta>> guardadas(Catalogo catalogo) => _traducir(() async {
        if (_db.auth.currentUser == null) return const <Receta>[];
        final filas = await _db
            .from('guardadas')
            .select('creado_en, receta:recetas($_columnas)')
            .eq('usuario_id', _uid)
            .order('creado_en', ascending: false);
        return _convertir(
          [for (final f in filas) if (f['receta'] != null) f['receta']],
          catalogo,
        );
      });

  @override
  Future<List<Receta>> pendientes(Catalogo catalogo) => _traducir(() async {
        final filas =
            await _db.from('recetas').select(_columnas).eq('estado', 'pendiente').order('actualizada_en').limit(100);
        return _convertir(filas, catalogo);
      });

  Future<Set<String>> _ids(String tabla) => _traducir(() async {
        if (_db.auth.currentUser == null) return <String>{};
        final filas = await _db.from(tabla).select('receta_id').eq('usuario_id', _uid);
        return {for (final f in filas) f['receta_id'] as String};
      });

  @override
  Future<Set<String>> idsGuardadas() => _ids('guardadas');

  @override
  Future<Map<String, Puntaje>> puntajes() => _traducir(() async {
        final filas = await _db.from('puntajes').select().gt('cantidad', 0).limit(5000);
        return {
          for (final f in filas) f['receta_ref'] as String: Puntaje(f['suma'] as int, f['cantidad'] as int),
        };
      });

  @override
  Future<Map<String, int>> misEstrellas() => _traducir(() async {
        if (_db.auth.currentUser == null) return <String, int>{};
        final filas = await _db.from('calificaciones').select('receta_ref, estrellas').eq('usuario_id', _uid);
        return {for (final f in filas) f['receta_ref'] as String: f['estrellas'] as int};
      });

  @override
  Future<void> calificar(String ref, int? estrellas) => _traducir(() async {
        final uid = _uid;
        if (estrellas == null) {
          await _db.from('calificaciones').delete().eq('usuario_id', uid).eq('receta_ref', ref);
        } else {
          await _db.from('calificaciones').upsert({
            'usuario_id': uid,
            'receta_ref': ref,
            'estrellas': estrellas,
            'actualizado_en': DateTime.now().toUtc().toIso8601String(),
          });
        }
      });

  Future<void> _poner(String tabla, String recetaId, bool valor) => _traducir(() async {
        final uid = _uid;
        if (valor) {
          await _db.from(tabla).upsert({'usuario_id': uid, 'receta_id': recetaId}, ignoreDuplicates: true);
        } else {
          await _db.from(tabla).delete().eq('usuario_id', uid).eq('receta_id', recetaId);
        }
      });

  @override
  Future<void> ponerGuardada(String recetaId, bool valor) => _poner('guardadas', recetaId, valor);

  @override
  Future<Receta> guardarReceta(Receta receta, Catalogo catalogo, {required bool enviar}) => _traducir(() async {
        _uid;
        final fila = filaDeReceta(receta, enviar: enviar);
        final Map<String, dynamic> r = receta.id.isEmpty
            ? await _db.from('recetas').insert(fila).select(_columnas).single()
            : await _db.from('recetas').update(fila).eq('id', receta.id).select(_columnas).single();
        return recetaDeFila(r, catalogo)!;
      });

  @override
  Future<void> borrarReceta(String id) => _traducir(() => _db.from('recetas').delete().eq('id', id));

  @override
  Future<void> reportar(String recetaId, MotivoReporte motivo, String? detalle) => _traducir(() async {
        try {
          await _db.from('reportes').insert({
            'receta_id': recetaId,
            'usuario_id': _uid,
            'motivo': motivo.name,
            if (detalle != null && detalle.trim().isNotEmpty) 'detalle': detalle.trim(),
          });
        } on PostgrestException catch (e) {
          if (e.code == '23505') return; // ya la había reportado
          rethrow;
        }
      });

  @override
  Future<void> cambiarVisibilidad(String recetaId, {required bool compartir}) => _traducir(() => _db
      .from('recetas')
      .update({'estado': compartir ? EstadoReceta.pendiente.name : EstadoReceta.borrador.name})
      .eq('id', recetaId));

  @override
  Future<void> moderar(String recetaId, {required bool publicar, String? motivo}) => _traducir(() async {
        await _db.from('recetas').update({
          'estado': publicar ? 'publicada' : 'rechazada',
          if (!publicar) 'motivo_rechazo': (motivo == null || motivo.trim().isEmpty) ? null : motivo.trim(),
        }).eq('id', recetaId);
        if (publicar) {
          await _db.from('reportes').update({'resuelto': true}).eq('receta_id', recetaId);
        }
      });
}
