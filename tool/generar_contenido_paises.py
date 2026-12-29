"""Arma assets/contenido_XX.json (uno por país): los nombres de alimentos y
los textos de recetas que en cada país se dicen distinto.

El catálogo y las recetas se escriben en uruguayo. Acá va, por país, cómo se
dice cada palabra; el script la cambia en nombres, títulos, descripciones y
pasos, hace concordar el artículo y el adjetivo si cambia el género, y guarda
solo lo que quedó distinto. Lo que no sale de una palabra (un corte de carne)
va en `alimentos`; un texto que haya que escribir entero, en `recetas`.
España, que cambia mucho más, está en palabras_es.py: además lleva regex que se
aplican antes (`antes`) y después (`despues`), y más `adjetivos` que concuerdan.
Lo que queda por retocar después de cambiar las palabras va en `arreglos`
(expresión y reemplazo, para todos los textos) o, si es de una receta sola, en
`retoques`: por id de receta (o "*" para todas), qué buscar y qué poner.

Uso: python3 tool/generar_contenido_paises.py
(correrlo después de sumar alimentos o recetas)
"""
import json
import re
from pathlib import Path

from nombres_mx import MX
from nombres_ve_pa_cr import CR, PA, VE
from paises_ec_co import PAISES_EC_CO
from palabras_centroamerica import CENTROAMERICA
from palabras_es import ESPANA
from tuteo import a_tu

RAIZ = Path(__file__).resolve().parent.parent

# "singular/plural género": "singular/plural género". Sin plural, no cambia.
_COMUNES = {
    "ananá/ananás m": "piña/piñas f",
    "ananá se carameliza solo m": "piña se carameliza sola f",
    "carne picada f": "carne molida f",
    "queso magro m": "queso light m",
    "requesón m": "queso cottage m",
    "pulpa de tomate f": "puré de tomate m",
    "porotos frutilla mp": "porotos cranberry mp",
    "cocoa f": "cacao m",
}

