"""Genera assets/medidas.json: cuánto pesa cada medida casera de un alimento
(una banana mediana, una rebanada de pan, una taza de arroz).

Uso: python3 tool/generar_medidas.py <WEIGHT.txt de USDA SR28>
Es el archivo de pesos que viene junto a los de tool/generar_alimentos.py.
Los pesos son de la parte que se come: la banana sin cáscara, el huevo sin
cáscara, el durazno sin carozo.

Primero se leen las medidas de USDA con PATRONES; lo que en USDA no está o no
sirve acá (latas de otro tamaño, onzas) se corrige en A_MANO. Cada medida
tiene que estar en lib/models/medida.dart, que le pone el nombre.
"""
import json, re, sys
from collections import defaultdict

from otros_alimentos import MEDIDAS

# Los líquidos se miden en ml: la medida es su volumen.
LIQUIDOS = {
    'aceite': (['cucharada', 'cucharadita'], 'cucharada'),
    'condimento': (['cucharada', 'cucharadita'], 'cucharada'),
    'saborizante': (['cucharadita', 'cucharada'], 'cucharadita'),
    'crema': (['cucharada', 'taza'], 'cucharada'),
    'leche': (['vaso', 'taza', 'cucharada'], 'vaso'),
    'agua': (['vaso', 'taza'], 'vaso'),
    'bebida': (['vaso', 'taza'], 'vaso'),
}
VOLUMEN = {'cucharadita': 5, 'cucharada': 15, 'vaso': 200, 'taza': 240, 'lata': 354, 'copa': 150, 'medida': 45, 'pocillo': 40}
POR_LIQUIDO = {
    **{k: (['lata', 'vaso'], 'vaso') for k in (
        'cerveza cerveza-light malta bebida-cola bebida-cola-zero bebida-lima-limon bebida-naranja bebida-uva '
        'agua-tonica ginger-ale soda').split()},
    **{k: (['copa'], 'copa') for k in 'vino-tinto vino-blanco vino-rosado vino-dulce'.split()},
    **{k: (['medida'], 'medida') for k in 'ron vodka whisky ginebra licor-cafe licor-crema sake'.split()},
    **{k: (['taza', 'pocillo'], 'taza') for k in 'cafe te-verde te-negro te-manzanilla te-hierbas te-hibisco'.split()},
    'cafe-expreso': (['pocillo', 'taza'], 'pocillo'),
    'jugo-limon': (['cucharada', 'cucharadita', 'vaso'], 'cucharada'),
    'granadina': (['cucharada', 'cucharadita'], 'cucharada'),
}

# Grupos donde lo normal es contar: arrancan en la unidad y no en gramos.
# En el resto, la medida se puede elegir pero se arranca en gramos.
CONTABLES = {
    'bebida', 'huevo', 'fruta', 'palta', 'pan', 'yogur', 'fruto-seco', 'fruta-seca', 'fiambre', 'galletita-dulce', 'aromatico',
    'condimento', 'endulzante', 'untable', 'semillas', 'dulce', 'snack', 'plato-listo', 'tuberculo', 'verdura-cruda',
    'verdura-acompanamiento', 'proteina-en-polvo', 'cacao', 'grasa', 'crema', 'leudante', 'masa', 'cocido', 'conserva',
    'queso', 'leche-en-polvo', 'gelificante', 'espesante', 'hoja-verde', 'crocante', 'copos-desayuno',
}
# De la más natural a la menos: la primera que haya es la inicial.
PREFERENCIA = [
    'pote', 'mediano', 'rebanada', 'feta', 'filet', 'bife', 'bocha', 'porcion', 'punado', 'unidad', 'diente', 'sobre', 'cubo',
    'barra', 'medida', 'rama', 'hoja', 'cucharada', 'cucharadita', 'taza', 'rodaja', 'atado',
]
ORDEN = [
    'chico', 'mediano', 'grande', 'extra-grande', 'unidad', 'porcion', 'filet', 'bife', 'rebanada', 'feta', 'punado',
    'pote', 'diente', 'sobre', 'cubo', 'barra', 'medida', 'lata', 'rama', 'hoja', 'rodaja', 'atado',
    'cherry', 'bocha', 'copa', 'pocillo', 'vaso', 'cucharadita', 'cucharada', 'taza',
]

