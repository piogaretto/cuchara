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
  return paisActual.conSimbolo(_miles(entero));
}

/// Como [pesos], pero con un decimal debajo de $ 10, para que el precio de
/// 5 g de aceite no diga "$ 0".
String pesosDetalle(double valor) {
  if (paisActual.conCentavos) return pesos(valor);
  if (valor >= 9.95) return pesos(valor);
  final texto = _conDecimales(valor, 1);
  return texto.endsWith('${paisActual.decimal}0') ? texto.substring(0, texto.length - 2) : texto;
}

/// Lo escrito en un campo de plata o de gramos, con la coma o el punto que
/// use la persona. "1.500" son mil quinientos donde el punto separa miles.
double? leerMonto(String texto) {
  final t = texto.trim();
  if (paisActual.miles != ',' && RegExp(r'^[1-9]\d{0,2}(\.\d{3})+$').hasMatch(t)) {
    return double.parse(t.replaceAll('.', ''));
  }
  if (paisActual.decimal == '.' && RegExp(r'^[1-9]\d{0,2}(,\d{3})+$').hasMatch(t)) {
    return double.parse(t.replaceAll(',', ''));
  }
  return double.tryParse(t.replaceAll(',', '.'));
}

/// Un precio para volver a editarlo: con centavos solo si los tiene.
String precioEditable(double valor) {
  final entero = (valor - valor.roundToDouble()).abs() < 0.005;
  return entero ? valor.round().toString() : valor.toStringAsFixed(2).replaceAll('.', paisActual.decimal);
}

/// Un número con punto de miles: "3.412".
String conMiles(int n) => _miles('$n');

String _miles(String entero) => entero.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => paisActual.miles);

String _conDecimales(double valor, int decimales) {
  final partes = valor.toStringAsFixed(decimales).split('.');
  return paisActual.conSimbolo('${_miles(partes[0])}${paisActual.decimal}${partes[1]}');
}
