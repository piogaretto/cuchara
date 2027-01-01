import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart';
import 'package:recetas/data/repositorio_perfil.dart';
import 'package:recetas/data/repositorio_recetas.dart';
import 'package:recetas/models/alimento.dart';
import 'package:recetas/models/dia.dart';
import 'package:recetas/models/diario.dart';
import 'package:recetas/models/pais.dart';
import 'package:recetas/models/perfil.dart';
import 'package:recetas/models/peso.dart';
import 'package:recetas/models/preferencias.dart';
import 'package:recetas/models/receta.dart';
import 'package:recetas/state/providers.dart';
import 'package:recetas/data/apps_telefono.dart';
import 'package:recetas/data/health_connect.dart';
import 'package:recetas/state/entrenamientos.dart';
import 'package:recetas/logic/compartir_salud.dart';
import 'package:recetas/logic/entrenamientos.dart';
import 'package:recetas/logic/recordatorios.dart';
import 'package:recetas/data/notificaciones.dart';
import 'package:recetas/data/productos.dart';
import 'package:recetas/logic/producto.dart';
import 'package:recetas/state/recordatorios.dart';

/// Lee los JSON de verdad, pero desde disco (rootBundle cachea entre tests).
class RecetasDelArchivo implements RepositorioRecetas {
  @override
  Future<Catalogo> catalogo([Pais pais = Pais.uruguay]) async => parsearCatalogo(
        File('assets/alimentos.json').readAsStringSync(),
        File(pais.archivoPrecios).readAsStringSync(),
        _contenido(pais),
        File('assets/medidas.json').readAsStringSync(),
      File('assets/contiene.json').readAsStringSync(),
      );

  @override
  Future<List<Receta>> todas(Catalogo catalogo, [Pais pais = Pais.uruguay]) async =>
      parsearRecetas(File('assets/recetas.json').readAsStringSync(), catalogo, _contenido(pais));

  String? _contenido(Pais pais) => contenidoDelArchivo(pais);
}

class PerfilEnMemoria extends RepositorioPerfil {
  PerfilEnMemoria(this.perfil, [Preferencias? preferencias, List<EntradaDia>? dia, Diario? diario])
      : preferencias = preferencias ?? {},
        dia = dia ?? [],
        diario = diario ?? {};

  Diario diario;

  @override
  Future<Diario> cargarDiario() async => diario;

  @override
  Future<void> guardarDiario(Diario d) async => diario = d;

  Perfil? perfil;
  Preferencias preferencias;
  List<EntradaDia> dia;

  bool guiaVista = false;

  bool healthConnect = false;

  bool pasosActivos = false;

  @override
  Future<bool> cargarPasosActivos() async => pasosActivos;

  @override
  Future<void> guardarPasosActivos(bool activo) async => pasosActivos = activo;

  List<RegistroPeso> pesos = [];

  @override
  Future<List<RegistroPeso>> cargarPesos() async => pesos;

  @override
  Future<void> guardarPesos(List<RegistroPeso> p) async => pesos = p;

  AjustePeso ajustePeso = const AjustePeso();

  @override
  Future<AjustePeso> cargarAjustePeso() async => ajustePeso;

  @override
  Future<void> guardarAjustePeso(AjustePeso a) async => ajustePeso = a;

  @override
  Future<bool> cargarHealthConnect() async => healthConnect;

  @override
  Future<void> guardarHealthConnect(bool activo) async => healthConnect = activo;

  AjusteCompartir compartir = const AjusteCompartir();

  @override
  Future<AjusteCompartir> cargarCompartir() async => compartir;

  @override
  Future<void> guardarCompartir(AjusteCompartir a) async => compartir = a;

  AjustesRecordatorios recordatorios = const AjustesRecordatorios();

  @override
  Future<AjustesRecordatorios> cargarRecordatorios() async => recordatorios;

  @override
  Future<void> guardarRecordatorios(AjustesRecordatorios a) async => recordatorios = a;

  /// Por defecto ya "vistos" (vacío): las pruebas no esperan festejos.
  Set<String>? logrosVistos = {};

  @override
  Future<Set<String>?> cargarLogrosVistos() async => logrosVistos;

  @override
  Future<void> guardarLogrosVistos(Set<String> ids) async => logrosVistos = ids;
  Set<String> tengo = {};

  /// Tildado hoy, salvo que la prueba diga otra cosa.
  String? fechaTengo = claveFecha(DateTime.now());

  @override
  Future<String?> cargarFechaTengo() async => fechaTengo;

  @override
  Future<void> guardarFechaTengo(String fecha) async => fechaTengo = fecha;

  Set<String> favoritas = {};

  @override
  Future<Set<String>> cargarFavoritas() async => favoritas;

  @override
  Future<void> guardarFavoritas(Set<String> ids) async => favoritas = ids;