NO = (r'cup|oz|lb|package|serving|unit|quart|liter|inch|refuse|bag|recipe|melted|snack-size|crust|whipped|mini|'
      r'pint|roast|container|jar|side|corner|wedge|strip|ring|tip|sheet|stick|floweret|giblets|bird|baby|box|bunch|yields')
UNIDAD = (r'fruit|egg|apricot|cherry|date|fig|prune|kernel|almond|peanut|olive|grapes?|berries|raspberries|nuts|raisins|'
          r'cookies?|crackers?|cake|roll|bagel|pita|tortilla|croissant|patt(y|ie)|link|frankfurter|sausages?|sandwich|'
          r'pancake|waffle|muffin|doughnut|taco|item|quesadilla|piece whole|piece|avocado|beets?|chayote|leek|bulb|'
          r'cucumber|eggplant|sweetpotato|onion|carrot|mushrooms?|pepper|pods|sprout|spears?|beans|artichoke|pomegranate|'
          r'sapodilla|drumstick|thigh without skin|chop|breast|liver|heart|quail|sardines?|anchov(y|ies)|chips|twists|cone|'
          r'pieces|bar|tablet|pop|ladyfinger|bun|square|half|head|olive|coconut|radish|tomato|flower|tuna|potato|'
          r'gummy bears|broadbean|waterchestnuts|balsam-pear|pimiento|crispbread|wafer|chop without|large|cherries|egg roll|pie')

def leer(ruta):
    pesos = defaultdict(list)
    with open(ruta, encoding='latin-1') as f:
        for linea in f:
            p = [x.strip('~') for x in linea.rstrip('\r\n').split('^')]
            pesos[p[0]].append((p[3].lower(), float(p[4]) / float(p[2])))
    return pesos

