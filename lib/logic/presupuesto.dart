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

/// "$ 1.250", sin decimales y sin que el renglón corte entre el signo y el
/// número.
String pesos(double valor) {
  final entero = valor.round().toString();
  final conPuntos = entero.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return '\$\u00A0$conPuntos';
}
