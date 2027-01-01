import 'dart:convert';

import 'package:http/http.dart' as http;

/// Dónde publica la app sus versiones. GitHub redirige `latest/download/`
/// al archivo de la última Release, así que la URL no cambia nunca.
///
/// Las descargas viven en un repo público aparte, que tiene solo las
/// Releases (el código queda privado). Si ahí todavía no hay nada, se fija
/// en el repo de siempre, que es donde miran las versiones viejas.
/// Se puede cambiar al compilar con `--dart-define=URL_ACTUALIZACIONES=...`.
const _urlCompilada = String.fromEnvironment('URL_ACTUALIZACIONES');

const urlsActualizaciones = <String>[
  if (_urlCompilada != '') _urlCompilada,
  'https://github.com/piogaretto/cuchara-descargas/releases/latest/download/version.json',
  'https://github.com/piogaretto/cuchara/releases/latest/download/version.json',
];

/// Lo que describe `version.json`, el archivo que sube cada Release.
class VersionPublicada {
  const VersionPublicada({
    required this.codigo,
    required this.nombre,
    required this.urlApk,
    required this.sha256,
    this.notas = '',
  });

  /// El versionCode de Android (el número después del `+` en pubspec).
  final int codigo;
  final String nombre;
  final String urlApk;
  final String sha256;
  final String notas;

  factory VersionPublicada.desdeJson(Map<String, dynamic> j) => VersionPublicada(
        codigo: (j['codigo'] as num).toInt(),
        nombre: j['nombre'] as String,
        urlApk: j['apk'] as String,
        sha256: j['sha256'] as String,
        notas: (j['notas'] as String?)?.trim() ?? '',
      );

  bool esMasNuevaQue(int codigoInstalado) => codigo > codigoInstalado;
}

/// Busca la última versión publicada, en el orden de [urlsActualizaciones]
/// (o solo en [url], si se pasa). Devuelve `null` si no hay red, si todavía
/// no hay ninguna Release o si el archivo no se entiende: una actualización
/// nunca tiene que romper la app.
Future<VersionPublicada?> buscarVersionPublicada({
  http.Client? cliente,
  String? url,
}) async {
  final c = cliente ?? http.Client();
  try {
    for (final u in url != null ? [url] : urlsActualizaciones) {
      final v = await _leer(c, u);
      if (v != null) return v;
    }
    return null;
  } finally {
    if (cliente == null) c.close();
  }
}

Future<VersionPublicada?> _leer(http.Client c, String url) async {
  try {
    final r = await c.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return null;
    // GitHub sirve el archivo como application/octet-stream, sin charset, y
    // `r.body` lo leería como Latin-1 ("versiÃ³n"). Siempre es UTF-8.
    final texto = utf8.decode(r.bodyBytes);
    return VersionPublicada.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}
