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

/// Meta diaria: (gasto base + gasto extra) × factor del objetivo, más la
/// corrección según cómo viene el peso.
///
/// Ej.: 2000 + 500 = 2500 kcal, bajar de peso (×0,8) → 2000 kcal; si se
/// baja más lento de lo buscado, −100 → 1900 kcal. En el embarazo y la
/// lactancia no se baja: es el gasto más lo que pide la etapa.
double metaDiaria(Perfil perfil) =>
    (perfil.gastoBase + perfil.gastoExtra) * perfil.factor +
    (perfil.gestante ? perfil.kcalEtapa : perfil.ajusteKcal);

/// kcal objetivo para una porción de una comida de ese tipo.
double metaPorComida(Perfil perfil, TipoComida tipo) =>
    metaDiaria(perfil) * repartoPorComida[tipo]!;
