import '../models/pais.dart';
import '../models/perfil.dart';
import '../models/receta.dart';
import 'calculo_calorico.dart';

/// Días de un mes promedio, para pasar el presupuesto mensual a diario.
const diasPorMes = 30.4;

/// Pesos por día, si la persona cargó un presupuesto.
double? presupuestoDiario(Perfil? perfil) {
  final m = perfil?.presupuestoMensual;
  return m == null ? null : m / diasPorMes;
}

/// Pesos para una porción de una comida de ese tipo, repartidos igual que
/// las calorías (el almuerzo se lleva más que la merienda).
double? presupuestoPorComida(Perfil? perfil, TipoComida tipo) {
  final d = presupuestoDiario(perfil);
  return d == null ? null : d * repartoPorComida[tipo]!;
}

/// Un monto en la moneda del país: "$ 1.250" en pesos, sin decimales; en
/// reales con centavos por debajo de R$ 100 ("R$ 4,50"). Sin que el renglón
/// corte entre el signo y el número.
String pesos(double valor) {
  if (paisActual.conCentavos && valor < 99.995) return _conDecimales(valor, 2);
  final entero = valor.round().toString();
  return '${paisActual.simbolo}\u00A0${_miles(entero)}';
}

/// Como [pesos], pero con un decimal debajo de $ 10, para que el precio de
/// 5 g de aceite no diga "$ 0".
String pesosDetalle(double valor) {
  if (paisActual.conCentavos) return pesos(valor);
  if (valor >= 9.95) return pesos(valor);
  final texto = _conDecimales(valor, 1);
  return texto.endsWith('${paisActual.decimal}0') ? texto.substring(0, texto.length - 2) : texto;
}

/// Un número con punto de miles: "3.412".
String conMiles(int n) => _miles('$n');

String _miles(String entero) => entero.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => paisActual.miles);

String _conDecimales(double valor, int decimales) {
  final partes = valor.toStringAsFixed(decimales).split('.');
  return '${paisActual.simbolo}\u00A0${_miles(partes[0])}${paisActual.decimal}${partes[1]}';
}
