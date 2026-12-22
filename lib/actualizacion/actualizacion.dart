import 'dart:convert';

import 'package:http/http.dart' as http;

/// Dónde publica la app sus versiones. GitHub redirige `latest/download/`
/// al archivo de la última Release, así que la URL no cambia nunca.
/// Se puede cambiar al compilar con `--dart-define=URL_ACTUALIZACIONES=...`.
const urlActualizaciones = String.fromEnvironment(
  'URL_ACTUALIZACIONES',
  defaultValue: 'https://github.com/piogaretto/cuchara/releases/latest/download/version.json',
);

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

/// Busca la última versión publicada. Devuelve `null` si no hay red,
/// si todavía no hay ninguna Release o si el archivo no se entiende:
/// una actualización nunca tiene que romper la app.
Future<VersionPublicada?> buscarVersionPublicada({
  http.Client? cliente,
  String url = urlActualizaciones,
}) async {
  final c = cliente ?? http.Client();
  try {
    final r = await c.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return null;
    // GitHub sirve el archivo como application/octet-stream, sin charset, y
    // `r.body` lo leería como Latin-1 ("versiÃ³n"). Siempre es UTF-8.
    final texto = utf8.decode(r.bodyBytes);
    return VersionPublicada.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  } catch (_) {
    return null;
  } finally {
    if (cliente == null) c.close();
  }
}