PAISES = {
    "cl": {
        "tuteo": True,
        "palabras": {
            **_COMUNES,
            "banana/bananas f": "plátano/plátanos m",
            "banana y avena licuadas f": "plátano y avena licuados m",
            "boniato/boniatos m": "camote/camotes m",
            "bife/bifes m": "bistec/bistecs m",
            "calabacín/calabacines m": "zapallo butternut/zapallos butternut m",
            "calabaza/calabazas f": "zapallo/zapallos m",
            "cebolla de verdeo f": "cebollín m",
            "verdeo m": "cebollín m",
            "chaucha/chauchas f": "poroto verde/porotos verdes m",
            "chauchas amarillas fp": "porotos verdes amarillos mp",
            "dulce de leche m": "manjar m",
            "feta/fetas f": "rebanada/rebanadas f",
            "frankfurter/frankfurters m": "vienesa/vienesas f",
            "galletita/galletitas f": "galleta/galletas f",
            "aceite de girasol m": "aceite de maravilla m",
            "semillas de girasol f": "semillas de maravilla f",
            "asadera/asaderas f": "bandeja/bandejas f",
            "heladera/heladeras f": "refrigerador/refrigeradores m",
            "repasador/repasadores m": "paño de cocina/paños de cocina m",
            "maíz para pop m": "maíz para cabritas m",
            "mandioca/mandiocas f": "yuca/yucas f",
            "manteca/mantecas f": "mantequilla/mantequillas f",
            "mejillón/mejillones m": "chorito/choritos m",
            "merienda/meriendas f": "once/once f",
            "mondongo m": "guatitas fp",
            "morrón/morrones m": "pimentón/pimentones m",
            "muslo/muslos m": "trutro/trutros m",
            "muzzarella f": "mozzarella f",
            "panceta f": "tocino m",
            "pancho/panchos m": "hot dog/hot dogs m",
            "papel manteca m": "papel mantequilla m",
            "pimentón m": "ají de color m",
            "remolacha/remolachas f": "betarraga/betarragas f",
            "soja f": "soya f",
            "zapallito/zapallitos m": "zapallo italiano/zapallos italianos m",
            "zucchini m": "zapallo italiano m",
            "refresco/refrescos m": "bebida/bebidas f",
            "cuadril m": "asiento m",
            "peceto m": "pollo ganso m",
            "nalga f": "posta negra f",
            "polvo de hornear m": "polvos de hornear mp",
            # Quedan igual aunque tengan adentro una de las de arriba.
            "banana split f": "banana split f",
            "queso feta m": "queso feta m",
            "manteca de cacao f": "manteca de cacao f",
        },
        "alimentos": {
            "aguja": ("Sobrecostilla", "f"),
            "alcaucil": ("Alcachofa", "f"),
            "arroz-parboiled": ("Arroz pregraneado (crudo)", None),
            "avena": ("Avena tradicional", None),
            "azucar-impalpable": ("Azúcar flor", None),
            "bebida-cola": ("Bebida cola", "f"),
            "bebida-cola-zero": ("Bebida cola sin azúcar", "f"),
            "bebida-guarana": ("Bebida de guaraná", "f"),
            "bebida-lima-limon": ("Bebida de lima limón", "f"),
            "bebida-naranja": ("Bebida de naranja", "f"),
            "bebida-uva": ("Bebida de uva", "f"),
            "berlinesas": ("Berlines rellenos", "mp"),
            "bife-ancho": ("Lomo vetado", None),
            "bife-angosto": ("Lomo liso", None),
            "bola-de-lomo": ("Posta rosada", "f"),
            "calabaza": ("Zapallo butternut", "m"),
            "calabaza-asada": ("Zapallo butternut asado", "m"),
            "chivito": ("Chivito uruguayo al pan", None),
            "cocoa-azucarada": ("Cacao azucarado en polvo", "m"),
            "colita-cuadril": ("Punta picana", "f"),
            "costilla-cerdo": ("Costillar de cerdo", "m"),
            "feijoa": ("Feijoa (guayaba del país)", "f"),
            "grasa-cerdo": ("Manteca de cerdo", "f"),
            "harina-leudante": ("Harina con polvos de hornear", None),
            "harina-trigo": ("Harina de trigo (sin polvos)", None),
            "lomo-cocido": ("Filete vacuno a la plancha", None),
            "lomo-vacuno": ("Filete vacuno", None),
            "mollejas-pollo": ("Contres de pollo", "mp"),
            "morcilla": ("Prietas", "fp"),
            "pan-blanco": ("Pan blanco (marraqueta)", None),
            "pata-pollo": ("Trutro corto de pollo con piel", "m"),
            "pelon": ("Nectarín", None),
            "picana": ("Punta de ganso", "f"),
            "picana-cocida": ("Punta de ganso a la plancha", "f"),
            "pochoclo": ("Cabritas sin aceite", "fp"),
            "pochoclo-caramelo": ("Cabritas acarameladas", "fp"),
            "pollo-garron": ("Trutro entero de pollo con piel", "m"),
            "queso-fundido": ("Queso fundido en láminas", None),
            "quinoto": ("Kumquats", None),
            "roast-beef": ("Huachalomo", None),
            "solomillo-cerdo": ("Filete de cerdo", None),
            "vainillas": ("Galletas de champaña", "fp"),
            "vieiras": ("Ostiones", "mp"),
        },
        "recetas": {},
    },
    "py": {
        "tuteo": False,
        "palabras": {
            **_COMUNES,
            "boniato/boniatos m": "batata/batatas f",
            "calabacín/calabacines m": "calabaza/calabazas f",
            "cebolla de verdeo f": "cebollita de hoja f",
            "verdeo m": "cebollita de hoja f",
            "frankfurter/frankfurters m": "salchicha/salchichas f",
            "maíz para pop m": "maíz para pororó m",
            "maracuyá/maracuyás m": "mburucuyá/mburucuyás m",
            "morrón/morrones m": "locote/locotes m",
            "palta/paltas f": "aguacate/aguacates m",
            "papaya/papayas f": "mamón/mamones m",
            "refresco/refrescos m": "gaseosa/gaseosas f",
            "nalga f": "carnaza negra f",
        },
        "alimentos": {
            "arroz-parboiled": ("Arroz parbolizado (crudo)", None),
            "asado-de-tira": ("Costilla vacuna (asado de tira)", "f"),
            "azucar-rubia": ("Azúcar morena", None),
            "bife-ancho": ("Ojo de bife", None),
            "bife-angosto": ("Bife de chorizo", None),
            "cilantro": ("Cilantro fresco (kuratú)", None),
            "cocoa-azucarada": ("Cacao azucarado en polvo", "m"),
            "feijoa": ("Feijoa (guayaba del país)", "f"),
            "fecula-mandioca": ("Almidón de mandioca", "m"),
            "lomo-cocido": ("Lomito vacuno a la plancha", None),
            "lomo-vacuno": ("Lomito vacuno", None),
            "pan-blanco": ("Pan blanco (felipe)", None),
            "picana": ("Tapa cuadril (picaña)", "f"),
            "pochoclo": ("Pororó sin aceite", None),
            "pochoclo-caramelo": ("Pororó acaramelado", None),
            "queso-dambo": ("Queso danbo", None),
            "solomillo-cerdo": ("Lomito de cerdo", None),
            "vainillas": ("Vainillas", None),
        },
        "recetas": {},
    },
    "bo": {
        "tuteo": True,
        "palabras": {
            **_COMUNES,
            "asadera/asaderas f": "bandeja/bandejas f",
            "boniato/boniatos m": "camote/camotes m",
            "calabacín/calabacines m": "zapallo butternut/zapallos butternut m",
            "calabaza/calabazas f": "zapallo/zapallos m",
            "cebolla de verdeo f": "cebolla verde f",
            "verdeo m": "cebolla verde f",
            "chaucha/chauchas f": "vainita/vainitas f",
            "feta/fetas f": "rebanada/rebanadas f",
            "frankfurter/frankfurters m": "salchicha/salchichas f",
            "galletita/galletitas f": "galleta/galletas f",
            "heladera/heladeras f": "refrigerador/refrigeradores m",
            "maíz para pop m": "maíz para pipoca m",
            "mandioca/mandiocas f": "yuca/yucas f",
            "manteca/mantecas f": "mantequilla/mantequillas f",
            "mondongo m": "panza f",
            "morrón/morrones m": "pimentón/pimentones m",
            "pimentón m": "páprika f",
            "muzzarella f": "mozzarella f",
            "panceta f": "tocino m",
            "pancho/panchos m": "hot dog/hot dogs m",
            "papel manteca m": "papel mantequilla m",
            "poroto/porotos m": "frijol/frijoles m",
            "porotos frutilla mp": "frijoles cranberry mp",
            "quinoa f": "quinua f",
            "refresco/refrescos m": "gaseosa/gaseosas f",
            "repasador/repasadores m": "paño de cocina/paños de cocina m",
            "soja f": "soya f",
            "zucchini m": "zapallito italiano m",
            "queso feta m": "queso feta m",
            "manteca de cacao f": "manteca de cacao f",
        },
        "alimentos": {
            "aji-picante": ("Locoto o ají picante", None),
            "azucar-rubia": ("Azúcar morena", None),
            "bife-ancho": ("Ojo de bife", None),
            "bife-angosto": ("Bife chorizo", None),
            "calabaza": ("Zapallo butternut", "m"),
            "calabaza-asada": ("Zapallo butternut asado", "m"),
            "cocoa-azucarada": ("Cacao azucarado en polvo", "m"),
            "crema-acida": ("Crema agria", None),
            "fecula-mandioca": ("Almidón de yuca", "m"),
            "grasa-cerdo": ("Manteca de cerdo", "f"),
            "lomo-cocido": ("Lomito de res a la plancha", None),
            "lomo-vacuno": ("Lomito de res", None),
            "pata-pollo": ("Pierna de pollo con piel", None),
            "picana": ("Picaña", None),
            "picana-cocida": ("Picaña a la plancha", None),
            "platano-macho": ("Plátano de freír", None),
            "pochoclo": ("Pipoca sin aceite", "f"),
            "pochoclo-caramelo": ("Pipoca acaramelada", "f"),
            "porotos-alubia": ("Frijoles blancos (secos)", None),
        },
        "recetas": {},
    },
    "pe": {
        "tuteo": True,
        "palabras": {
            **_COMUNES,
            "asadera/asaderas f": "bandeja/bandejas f",
            "banana/bananas f": "plátano/plátanos m",
            "banana y avena licuadas f": "plátano y avena licuados m",
            "boniato/boniatos m": "camote/camotes m",
            "bife/bifes m": "bistec/bistecs m",
            "calabacín/calabacines m": "zapallo butternut/zapallos butternut m",
            "calabaza/calabazas f": "zapallo/zapallos m",
            "camarón/camarones m": "langostino/langostinos m",
            "cebolla de verdeo f": "cebollita china f",
            "verdeo m": "cebollita china f",
            "chaucha/chauchas f": "vainita/vainitas f",
            "cilantro m": "culantro m",
            "dulce de leche m": "manjar blanco m",
            "feta/fetas f": "tajada/tajadas f",
            "frankfurter/frankfurters m": "hot dog/hot dogs m",
            "frutilla/frutillas f": "fresa/fresas f",
            "galletita/galletitas f": "galleta/galletas f",
            "heladera/heladeras f": "refrigeradora/refrigeradoras f",
            "jengibre m": "kion m",
            "maíz para pop m": "maíz para canchita m",
            "mandioca/mandiocas f": "yuca/yucas f",
            "manteca/mantecas f": "mantequilla/mantequillas f",
            "mejillón/mejillones m": "choro/choros m",
            "merienda/meriendas f": "lonche/lonches m",
            "morrón/morrones m": "pimiento/pimientos m",
            "pimentón m": "páprika f",
            "muslo/muslos m": "encuentro/encuentros m",
            "muzzarella f": "mozzarella f",
            "panceta f": "tocino m",
            "pancho/panchos m": "hot dog/hot dogs m",
            "papel manteca m": "papel mantequilla m",
            "poroto/porotos m": "frijol/frijoles m",
            "porotos frutilla mp": "frijoles cranberry mp",
            "porotos caupí mp": "frijoles castilla mp",
            "puerro/puerros m": "poro/poros m",
            "quinoa f": "quinua f",
            "refresco/refrescos m": "gaseosa/gaseosas f",
            "remolacha/remolachas f": "beterraga/beterragas f",
            "repasador/repasadores m": "secador/secadores m",
            "repollo/repollos m": "col/coles f",
            "repollo chino m": "col china f",
            "repollo colorado m": "col morada f",
            "repollo crespo m": "col crespa f",
            "salsa de soja f": "sillao m",
            "soja f": "soya f",
            "zapallito/zapallitos m": "zapallito italiano/zapallitos italianos m",
            "zucchini m": "zapallito italiano m",
            "queso feta m": "queso feta m",
            "banana split f": "banana split f",
            "manteca de cacao f": "manteca de cacao f",
        },
        "alimentos": {
            "arveja-china": ("Holantao", "m"),
            "azucar-impalpable": ("Azúcar en polvo", None),
            "brotes-soja": ("Frejolito chino", "m"),
            "calabaza": ("Zapallo butternut", "m"),
            "calabaza-asada": ("Zapallo butternut asado", "m"),
            "cocoa-azucarada": ("Cacao azucarado en polvo", "m"),
            "crema-acida": ("Crema agria", None),
            "grasa-cerdo": ("Manteca de cerdo", "f"),
            "harina-leudante": ("Harina preparada", None),
            "harina-trigo": ("Harina de trigo sin preparar", None),
            "lomo-cocido": ("Lomo fino a la plancha", None),
            "lomo-vacuno": ("Lomo fino de res", None),
            "pan-blanco": ("Pan blanco", None),
            "pata-pollo": ("Pierna de pollo con piel", None),
            "picana": ("Picaña", None),
            "picana-cocida": ("Picaña a la plancha", None),
            "pochoclo": ("Canchita sin aceite", "f"),
            "pochoclo-caramelo": ("Canchita acaramelada", "f"),
            "pollo-garron": ("Pierna con encuentro de pollo", None),
            "platano-macho": ("Plátano bellaco (para freír)", None),
            "porotos-alubia": ("Frijoles blancos (secos)", None),
            "porotos-amarillos": ("Frijoles canario (secos)", None),
            "porotos-pallares": ("Pallares (secos)", None),
            "vieiras": ("Conchas de abanico", "fp"),
        },
        "recetas": {},
    },
    **CENTROAMERICA,
    **{codigo: {**p, "palabras": {**_COMUNES, **p["palabras"]}} for codigo, p in (("ve", VE), ("pa", PA), ("cr", CR))},
    "es": ESPANA,
}