  Diario plan = {};

  @override
  Future<Diario> cargarPlan() async => plan;

  @override
  Future<void> guardarPlan(Diario p) async => plan = p;

  List<Map<String, dynamic>> alimentosPropios = [];

  @override
  Future<List<Map<String, dynamic>>> cargarAlimentosPropios() async => alimentosPropios;

  @override
  Future<void> guardarAlimentosPropios(List<Map<String, dynamic>> a) async => alimentosPropios = a;

  @override
  Future<Set<String>> cargarTengo() async => tengo;

  @override
  Future<void> guardarTengo(Set<String> ids) async => tengo = ids;

  Map<String, String> elecciones = {};

  @override
  Future<Map<String, String>> cargarElecciones() async => elecciones;

  @override
  Future<void> guardarElecciones(Map<String, String> e) async => elecciones = e;
  Map<String, double> misPrecios = {};

  @override
  Future<Map<String, double>> cargarMisPrecios([Pais pais = Pais.uruguay]) async => misPrecios;

  @override
  Future<void> guardarMisPrecios(Map<String, double> p, [Pais pais = Pais.uruguay]) async => misPrecios = p;

  Pais? pais;

  @override
  Future<Pais?> cargarPais() async => pais;

  @override
  Future<void> guardarPais(Pais? p) async => pais = p;

  @override
  Future<bool> cargarGuiaVista() async => guiaVista;

  @override
  Future<void> guardarGuiaVista() async => guiaVista = true;

  @override
  Future<List<EntradaDia>> cargarDia() async => dia;

  @override
  Future<void> guardarDia(List<EntradaDia> d) async => dia = d;

  @override
  Future<Perfil?> cargar() async => perfil;

  @override
  Future<void> guardar(Perfil p) async => perfil = p;

  @override
  Future<Preferencias> cargarPreferencias() async => preferencias;

  @override
  Future<void> guardarPreferencias(Preferencias p) async => preferencias = p;
}

/// Las recetas que Para vos muestra en cada comida, en las pruebas que las
/// necesitan a la vista (nombre de la comida → id). Se vacía en cada prueba.
Map<String, String> eleccionesDePrueba = {};

List<Override> datosDePrueba(Perfil? perfil,
        [Preferencias? preferencias, List<EntradaDia>? dia, Diario? diario, FuenteEntrenamientos? healthConnect, Pais? pais, Notificador? notificador, PerfilEnMemoria? repositorio]) =>
    [
      repositorioPerfilProvider.overrideWithValue((repositorio ?? PerfilEnMemoria(perfil, preferencias, dia, diario))
        // Las elecciones valen por el día: se cargan como de hoy.
        ..elecciones = {
          if (eleccionesDePrueba.isNotEmpty) '_fecha': claveFecha(soloFecha(DateTime.now())),
          ...eleccionesDePrueba,
        }
        ..healthConnect = healthConnect != null
        ..pais = pais),
      // El país detectado no depende del idioma de la máquina que corre las pruebas.
      paisDetectadoProvider.overrideWithValue(Pais.uruguay),
      repositorioRecetasProvider.overrideWithValue(RecetasDelArchivo()),
      fuenteEntrenamientosProvider.overrideWithValue(healthConnect ?? const SinHealthConnect()),
      appsTelefonoProvider.overrideWithValue(AppsFalsas({'com.hevy', 'com.strava'})),
      notificadorProvider.overrideWithValue(notificador ?? const SinNotificaciones()),
      buscadorProductosProvider.overrideWithValue(ProductosFalsos()),
    ];

/// Open Food Facts de mentira. Con [sinConexion], no contesta.
class ProductosFalsos implements BuscadorProductos {
  ProductosFalsos([this.productos = const {}]);

  final Map<String, Producto> productos;
  bool sinConexion = false;
  final pedidos = <String>[];

  @override
  Future<Producto?> buscar(String codigo) async {
    pedidos.add(codigo);
    if (sinConexion) throw const SinRespuesta();
    return productos[codigo];
  }
}

/// Notificaciones de mentira: guarda lo que se programó.
class NotificadorFalso implements Notificador {
  NotificadorFalso({this.permiso = true});

  bool permiso;
  List<Aviso> programados = [];
  int pedidos = 0;
  final mostrados = <String>[];

  @override
  bool get disponible => true;

  @override
  Future<bool> iniciar(void Function() alTocar) async => false;

  @override
  Future<bool> pedirPermiso() async {
    pedidos++;
    return permiso;
  }

  @override
  Future<void> programar(List<Aviso> avisos) async => programados = avisos;

  @override
  Future<void> mostrarAhora(String titulo, String cuerpo) async => mostrados.add(titulo);
}

/// Las apps del teléfono, de mentira.
class AppsFalsas implements AppsTelefono {
  AppsFalsas([this.estan = const {}]);

