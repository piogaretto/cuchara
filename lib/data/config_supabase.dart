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
