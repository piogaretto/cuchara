import 'dart:math';

import '../models/perfil.dart';
import '../models/receta.dart';

/// Qué parte de la meta diaria va a cada comida.
const Map<TipoComida, double> repartoPorComida = {
  TipoComida.desayuno: 0.25,
  TipoComida.almuerzo: 0.35,
  TipoComida.merienda: 0.10,
  TipoComida.cena: 0.30,
  TipoComida.snack: 0.10, // alternativa a la merienda, no se suma
};

/// El mínimo de la meta de un día sin entrenar: 1200 kcal las mujeres y
/// 1500 los hombres, lo más bajo que indica la guía AHA/ACC/TOS 2013. Sin
/// saber el sexo, 1200.
double pisoKcal(Perfil perfil) => perfil.sexo == Sexo.hombre ? 1500 : 1200;

/// Hasta dónde puede bajar la meta de un día sin entrenar: el piso, o lo que
/// se gasta si es menos (a nadie se lo hace subir de peso por el piso).
/// Si el gasto puesto a mano es menor al que da el cuerpo, vale el del cuerpo.
double metaMinima(Perfil perfil) =>
    min(pisoKcal(perfil), max(perfil.gastoBase, perfil.gastoBaseEstimado ?? 0));

/// Si la meta bajó, por el objetivo o la balanza, todo lo que puede bajar.
/// Las 5 kcal son por el ajuste, que va de a 10.
bool metaEnElMinimo(Perfil perfil) =>
    !perfil.gestante &&
    (perfil.factor < 1 || _ajuste(perfil) < 0) &&
    _sinEntrenar(perfil) <= metaMinima(perfil) + 5;

/// La meta de un día sin entrenar, antes de mirar la balanza.
double metaSinAjuste(Perfil perfil) => max(perfil.gastoBase * perfil.factor, metaMinima(perfil));

double _sinEntrenar(Perfil perfil) => max(metaSinAjuste(perfil) + _ajuste(perfil), metaMinima(perfil));

double _ajuste(Perfil perfil) => perfil.sinBalanza ? 0 : perfil.ajusteKcal;

/// Meta diaria: (gasto base + gasto extra) × factor del objetivo, más la
/// corrección según cómo viene el peso.
///
/// Ej.: 2000 + 500 = 2500 kcal, bajar de peso (×0,8) → 2000 kcal; si se
/// baja más lento de lo buscado, −100 → 1900 kcal. En el embarazo y la
/// lactancia no se baja: es el gasto más lo que pide la etapa.
///
/// Lo de un día sin entrenar nunca queda por debajo de [metaMinima]; lo
/// entrenado se suma aparte, así quien entrena siempre come más.
double metaDiaria(Perfil perfil) {
  if (perfil.gestante) return perfil.gastoBase + perfil.gastoExtra + perfil.kcalEtapa;
  return _sinEntrenar(perfil) + perfil.gastoExtra * perfil.factor;
}

/// kcal objetivo para una porción de una comida de ese tipo.
double metaPorComida(Perfil perfil, TipoComida tipo) =>
    metaDiaria(perfil) * repartoPorComida[tipo]!;