def de_usda(a, pesos):
    """Las medidas caseras de un alimento en g, según USDA."""
    m = {}
    def poner(clave, g):
        m.setdefault(clave, g)
    grupo = a['grupo']
    tazas = []
    for d, g in pesos:
        # Lo que va entre paréntesis es el tamaño en pulgadas.
        base = re.sub(r'\(.*?\)|\(.*$', '', d).strip()
        if re.match(r'cups?\b', base):
            if not re.search(r'melted|crushed|crumbs|mashed|pureed|packed$|undrained|whipped|dry|in shell|hulls|with pits', base) or 'not packed' in base:
                tazas.append((base, g))
            elif 'unpacked' in base:
                tazas.append((base, g))
        elif re.match(r'(tbsp|tablespoons?)\b', base):
            poner('cucharada', g)
        elif re.match(r'(tsp|teaspoons?)\b', base):
            poner('cucharadita', g)
        elif 'clove' in base:
            poner('diente', g)
        elif re.match(r'fruit\b', base) and not re.search(NO.replace('refuse|', ''), base):
            poner('unidad', g)
        elif re.match(r'(leaf|leaves)', base):
            poner('hoja', g)
        elif re.match(r'slices?', base):
            if not re.search(r'thin|snack|crust|small', base):
                poner({'pan': 'rebanada', 'queso': 'feta', 'fiambre': 'feta', 'plato-listo': 'unidad'}.get(grupo, 'rodaja'), g)
        elif re.search(r'fillet', base):
            if g <= 300:
                poner('filet', g)
        elif base == 'steak':
            if g <= 350:
                poner('bife', g)
        elif base == 'scoop':
            poner('medida', g)
        elif re.match(r'(packet|envelope|serving packet)', base) and grupo in ('gelificante', 'leudante', 'endulzante'):
            poner('sobre', g)
        elif 'cube' == base:
            poner('cubo', g)
        elif 'stalk' in base and a['id'] == 'apio':
            poner('rama', g)
        elif base == 'bunch':
            poner('atado', g)
        elif re.search(NO, base):
            continue
        elif re.search(r'\b(extra small|small)\b', base):
            if 'extra' not in base:
                poner('chico', g)
        elif 'medium' in base:
            poner('mediano', g)
        elif re.search(r'extra large|jumbo', base):
            if 'jumbo' not in base:
                poner('extra-grande', g)
        elif 'large' in base:
            poner('grande', g)
        elif re.search(rf'\b({UNIDAD})\b', base):
            poner('unidad', g)
    for quiero in ('', 'not packed', 'unpacked', 'whole', 'cubes', 'diced', 'chopped', 'slice', 'shredded'):
        hay = [g for d, g in tazas if (d in ('cup', 'cups') if not quiero else quiero in d)]
        if hay:
            poner('taza', hay[0])
            break
    else:
        if tazas:
            poner('taza', tazas[0][1])
    # Con un solo tamaño no hay nada que comparar: es "una unidad".
    tamanos = [c for c in ('chico', 'mediano', 'grande', 'extra-grande') if c in m]
    if len(tamanos) == 1:
        g = m.pop(tamanos[0])
        m.setdefault('unidad', g)
    elif tamanos:
        m.pop('unidad', None)
        if 'mediano' not in m:
            m['unidad'] = m[tamanos[len(tamanos) // 2]]
            for c in tamanos:
                del m[c]
    # Una taza son 16 cucharadas.
    if 'taza' in m and 'cucharada' not in m and grupo in (
            'copos-desayuno', 'harina', 'espesante', 'semillas', 'leche-en-polvo', 'harina-proteica', 'crocante', 'cocido',
            'cereal', 'legumbre', 'legumbre-cocida', 'yogur', 'queso', 'crema', 'tomate-conserva') and 'unidad' not in m and 'mediano' not in m:
        m['cucharada'] = m['taza'] / 16
    if grupo == 'fruto-seco' and any('oz' in d for d, _ in pesos):
        m['punado'] = 28
    if grupo in ('verdura-cruda', 'verdura-acompanamiento') and a['id'] != 'brotes-alfalfa':
        m.pop('cucharada', None)
    if grupo == 'queso' and 'feta' in m:
        m.pop('cucharada', None)
    return m

def inicial_de(id_, grupo, m):
    """La medida en la que arranca, o None para arrancar en gramos."""
    if grupo not in CONTABLES:
        return None
    hay = lambda *claves: next((c for c in claves if c in m), None)
    if grupo in ('cocido', 'crocante') and 'mediano' not in m and 'unidad' not in m:
        return hay('filet', 'rodaja', 'taza')
    if grupo == 'hoja-verde':
        return hay('taza')
    if grupo in ('condimento', 'aromatico') and 'diente' not in m and 'cubo' not in m and 'unidad' not in m:
        return hay('cucharadita', 'cucharada', 'taza')
    if grupo == 'endulzante' and 'cucharadita' in m:
        return 'cucharadita'
    primera = hay(*PREFERENCIA)
    # Nadie cuenta pasas ni arándanos.
    if primera == 'unidad' and m['unidad'] < 2:
        return hay('punado', 'cucharada', 'taza') or 'unidad'
    return primera

# Lo que se corrige o se agrega, en g. None quita la medida; 'inicial' cambia
# en cuál arranca ('g': en gramos).
A_MANO = {
    # Tamaños que en USDA vienen con otro nombre.
    'naranja': {'chico': 96, 'mediano': 131, 'grande': 184, 'unidad': None},
    'choclo': {'chico': 73, 'mediano': 102, 'grande': 143, 'unidad': None},
    'papa': {'chico': 92}, 'papa-colorada': {'chico': 92},
    'tomate': {'cherry': 17},
    'cebolla': {'rodaja': 14}, 'cebolla-cocida': {'rodaja': 12},
    'berenjena': {'unidad': 300},
    'apio': {'rama': 40},
    'hinojo': {'unidad': 234, 'inicial': 'unidad'},
    'girgolas': {'unidad': 15}, 'brocoli': {'unidad': 608, 'atado': None, 'inicial': 'taza'},
    'lechuga': {'hoja': 15}, 'acelga': {'inicial': 'hoja'}, 'hojas-remolacha': {'inicial': 'hoja'},
    'chauchas': {'inicial': 'taza'}, 'chauchas-amarillas': {'inicial': 'taza'},
    'pepinillos': {'unidad': 35}, 'jengibre': {'inicial': 'cucharadita'},
    'cilantro': {'cucharada': 1, 'inicial': 'cucharada'}, 'eneldo-fresco': {'cucharada': 0.6, 'inicial': 'cucharada'},
    'laurel': {'hoja': 0.2, 'inicial': 'hoja'}, 'alga-nori': {'hoja': 2.6, 'inicial': 'hoja'},
    'kale': {'taza': 16},
    # Frutas grandes: se come una tajada, no la fruta entera.
    'sandia': {'porcion': 286}, 'melon': {'porcion': 69, 'inicial': 'porcion'},
    'anana': {'rodaja': 84, 'inicial': 'rodaja'}, 'papaya': {'inicial': 'taza'}, 'melon-casaba': {'porcion': 164},
    'guanabana': {'inicial': 'taza'}, 'pomelo-chino': {'unidad': 609, 'inicial': 'taza'},
    'coco-fresco': {'inicial': 'unidad'}, 'castanas-para': {'inicial': 'unidad'}, 'castanas-europeas': {'unidad': 8.4},
    # Carnes y pescados.
    'pechuga-pavo': {'unidad': None}, 'asado-de-tira': {'unidad': None}, 'pez-espada': {'unidad': None, 'filet': 136},
    'bacalao-salado': {'unidad': None}, 'charque': {'rodaja': None}, 'cuadril': {'filet': None, 'bife': 180},
    'nalga': {'bife': None}, 'pavo-asado': {'unidad': None},
    'pata-pollo': {'unidad': 130}, 'lomo-cerdo': {'unidad': 106}, 'costilla-cerdo': {'unidad': 199},
    'salmon': {'filet': 198}, 'salmon-rosado': {'filet': 159}, 'salmon-cocido': {'filet': 178},
    'atun-al-agua': {'lata': 120, 'inicial': 'lata'}, 'atun-en-aceite': {'lata': 120, 'inicial': 'lata'},
    'sardinas-lata': {'lata': 92, 'inicial': 'lata'}, 'sardinas-tomate': {'inicial': 'unidad'},
    'anchoas': {'inicial': 'unidad'}, 'nuggets-pollo': {'inicial': 'unidad'}, 'medallon-pollo': {'inicial': 'unidad'},
    'hamburguesa-vegetal': {'inicial': 'unidad'}, 'falafel': {'inicial': 'unidad'}, 'tofu-firme': {'porcion': 81},
    'vieiras': {'unidad': 15}, 'langosta': {'unidad': 150}, 'cangrejo': {'unidad': 21},
    'chorizo-fresco': {'unidad': 113}, 'bratwurst': {'unidad': 66}, 'salame-italiano': {'feta': 9.8},
    'pastron': {'feta': 9.5}, 'morcilla': {'feta': None, 'rodaja': 25, 'unidad': 100, 'inicial': 'unidad'},
    'leberwurst': {'feta': None, 'rodaja': 18}, 'pepperoni': {'unidad': None, 'rodaja': 2, 'inicial': 'rodaja'},
    'bacon-vegetal': {'feta': 5, 'taza': None},
    'garbanzos-lata': {'cucharada': 10, 'taza': 164}, 'porotos-lata': {'cucharada': 11, 'taza': 177},
    # Panes, masas y dulces.
    'pan-frances': {'rebanada': 30}, 'pan-hamburguesa': {'unidad': 44}, 'bagel': {'unidad': 105},
    'pan-rallado': {'cucharada': 6.8, 'inicial': 'cucharada'}, 'grisines': {'unidad': 6}, 'tortilla-integral': {'unidad': 41},
    'tapas-tarta': {'unidad': 173}, 'tapas-gyoza': {'unidad': 8}, 'masa-filo': {'hoja': 19},
    'galletitas-maria': {'unidad': 6}, 'galletitas-coco': {'unidad': 18}, 'obleas': {'unidad': 10},
    'galletitas-chips': {'mediano': None, 'grande': None, 'unidad': 12}, 'galletitas-avena': {'unidad': 18},
    'galletitas-queso': {'unidad': None}, 'bizcochuelo': {'unidad': None, 'porcion': 38}, 'budin': {'unidad': None, 'porcion': 61},
    'cheesecake': {'unidad': None, 'porcion': 125}, 'tarta-manzana': {'unidad': None, 'porcion': 125},
    'tarta-limon': {'unidad': None, 'porcion': 113},
    'brownie': {'inicial': 'unidad'}, 'sandwich-helado': {'unidad': 70}, 'chicle': {'unidad': 3},
    'helado-vainilla': {'bocha': 66}, 'helado-chocolate': {'bocha': 66}, 'helado-frutilla': {'bocha': 66},
    'sorbete-naranja': {'bocha': 74, 'unidad': None},
    'mousse-chocolate': {'taza': None, 'porcion': 202}, 'flan': {'taza': None, 'porcion': 153},
    'arroz-con-leche': {'pote': 113}, 'postre-chocolate': {'pote': 108}, 'postre-vainilla': {'pote': 110},
    'postre-tapioca': {'pote': 110},
    'gomitas': {'chico': None, 'mediano': None, 'grande': None, 'unidad': 4.2}, 'garrapinada': {'punado': 28},
    'pasas-uva': {'cucharada': 9, 'inicial': 'cucharada'},
    'mani-chocolate': {'punado': 28}, 'pasas-chocolate': {'punado': 28}, 'malvaviscos': {'unidad': 7.2},
    'chocolate-amargo': {'unidad': None, 'barra': 101, 'inicial': 'g'},
    'chocolate-leche': {'unidad': None, 'barra': 44, 'inicial': 'g'},
    'chocolate-blanco': {'unidad': None, 'cucharada': None, 'barra': 85, 'inicial': 'g'},
    'chocolate-almendras': {'unidad': None, 'barra': 41, 'inicial': 'g'}, 'chocolate-semiamargo': {'inicial': 'g'},
    'barra-cereal': {'unidad': None, 'barra': 25}, 'barra-cereal-chocolate': {'unidad': None, 'barra': 28},
    'turron-mani': {'unidad': None, 'barra': 40},
    'crema-avellanas': {'cucharada': 18}, 'leche-condensada': {'cucharada': 19}, 'jalea': {'cucharada': 21},
    'miel-cana': {'cucharada': 21}, 'melaza': {'cucharada': 20}, 'mermelada-light': {'cucharada': 20},
    'miel': {'sobre': None}, 'azucar': {'sobre': None}, 'sucralosa': {'sobre': 1}, 'sacarina': {'sobre': 1},
    'cocoa-azucarada': {'cucharadita': 9.3, 'inicial': 'cucharadita'},
    # Lácteos y untables.
    'yogur-descremado': {'pote': 170, 'vaso': 204}, 'yogur-entero': {'pote': 170, 'vaso': 204},
    'yogur-vainilla': {'pote': 170, 'vaso': 204}, 'yogur-frutas': {'pote': 170, 'vaso': 204},
    'yogur-griego': {'pote': 200, 'cucharada': 15}, 'yogur-griego-entero': {'pote': 200, 'cucharada': 15},
    'yogur-griego-frutas': {'pote': 170, 'cucharada': 15},
    'kefir': {'vaso': 204, 'taza': 245, 'inicial': 'vaso'}, 'yogur-soja': {'vaso': 218, 'inicial': 'vaso'},
    'queso-dambo': {'feta': 20}, 'queso-parmesano': {'cucharada': 5, 'inicial': 'cucharada'},
    'queso-untable-cheddar': {'feta': None, 'cucharada': 15, 'inicial': 'cucharada'},
    'pesto': {'cucharada': 15}, 'salsa-cheddar': {'cucharada': 16}, 'salsa-cocktail': {'cucharada': 15},
    'proteina-soja': {'medida': 28}, 'clara-polvo': {'cucharada': 7},
    'semillas-chia': {'cucharadita': 3.3, 'cucharada': 10},
    'levadura-fresca': {'unidad': None, 'cubo': 17, 'inicial': 'g'},
    # Platos.
    'pizza-muzzarella': {'porcion': 107}, 'pizza-pepperoni': {'porcion': 111}, 'lasana-carne': {'unidad': None, 'porcion': 255},
    'lasana-verdura': {'porcion': 227}, 'omelette': {'unidad': None, 'porcion': 122}, 'pollo-frito': {'unidad': None, 'porcion': 140},
    'sandwich-fiambre': {'unidad': 196}, 'sandwich-atun': {'unidad': 237}, 'quesadilla': {'unidad': 194},
    'papas-fritas': {'chico': 71, 'mediano': 117, 'grande': 154}, 'aros-cebolla': {'unidad': 6.5}, 'rabas': {'porcion': 85},
    'bastones-pescado': {'unidad': 28}, 'batido-chocolate': {'vaso': 192, 'inicial': 'vaso'}, 'batido-vainilla': {'vaso': 192, 'inicial': 'vaso'},
    'sopa-tomate': {'taza': 248}, 'fideos-ramen': {'unidad': 81}, 'sopa-cebolla': {'sobre': 39}, 'sopa-pollo-fideos': {'sobre': 74},
    'repollo-cocido': {'unidad': None}, 'pechuga-cocida': {'inicial': 'unidad'},
    'papas-chips': {'porcion': 28}, 'chips-mandioca': {'porcion': 28}, 'pretzels': {'inicial': 'unidad'},
}
# Snacks y quesos sin una medida mejor: la porción de la etiqueta de USDA (1 oz).
PORCION_28 = {
    'nachos', 'snack-queso', 'snack-maiz', 'maiz-crocante', 'chips-batata', 'chips-platano', 'chips-banana',
    'pochoclo-caramelo', 'palitos-sesamo', 'arroz-crackers', 'chicharron', 'beef-jerky', 'queso-magro', 'queso-cabra',
    'queso-azul', 'queso-brie', 'queso-feta', 'queso-camembert', 'queso-edam', 'queso-roquefort', 'queso-romano',
    'queso-fresco', 'queso-blanco', 'queso-tilsit', 'queso-cabra-duro', 'queso-cabra-semi', 'mazapan', 'halva',
}

# Lo que no es de USDA trae sus medidas.
A_MANO |= MEDIDAS

def redondear(g):
    return round(g, 1) if g < 10 else float(round(g))

def main(ruta):
    pesos = leer(ruta)
    with open('assets/alimentos.json', encoding='utf-8') as f:
        alimentos = json.load(f)
    sobran = set(A_MANO) - {a['id'] for a in alimentos}
    assert not sobran, sobran
    salida = {}
    for a in alimentos:
        id_, grupo = a['id'], a['grupo']
        if a['unidad'] == 'ml':
            claves, inicial = POR_LIQUIDO.get(id_) or LIQUIDOS[grupo]
            m = {c: VOLUMEN[c] for c in claves}
            propias = {c: g for c, g in MEDIDAS.get(id_, {}).items() if c != 'inicial'}
            if propias:
                m, inicial = propias, next(iter(propias))
        else:
            m = de_usda(a, pesos[a['usda']]) if 'usda' in a else {}
            for c, g in A_MANO.get(id_, {}).items():
                if g is None:
                    m.pop(c, None)
                elif c != 'inicial':
                    m[c] = g
            m = {c: redondear(g) for c, g in m.items() if redondear(g) > 0}
            if id_ in PORCION_28:
                m['porcion'] = 28
            inicial = A_MANO.get(id_, {}).get('inicial') or inicial_de(id_, grupo, m)
            inicial = None if inicial == 'g' else inicial
            assert inicial is None or inicial in m, (id_, inicial)
        if not m:
            continue
        salida[id_] = {
            **({'inicial': inicial} if inicial else {}),
            'medidas': {c: int(m[c]) if m[c] == int(m[c]) else m[c] for c in sorted(m, key=ORDEN.index)},
        }
    with open('assets/medidas.json', 'w', encoding='utf-8') as f:
        f.write('{\n' + ',\n'.join(f'  {json.dumps(k)}: {json.dumps(v)}' for k, v in salida.items()) + '\n}\n')
    print(len(salida), 'de', len(alimentos), 'con medidas. Sin:', ' '.join(a['id'] for a in alimentos if a['id'] not in salida))

if __name__ == '__main__':
    main(sys.argv[1])