PAISES.update(PAISES_EC_CO)
PAISES["mx"] = {**MX, "palabras": {**_COMUNES, **MX["palabras"]}}

_DETERMINANTES = [  # m, f, mp, fp
    ("el", "la", "los", "las"),
    ("del", "de la", "de los", "de las"),
    ("al", "a la", "a los", "a las"),
    ("un", "una", "unos", "unas"),
    ("mucho", "mucha", "muchos", "muchas"),
    ("poco", "poca", "pocos", "pocas"),
]
_GENEROS = ("m", "f", "mp", "fp")
_ADJETIVOS = (
    "ahumad|asad|congelad|licuad|pisad|fresc|madur|dorad|rellen|cortad|crud|tiern|sol|enter|cocid|hervid|rallad|picad|saltead|"
    "sec|amarill|roj|blanc|pelad|frit|triturad|aceitad|untad|negr|livian|complet|húmed|invertid|salad|caser"
)


def _leer(forma):
    palabra, genero = forma.rsplit(" ", 1)
    singular, _, plural = palabra.partition("/")
    return singular, plural, genero


def _tabla(palabras):
    """palabra → (género, palabra nueva, género nuevo), en minúscula."""
    tabla = {}
    for antes, despues in palabras.items():
        (s, p, g), (s2, p2, g2) = _leer(antes), _leer(despues)
        tabla[s.lower()] = (g, s2, g2)
        if p:
            tabla[p.lower()] = (g + "p", p2, g2 + "p")
    return tabla