  Set<String> estan;
  final abiertas = <String>[];

  @override
  Future<Set<String>> instaladas(List<String> paquetes) async => estan.intersection(paquetes.toSet());

  @override
  Future<Uint8List?> icono(String paquete) async => null;

  @override
  Future<bool> abrir(String paquete) async {
    abiertas.add(paquete);
    return estan.contains(paquete);
  }

  @override
  Future<bool> abrirHealthConnect() async => true;
}

/// Health Connect de mentira, con lo que anotaron las apps.
class HealthConnectFalso implements FuenteEntrenamientos {
  HealthConnectFalso({
    this.sesiones = const [],
    this.activas = const [],
    this.estadoInicial = EstadoHealthConnect.sinPermiso,
    this.pesos = const [],
    this.conPermisoPeso = false,
    this.conPermisoPasos = false,
  });

  List<RegistroPeso> pesos;
  bool conPermisoPeso;

  @override
  Future<bool> permisoPeso() async => conPermisoPeso;

  @override
  Future<bool> pedirPermisoPeso() async => conPermisoPeso = true;

  @override
  Future<List<RegistroPeso>> leerPesos(DateTime desde, DateTime hasta) async =>
      pesos.where((p) => !p.fecha.isBefore(desde) && p.fecha.isBefore(hasta)).toList();

  /// Los pasos del día que juntó Health Connect. null: no se pudo leer.
  int? pasos;
  bool conPermisoPasos;
  bool daPermisoPasos = true;
  int lecturasPasos = 0;

  @override
  Future<bool> permisoPasos() async => conPermisoPasos;

  @override
  Future<bool> pedirPermisoPasos() async => conPermisoPasos = daPermisoPasos;

  @override
  Future<int?> leerPasos(DateTime desde, DateTime hasta) async {
    lecturasPasos++;
    return pasos;
  }

  /// Lo que Cuchara escribió, por id, y cuántas veces escribió.
  final compartido = <String, RegistroCompartido>{};
  int escrituras = 0;
  bool daPermisoEscribir = true;
  bool conPermisoComidas = false;
  bool conPermisoEscribirPeso = false;

  @override
  Future<bool> permisoEscribirComidas() async => conPermisoComidas;

  @override
  Future<bool> pedirPermisoEscribirComidas() async => conPermisoComidas = daPermisoEscribir;

  @override
  Future<bool> permisoEscribirPeso() async => conPermisoEscribirPeso;

  @override
  Future<bool> pedirPermisoEscribirPeso() async => conPermisoEscribirPeso = daPermisoEscribir;

  @override
  Future<bool> escribir(RegistroCompartido r) async {
    escrituras++;
    compartido[r.id] = r;
    return true;
  }

  @override
  Future<bool> borrarCompartido(String id) async => compartido.remove(id) != null;

  @override
  Future<bool> borrarComidas() async {
    compartido.removeWhere((id, _) => esIdDeComida(id));
    return true;
  }

  @override
  Future<bool> borrarPesos() async {
    compartido.removeWhere((id, _) => !esIdDeComida(id));
    return true;
  }

  List<SesionEjercicio> sesiones;
  List<RegistroCalorias> activas;
  EstadoHealthConnect estadoInicial;
  int lecturas = 0;

  @override
  Future<EstadoHealthConnect> estado() async => estadoInicial;

  @override
  Future<bool> pedirPermiso() async {
    estadoInicial = EstadoHealthConnect.conPermiso;
    return true;
  }

  @override
  Future<void> instalar() async {}

  @override
  Future<(List<SesionEjercicio>, List<RegistroCalorias>)> leer(DateTime desde, DateTime hasta) async {
    lecturas++;
    return (
      sesiones.where((s) => !s.inicio.isBefore(desde) && s.inicio.isBefore(hasta)).toList(),
      activas.where((r) => r.fin.isAfter(desde) && r.inicio.isBefore(hasta)).toList(),
    );
  }
}



/// Los nombres propios de [pais], o null si usa los de siempre (Uruguay).
String? contenidoDelArchivo(Pais pais) =>
    pais.archivoContenido == null ? null : File(pais.archivoContenido!).readAsStringSync();

Catalogo catalogoDelArchivo([Pais pais = Pais.uruguay]) => parsearCatalogo(
      File('assets/alimentos.json').readAsStringSync(),
      File(pais.archivoPrecios).readAsStringSync(),
      contenidoDelArchivo(pais),
      File('assets/medidas.json').readAsStringSync(),
      File('assets/contiene.json').readAsStringSync(),
    );

const perfilEjemplo = Perfil(
  gastoBase: 2000,
  gastoExtraPuesto: 500,
  objetivo: Objetivo.bajar,
  sexo: Sexo.hombre,
  edad: 30,
  pesoKg: 75,
  alturaCm: 178,
);
