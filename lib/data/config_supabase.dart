/// Datos del proyecto de Supabase. No son secretos: la clave publicable
/// está pensada para ir dentro de la app, y lo que cada persona puede hacer lo
/// controlan las reglas de la base (supabase/migrations/).
///
/// Dos formas de cargarlos:
///  - escribirlos acá abajo, en [_urlFija] y [_claveFija];
///  - o pasarlos al compilar (el workflow de publicación usa los secrets
///    SUPABASE_URL y SUPABASE_KEY):
///      flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...
///
/// Si quedan vacíos, la app anda igual pero sin comunidad (los tests no
/// pasan por acá: usan una comunidad en memoria).
library;

const _urlFija = 'https://vwspvckmhjiwhbjggwms.supabase.co';
const _claveFija = 'sb_publishable_gPoMdm1nEPtkzASN0BJGnQ_0jE7hAhj';

const _urlCompilada = String.fromEnvironment('SUPABASE_URL');
const _claveCompilada = String.fromEnvironment('SUPABASE_KEY');

const supabaseUrl = _urlCompilada.length > 0 ? _urlCompilada : _urlFija;
const supabaseClave = _claveCompilada.length > 0 ? _claveCompilada : _claveFija;

bool get supabaseConfigurado => supabaseUrl.isNotEmpty && supabaseClave.isNotEmpty;

/// Entrar con Google: el "ID de cliente web" del proyecto de Google Cloud
/// (termina en .apps.googleusercontent.com). Tampoco es secreto. Google valida
/// la app por el nombre del paquete y la huella SHA-1 de la clave de firma,
/// cargados en un segundo cliente "Android" del mismo proyecto.
/// Vacío: no aparece el botón de Google.
const _googleFijo = '1033391440581-db4n0i0r4b3g2a3esdn0ld5oacjuj1ba.apps.googleusercontent.com';
const _googleCompilado = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
const googleWebClientId = _googleCompilado.length > 0 ? _googleCompilado : _googleFijo;