def _como(original, nueva):
    return nueva[0].upper() + nueva[1:] if original[:1].isupper() else nueva


class Traductor:
    def __init__(self, pais):
        self.tuteo = pais["tuteo"]
        self.punto = pais.get("punto", False)  # 1.5 litros y no 1,5
        self.antes, self.despues = ([(re.compile(a), b) for a, b in pais.get(k, [])] for k in ("antes", "despues"))
        adjetivos = "|".join(filter(None, [_ADJETIVOS, pais.get("adjetivos")]))
        self.tabla = _tabla(pais["palabras"])
        # Lo que no concuerda solo: (expresión, reemplazo), sobre el texto ya cambiado.
        self.arreglos = [(re.compile(a), b) for a, b in pais.get("arreglos", ())]
        palabras = "|".join(sorted(map(re.escape, self.tabla), key=len, reverse=True))
        dets = "|".join(sorted({d for fila in _DETERMINANTES for d in fila}, key=len, reverse=True))
        self.patron = re.compile(
            rf"(?<![\w-])(?:(?P<det>{dets}) )?(?P<pal>{palabras})(?P<adj>(?: (?:más )?(?:{adjetivos})[oa]s?)*)(?![\w-])", re.I
        )

    def _cambiar(self, m):
        genero, nueva, nuevo_genero = self.tabla[m["pal"].lower()]
        det, adj = m["det"] or "", m["adj"]
        if genero != nuevo_genero:
            i, j = _GENEROS.index(genero), _GENEROS.index(nuevo_genero)
            fila = next((f for f in _DETERMINANTES if f[i] == det.lower()), None)
            if fila:
                det = _como(det, fila[j])
            final = ("o", "a", "os", "as")[j]
            adj = re.sub(r"(?<!m)[oa]s?(?= |$)", final, adj)
        return (det + " " if det else "") + _como(m["pal"], nueva) + adj

    def _palabras(self, t):
        for patron, nuevo in self.antes:
            t = patron.sub(nuevo, t)
        return self.patron.sub(self._cambiar, t)

    def texto(self, t):
        # Las referencias de los pasos ({el boniato picado}) concuerdan solas:
        # adentro solo se toca el nombre escrito a mano ({x=soja}).
        partes = re.split(r"(\{[^{}]*\})", t)
        for i, p in enumerate(partes):
            if not p.startswith("{"):
                partes[i] = self._palabras(p)
            elif "=" in p and not p.startswith("{tiempo"):
                antes, alias = p[:-1].split("=", 1)
                partes[i] = antes + "=" + self._palabras(alias) + "}"
            elif not p.startswith(("{tiempo", "{si")):  # {boniato:pisarlo}, {el pan tibio}
                m = re.match(r"(\{(?:(?:el|del) )?[\w-]+)(.*)", p)
                resto = m[2]
                for patron, nuevo in self.antes:
                    resto = patron.sub(nuevo, resto)
                partes[i] = m[1] + resto
        if self.punto:
            partes = [re.sub(r"(?<=\d),(?=\d)", ".", p) for p in partes]
        if self.tuteo:
            partes = [p if p.startswith("{") else a_tu(p) for p in partes]
        t = "".join(partes)
        for patron, nuevo in self.despues:
            t = patron.sub(nuevo, t)
        return self._arreglar(t)

    def _arreglar(self, t):
        for patron, nuevo in self.arreglos:
            t = patron.sub(nuevo, t)
        return t

    def nombre(self, a):
        """El nombre de un alimento y su género, si cambió."""
        nuevo = self._arreglar(self._palabras(a["nombre"]))
        m = self.patron.match(a["nombre"])
        genero = None
        if m:
            antes, _, despues = self.tabla[m["pal"].lower()]
            if antes[0] != despues[0] or ("p" in despues) != ("p" in antes):
                genero = despues
        if genero:  # "Porotos negros (secos)" → "Alubias negras (secas)"
            final = ("o", "a", "os", "as")[_GENEROS.index(genero)]
            nuevo = re.sub(r"\((crud|sec|escurrid)[oa]s?\)", rf"(\1{final})", nuevo)
        return nuevo, genero


