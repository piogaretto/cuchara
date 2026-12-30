import 'dia.dart';
import 'pais.dart';
import '../l10n/traducir.dart';

/// Lo que la persona registró que comió, día por día. La clave es la fecha
/// en formato `aaaa-mm-dd`.
typedef Diario = Map<String, List<EntradaDia>>;

/// Solo el día, sin la hora.
DateTime soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

String claveFecha(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime fechaDeClave(String clave) {
  final p = clave.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// El lunes de la semana de [d].
DateTime inicioDeSemana(DateTime d) {
  final f = soloFecha(d);
  return DateTime(f.year, f.month, f.day - (f.weekday - DateTime.monday));
}

/// Los siete días, de lunes a domingo, de la semana que empieza en [lunes].
List<DateTime> diasDeSemana(DateTime lunes) =>
    [for (var i = 0; i < 7; i++) DateTime(lunes.year, lunes.month, lunes.day + i)];

List<String> get _meses => paisActual.idioma == 'pt'
    ? const ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez']
    : const ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
List<String> get _dias => paisActual.idioma == 'pt'
    ? const ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom']
    : const ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

/// "diciembre", o "Diciembre 2026" con [conAnio].
String mesLegible(DateTime d, {bool conAnio = false}) {
  final m = (paisActual.idioma == 'pt'
      ? const ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro']
      : const ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'])[d.month - 1];
  return conAnio ? '${m[0].toUpperCase()}${m.substring(1)} ${d.year}' : m;
}

String diaCorto(DateTime d) => _dias[d.weekday - 1];

/// "Hoy", "Ayer" o "mié 10 dic".
String fechaLegible(DateTime d, DateTime hoy) {
  final f = soloFecha(d);
  final h = soloFecha(hoy);
  if (f == h) return 'Hoy'.tr;
  if (f == DateTime(h.year, h.month, h.day - 1)) return 'Ayer'.tr;
  return '${diaCorto(f)} ${f.day} ${_meses[f.month - 1]}';
}

/// "Hoy", "Mañana" o "Vie 1 ene", para los días que vienen.
String diaLegible(DateTime d, DateTime hoy) {
  if (d == DateTime(hoy.year, hoy.month, hoy.day + 1)) return 'Mañana'.tr;
  final f = fechaLegible(d, hoy);
  return '${f[0].toUpperCase()}${f.substring(1)}';
}

/// "8 al 14 dic" o "29 dic al 4 ene".
String semanaLegible(DateTime lunes) {
  final domingo = DateTime(lunes.year, lunes.month, lunes.day + 6);
  return lunes.month == domingo.month
      ? '${lunes.day} al ${domingo.day} ${_meses[domingo.month - 1]}'.tr
      : '${lunes.day} ${_meses[lunes.month - 1]} al ${domingo.day} ${_meses[domingo.month - 1]}'.tr;
}
