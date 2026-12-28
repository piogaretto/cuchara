import 'alimento.dart';
import 'pais.dart';

/// Una medida casera de un alimento: cuánto pesa una banana mediana, una
/// rebanada de pan o una cucharada de aceite.
class Medida {
  const Medida(this.clave, this.gramos);

  /// La de `assets/medidas.json`: "mediano", "rebanada"… (ver [_nombres]).
  final String clave;

  /// Lo que pesa una, en la unidad del alimento (g o ml), sin cáscara ni
  /// carozo.
  final double gramos;

  static bool existe(String clave) => _nombres.containsKey(clave);

  /// El nombre, concordado con [cantidad] y con el género del alimento:
  /// "mediano" para un huevo, "medianas" para dos bananas.
  String nombre(double cantidad, [Genero genero = Genero.m]) {
    final formas = (_nombres[clave] ?? (es: clave, pt: clave));
    final texto = paisActual.idioma == 'pt' ? formas.pt : formas.es;
    final opciones = texto.split('/');
    final femenino = opciones.length == 4 && (genero == Genero.f || genero == Genero.fp);
    return opciones[(femenino ? 2 : 0) + (cantidad > 1 ? 1 : 0)];
  }
}

/// Singular y plural; los tamaños, también en femenino.
const _nombres = <String, ({String es, String pt})>{
  'chico': (es: 'chico/chicos/chica/chicas', pt: 'pequeno/pequenos/pequena/pequenas'),
  'mediano': (es: 'mediano/medianos/mediana/medianas', pt: 'médio/médios/média/médias'),
  'grande': (es: 'grande/grandes', pt: 'grande/grandes'),
  'extra-grande': (es: 'extra grande/extra grandes', pt: 'extra grande/extra grandes'),
  'unidad': (es: 'unidad/unidades', pt: 'unidade/unidades'),
  'porcion': (es: 'porción/porciones', pt: 'porção/porções'),
  'filet': (es: 'filet/filets', pt: 'filé/filés'),
  'bife': (es: 'bife/bifes', pt: 'bife/bifes'),
  'rebanada': (es: 'rebanada/rebanadas', pt: 'fatia/fatias'),
  'feta': (es: 'feta/fetas', pt: 'fatia/fatias'),
  'rodaja': (es: 'rodaja/rodajas', pt: 'rodela/rodelas'),
  'punado': (es: 'puñado/puñados', pt: 'punhado/punhados'),
  'pote': (es: 'pote/potes', pt: 'pote/potes'),
  'diente': (es: 'diente/dientes', pt: 'dente/dentes'),
  'sobre': (es: 'sobre/sobres', pt: 'envelope/envelopes'),
  'cubo': (es: 'cubo/cubos', pt: 'cubo/cubos'),
  'barra': (es: 'barra/barras', pt: 'barra/barras'),
  'medida': (es: 'medida/medidas', pt: 'dose/doses'),
  'lata': (es: 'lata/latas', pt: 'lata/latas'),
  'rama': (es: 'rama/ramas', pt: 'talo/talos'),
  'hoja': (es: 'hoja/hojas', pt: 'folha/folhas'),
  'atado': (es: 'atado/atados', pt: 'maço/maços'),
  'cherry': (es: 'cherry/cherries', pt: 'cereja/cerejas'),
  'bocha': (es: 'bocha/bochas', pt: 'bola/bolas'),
  'copa': (es: 'copa/copas', pt: 'taça/taças'),
  'pocillo': (es: 'pocillo/pocillos', pt: 'xícara de café/xícaras de café'),
  'vaso': (es: 'vaso/vasos', pt: 'copo/copos'),
  'cucharadita': (es: 'cucharadita/cucharaditas', pt: 'colher de chá/colheres de chá'),
  'cucharada': (es: 'cucharada/cucharadas', pt: 'colher de sopa/colheres de sopa'),
  'taza': (es: 'taza/tazas', pt: 'xícara/xícaras'),
};