def _retocador(pais, receta):
    arreglos = pais.get("retoques", {})
    propios = arreglos.get(receta, [])

    def retocar(t):
        for busca, pone in [*propios, *arreglos.get("*", [])]:
            t, veces = re.subn(busca, pone, t)
            if veces and busca in retocar.usados:
                retocar.usados[busca] = True
        return t

    retocar.usados = {busca: False for busca, _ in propios}
    return retocar


def armar(pais):
    alimentos = json.loads((RAIZ / "assets/alimentos.json").read_text())
    recetas = json.loads((RAIZ / "assets/recetas.json").read_text())
    ids = {a["id"] for a in alimentos}
    assert not set(pais["alimentos"]) - ids, set(pais["alimentos"]) - ids
    sin_receta = set(pais.get("retoques", {})) - {r["id"] for r in recetas} - {"*"}
    assert not sin_receta, sin_receta
    t = Traductor(pais)
    nombres, generos, textos = {}, {}, {}
    for a in alimentos:
        nombre, genero = pais["alimentos"].get(a["id"]) or t.nombre(a)
        if nombre != a["nombre"]:
            nombres[a["id"]] = nombre
            if genero and genero != a["genero"]:
                generos[a["id"]] = genero
    for r in recetas:
        propia = pais["recetas"].get(r["id"], {})
        retocar = _retocador(pais, r["id"])
        cambios = {}
        for campo in ("titulo", "descripcion"):
            nuevo = propia.get(campo) or retocar(t.texto(r[campo]))
            if nuevo != r[campo]:
                cambios[campo] = nuevo
        pasos = propia.get("pasos") or [retocar(t.texto(p)) for p in r["pasos"]]
        for busca, usado in retocar.usados.items():
            assert usado, f"El arreglo de {r['id']} no encontró: {busca}"
        if pasos != r["pasos"]:
            cambios["pasos"] = pasos
        if cambios:
            textos[r["id"]] = cambios
    return {
        "_nota": "Lo que se llama distinto que en Uruguay, por id. Lo genera tool/generar_contenido_paises.py: no editar a mano.",
        "alimentos": nombres,
        "generos": generos,
        "recetas": textos,
    }


if __name__ == "__main__":
    for codigo, pais in PAISES.items():
        datos = armar(pais)
        (RAIZ / f"assets/contenido_{codigo}.json").write_text(json.dumps(datos, ensure_ascii=False, indent=1) + "\n")
        print(codigo, len(datos["alimentos"]), "alimentos y", len(datos["recetas"]), "recetas con nombre propio")
