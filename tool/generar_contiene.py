"""Arma assets/contiene.json: qué lleva cada alimento que alguien puede tener
que evitar (gluten, leche, carne…). De ahí salen las necesidades de
alimentación y las alergias (lib/models/necesidad.dart).

Ante la duda, sí: es peor ofrecerle gluten a un celíaco que esconderle un
fiambre que quizás no lo tenga. La avena cuenta como gluten porque el código
alimentario argentino y el uruguayo la incluyen (TACC). Los productos
industriales (fiambres, caldos, salsas) se marcan con lo que suelen llevar.

Todo alimento queda en el archivo, aunque sea con la lista vacía: si se suma
uno nuevo, acá hay que pensar qué lleva (test/necesidades_test.dart lo pide).

Uso: python3 tool/generar_contiene.py
"""
import json
from collections import defaultdict
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
alimentos = json.loads((RAIZ / "assets/alimentos.json").read_text())
grupo_de = {a["id"]: a["grupo"] for a in alimentos}
contiene = defaultdict(set)

# Grupos enteros donde nadie tiene que evitar nada, salvo lo que diga MAS.
LIMPIOS = """aceite agua cacao copos-desayuno cereal conserva cocido espesante
fruta fruta-seca hoja-verde legumbre legumbre-cocida leudante palta
saborizante semillas tomate-conserva tuberculo verdura-acompanamiento
verdura-cruda aromatico harina harina-proteica endulzante condimento bebida
gelificante grasa crema untable snack dulce crocante""".split()

GRUPOS = {
    "proteina-principal": "carne",  # los pescados y vegetales se corrigen abajo
    "achura": "carne",
    "marisco": "marisco",
    "huevo": "huevo",
    "queso": "leche lactosa",
    "leche": "leche lactosa",
    "yogur": "leche lactosa",
    "leche-en-polvo": "leche lactosa",
    "fruto-seco": "fruto-seco",
    "pan": "gluten",
    "masa": "gluten",
    "galletita-dulce": "gluten leche lactosa huevo",
    "fiambre": "carne cerdo gluten leche lactosa soja",
    "proteina-en-polvo": "",
    "plato-listo": "",
}

# Reemplaza lo del grupo.
FIJO = {}


def fijo(rasgos, ids):
    for i in ids.split():
        FIJO[i] = set(rasgos.split())


def mas(rasgos, ids):
    for i in ids.split():
        MAS[i] |= set(rasgos.split())


MAS = defaultdict(set)

# --- proteína principal
fijo("pescado", """merluza bacalao salmon atun-al-agua tilapia trucha lenguado corvina
atun-fresco cazon sardinas-lata caballa-lata atun-en-aceite anchoas caballa-fresca pez-espada
lisa mero bagre pejerrey salmon-ahumado salmon-lata sardinas-tomate bacalao-salado
anchoita-fresca dorado-mar fletan arenque arenque-escabeche anguila carpa rape abadejo lubina
pescadilla pargo besugo salmon-rosado bonito pez-limon anchoa-banco surubi sabalo mojarra
sardina-fresca salmon-cocido merluza-cocida tilapia-cocida trucha-cocida surubi-cocido
sabalo-cocido sardina-cocida huevas caviar salsa-pescado""")
fijo("soja", "tofu-firme tempeh soja-texturizada tofu-blando natto tofu-frito")
fijo("gluten", "gluten-trigo seitan-cocido")
fijo("gluten soja huevo", "hamburguesa-vegetal albondigas-vegetales")
fijo("gluten sesamo", "falafel")
mas("cerdo", """lomo-cerdo bondiola costilla-cerdo carne-picada-cerdo solomillo-cerdo
paleta-cerdo pierna-cerdo chuleta-cerdo higado-cerdo patitas-cerdo""")
mas("gluten huevo leche lactosa", "nuggets-pollo medallon-pollo")
mas("soja", "nuggets-pollo medallon-pollo atun-al-agua atun-en-aceite")

# --- mariscos
fijo("pescado marisco gluten huevo soja", "kanikama")

# --- cereales, copos, harinas, panes
mas("gluten", """fideos-integrales cuscus fideos-secos burgol cebada-perlada fideos-huevo
fideos-soba fideos-somen pasta-fresca espelta trigo-grano centeno-grano fideos-ramen avena-grano
cebada-integral fideos-espinaca pasta-fresca-espinaca avena salvado-avena salvado-trigo
germen-trigo harina-trigo harina-integral harina-avena harina-centeno semola-trigo
harina-leudante harina-cebada""")
mas("huevo", "fideos-huevo pasta-fresca pasta-fresca-espinaca fideos-ramen fideos-espinaca")
fijo("", "galletas-arroz tortilla-maiz galletas-maiz")
mas("leche lactosa", """medialuna pan-queso medialuna-queso pan-trenza pan-casero scon-queso
pan-hamburguesa pan-pancho pancitos pan-papa pan-naan muffin-ingles bizcochos-grasa pan-blanco
crutones pan-pasas""")
mas("huevo", "medialuna medialuna-queso pan-trenza scon-queso pan-casero pan-papa pan-hamburguesa pan-pancho")
mas("soja", """pan-blanco pan-hamburguesa pan-pancho pan-integral pan-rallado pan-salvado
pan-avena galletitas-agua tostadas""")
mas("carne", "bizcochos-grasa")
mas("sesamo", "pan-hamburguesa bagel grisines")

# --- lácteos y sus reemplazos
fijo("soja", "bebida-soja yogur-soja")
fijo("fruto-seco", "bebida-almendras bebida-almendras-chocolate")
fijo("", "bebida-arroz")
fijo("gluten", "bebida-avena")
fijo("leche", "leche-sin-lactosa")
mas("huevo", "ponche-huevo")
mas("gluten", "leche-chocolatada yogur-vainilla yogur-frutas yogur-griego-frutas petit-suisse")
mas("gelatina", "yogur-frutas yogur-griego-frutas petit-suisse")
# Los quesos duros y muy madurados casi no tienen lactosa (< 0,1 %).
fijo("leche", """queso-parmesano queso-gruyere queso-romano queso-emmental queso-provolone
queso-parmesano-rallado queso-cabra-duro queso-cheddar""")
mas("leche lactosa", "crema-leche crema-acida crema-light suero-polvo")

# --- frutos secos, untables, semillas
fijo("mani", "mani mani-tostado-salado mantequilla-mani harina-mani aceite-mani")
fijo("mani fruto-seco sesamo", "mix-frutos-secos")
# El coco no es un fruto seco para la mayoría de los alérgicos, ni las castañas
# europeas ni los piñones comparten familia; se dejan estos dos por prudencia.
fijo("", "coco-rallado coco-fresco")
mas("fruto-seco", "mantequilla-almendras mantequilla-caju aceite-nuez aceite-almendras")
mas("sesamo", "tahini hummus semillas-sesamo sesamo-pelado aceite-sesamo")
mas("soja", "aceite-soja")

# --- proteínas en polvo, gelatina, endulzantes
fijo("leche lactosa soja", "proteina-whey")
fijo("soja", "proteina-soja")
fijo("huevo", "clara-polvo")
mas("soja", "harina-soja proteina-soja-50")
mas("gelatina", "gelatina-sin-sabor")
mas("miel", "miel")

# --- crocantes
mas("gluten", "granola muesli trigo-inflado harina-lacteada copos-maiz arroz-inflado")
mas("fruto-seco", "granola muesli")
mas("miel", "granola")
mas("mani", "granola muesli")
mas("leche lactosa", "harina-lacteada muesli")

# --- legumbres y conservas, verduras
mas("soja", "porotos-soja edamame brotes-soja-grano porotos-soja-cocidos")

# --- fiambres
fijo("carne gluten leche lactosa soja", """pechuga-pavo-fiambre pastron corned-beef frankfurter-pollo
frankfurter-pavo chorizo-pollo""")
fijo("carne cerdo gluten", "panceta morcilla chorizo-fresco bratwurst queso-de-cerdo")
mas("huevo", "pate foie-gras leberwurst")
fijo("gluten soja huevo", "bacon-vegetal salchicha-vegetal")

# --- grasas y cremas
mas("leche lactosa", "manteca margarina manteca-salada ghee")
mas("carne", "grasa-vacuna grasa-pato grasa-cerdo")
mas("cerdo", "grasa-cerdo")

# --- dulces
mas("leche lactosa", """dulce-leche salsa-chocolate chocolate-leche chocolate-blanco
chocolate-semiamargo chocolate-amargo caramelos-leche crema-avellanas helado-vainilla
helado-chocolate flan-polvo leche-condensada crema-batida helado-frutilla palito-helado
sandwich-helado mousse-chocolate postre-chocolate postre-vainilla arroz-con-leche flan
postre-tapioca turron-almendras mani-chocolate pasas-chocolate chocolate-almendras
trufas-chocolate chocolate-taza salsa-caramelo pacoca cocada curau mazamorra-leche
capuchino-polvo panqueque-dulce-leche budin-pan arroz-con-leche-casero isla-flotante
postre-chaja quindim""")
mas("soja", """salsa-chocolate chocolate-leche chocolate-blanco chocolate-semiamargo
chocolate-amargo crema-avellanas helado-vainilla helado-chocolate helado-frutilla palito-helado
sandwich-helado mani-chocolate pasas-chocolate chocolate-almendras trufas-chocolate
chocolate-taza""")
mas("huevo", """helado-vainilla helado-chocolate helado-frutilla palito-helado sandwich-helado
mousse-chocolate postre-vainilla flan flan-polvo postre-tapioca turron-almendras turron-mani
malvaviscos quindim panqueque-dulce-leche budin-pan isla-flotante postre-chaja mazapan cocada""")
mas("gluten", """sandwich-helado panqueque-dulce-leche budin-pan postre-chaja chocolate-leche
chocolate-blanco chocolate-almendras mani-chocolate pasas-chocolate trufas-chocolate
chocolate-taza postre-chocolate postre-vainilla flan-polvo capuchino-polvo palito-helado
crema-avellanas helado-chocolate chocolate-amargo chocolate-semiamargo caramelos-leche
garrapinada""")
mas("fruto-seco", """crema-avellanas mazapan turron-almendras almendras-confitadas
chocolate-almendras trufas-chocolate chocolate-leche chocolate-blanco chocolate-amargo
chocolate-semiamargo""")
mas("mani", """turron-mani garrapinada mani-chocolate pacoca chocolate-leche chocolate-blanco
chocolate-amargo chocolate-semiamargo""")
mas("sesamo", "halva")
mas("miel", "turron-almendras turron-mani halva")
mas("gelatina", "malvaviscos gelatina-sabor gomitas caramelos-duros mousse-chocolate chicle")

# --- condimentos
mas("huevo", """mayonesa mayonesa-light salsa-tartara aderezo-ranch aderezo-roquefort
aderezo-cesar salsa-golf aderezo-mostaza-miel""")
mas("soja", """salsa-soja salsa-teriyaki salsa-hoisin salsa-ostras miso tamari mayonesa
mayonesa-light salsa-inglesa salsa-barbacoa caldo-verdura-ave caldo-carne sopa-cebolla
sopa-pollo-fideos salsa-ciruela salsa-agridulce wasabi""")
mas("gluten", """salsa-soja salsa-teriyaki salsa-hoisin salsa-ostras salsa-inglesa miso
caldo-verdura-ave caldo-carne sopa-cebolla sopa-pollo-fideos salsa-barbacoa salsa-ciruela
salsa-agridulce salsa-cheddar wasabi aderezo-cesar condimento-taco""")
mas("leche lactosa", """pesto aderezo-ranch aderezo-roquefort aderezo-cesar salsa-cheddar
sopa-cebolla caldo-verdura-ave caldo-carne sopa-pollo-fideos""")
mas("pescado", "salsa-inglesa aderezo-cesar salsa-pescado kimchi")
mas("marisco", "salsa-ostras kimchi")
mas("carne", "caldo-verdura-ave caldo-carne sopa-pollo-fideos sopa-cebolla")
mas("fruto-seco", "pesto")
mas("mani", "salsa-mani")
mas("soja", "salsa-mani")
mas("sesamo", "salsa-hoisin salsa-teriyaki")
mas("miel", "aderezo-mostaza-miel")
mas("leche lactosa", "salsa-filetto salsa-pizza")

# --- bebidas
mas("gluten", "cerveza cerveza-light malta whisky")
mas("leche lactosa", """licor-crema bebida-lactea leche-fermentada cafe-con-leche
cafe-con-leche-descremada cafe-cortado capuchino submarino te-con-leche licuado-banana
licuado-frutilla cocoa-azucarada""")

# --- galletitas y tortas (el grupo ya trae gluten, leche y huevo)
fijo("huevo leche lactosa", "torta-maiz torta-mandioca")
mas("mani", "galletitas-mani")
mas("soja", """galletitas-manteca galletitas-avena galletitas-rellenas galletitas-chips
galletitas-maria galletitas-chocolate galletitas-jengibre galletitas-coco obleas brownie
torta-chocolate alfajor-chocolate donas cono-helado""")
mas("fruto-seco", "pan-dulce brownie strudel alfajor-chocolate")

# --- snacks
mas("gluten", """pretzels barra-cereal galletitas-queso palitos-sesamo barra-cereal-chocolate
beef-jerky arroz-crackers""")
mas("leche lactosa", "galletitas-queso snack-queso barra-cereal barra-cereal-chocolate pochoclo-caramelo nachos")
mas("carne", "beef-jerky chicharron")
mas("cerdo", "chicharron")
mas("soja", "beef-jerky barra-cereal barra-cereal-chocolate arroz-crackers")
mas("sesamo", "palitos-sesamo arroz-crackers")
mas("mani fruto-seco miel", "barra-cereal barra-cereal-chocolate")
mas("huevo leche lactosa", "biscoito-polvilho")

# --- masas
mas("leche lactosa", "masa-hojaldre")
mas("soja", "masa-hojaldre tapas-tarta")
mas("carne", "tapas-tarta")

# --- cocidos
mas("gluten", """fideos-cocidos fideos-integrales-cocidos cuscus-cocido burgol-cocido cebada-cocida
avena-cocida noquis-papa sorrentinos""")
mas("huevo", "huevo-duro huevo-frito huevo-revuelto huevo-poche noquis-papa sorrentinos")
mas("leche lactosa", "huevo-revuelto pure-papas sorrentinos")
mas("carne", """pechuga-cocida muslo-asado pavo-asado picada-cocida lomo-cocido cuadril-cocido
cerdo-asado higado-cocido giba-cocida pollo-asado chorizo-pollo-cocido chorizo-cerdo-cocido
charque-cocido asado-cocido picana-cocida nalga-cocida peceto-cocido falda-cocida
paleta-cocida-vacuna osobuco-cocido lengua-cocida mondongo-cocido corazones-pollo-cocidos
pierna-cerdo-asada costilla-cerdo-asada hamburguesa-cocida sorrentinos""")
mas("cerdo", "cerdo-asado chorizo-cerdo-cocido pierna-cerdo-asada costilla-cerdo-asada sorrentinos")
mas("gluten", "chorizo-pollo-cocido chorizo-cerdo-cocido")
mas("marisco", "camarones-cocidos")

# --- platos listos, uno por uno. G gluten, L leche, H huevo, C carne, X cerdo,
# P pescado, M marisco, S soja, A maní, F fruto seco, T sésamo.
LETRAS = {"G": "gluten", "L": "leche lactosa", "H": "huevo", "C": "carne", "X": "cerdo", "P": "pescado",
          "M": "marisco", "S": "soja", "A": "mani", "F": "fruto-seco", "T": "sesamo"}
for par in """omelette:HL pizza-muzzarella:GL pizza-pepperoni:GLCX lasana-carne:GLHC lasana-verdura:GLH
ravioles-queso:GLH tortellini-queso:GLH fideos-con-queso:GL espagueti-albondigas:GLHC
hamburguesa-completa:GLHCST hamburguesa-con-queso:GLCST pancho:GCXSL empanada-carne:GCH
sandwich-fiambre:GLCXHS sandwich-atun:GPHLS burrito-carne:GLC taco-carne:GLC quesadilla:GL arepa:L
chili-carne:C guiso-carne:CG pollo-frito:GCHL bastones-pescado:GPHL camarones-rebozados:GMHL
rabas:GMH albondigas-carne:GCHL ensalada-papa:H ensalada-repollo:HL papas-fritas: aros-cebolla:GLH
arroz-frito:HSG arrollados-verdura:GSH minestron:GL sopa-pollo-verduras:CG sopa-lentejas:
sopa-tomate:GL panqueques:GLH waffles:GLH torrijas:GLH platano-frito: batido-chocolate:LS
batido-vainilla:L porotos-refritos: sufle-espinaca:GLH pastel-pollo:GLHC pamonha:L farofa:CXL
mandioca-frita: tapioca-manteca:L cornalitos-fritos:GPH merluza-frita:GPH albondigas-fritas:GCHL
coxinha:GCLH croqueta-carne:GCLH empada-pollo:GCLH kibe-frito:GC kibe-horno:GC pastel-carne-frito:GCH
pastel-queso-frito:GLH acaraje:MF arroz-carrero:CX baiao-de-dois:CXL bife-caballo:CH
croquetas-arroz:GLH camarones-bahiana:ML ninos-envueltos:C cuscuz-paulista:HPM guiso-mondongo:CX
estrogonof-carne:CLG estrogonof-pollo:CLG porotos-tropeiro:CXH feijoada:CX fideos-bolonesa:GCL
pure-zapallo:L ensalada-rusa:H salpicon-pollo:CHL tabule:G vaca-atolada:C vatapa:GMAFP yakisoba:GCSH
milanesa-carne:GCHL milanesa-carne-horno:GCHL milanesa-pollo:GCHL milanesa-pollo-horno:GCHL
milanesa-napolitana:GCHLX milanesa-soja:GSH faina:L torta-frita:GC choripan:GCX chivito:GCHLXS
pancho-muzzarella:GCXLS empanada-jamon-queso:GCXLH empanada-pollo:GCH empanada-verdura:GLH
empanada-humita:GLH tortilla-papa:H revuelto-gramajo:HCX polenta-tuco:LC guiso-lentejas-chorizo:CXG
arroz-con-pollo:C puchero:CX humita:L locro:CX pascualina:GLH tarta-jamon-queso:GLHCX
tarta-zapallitos-queso:GLH pastel-carne:CHL canelones-verdura:GLH noquis-tuco:GHCL pizza-casera:GL
fugazzeta:GL sandwich-miga:GLHCXS sandwich-caliente:GLCXS sandwich-milanesa:GCHLS ensalada-mixta:
ensalada-zanahoria-huevo:H ensalada-cesar:GLHCP ensalada-tomate-muzzarella:L huevos-rellenos:H
bunuelos-acelga:GHL vitel-tone:CHP matambre-relleno:CH pure-mixto:L salsa-blanca:GL
tuco-carne:C""".split():
    i, letras = par.split(":")
    fijo(" ".join(LETRAS[x] for x in letras), i)

# --- embarazo: lo que las guías piden evitar (NHS, FDA/EPA): alcohol, pescados
# con mucho mercurio, hígado (vitamina A), fiambres y ahumados fríos y quesos
# blandos madurados por la listeria, huevas y ostras crudas.
mas("no-embarazo", """pez-espada cazon anguila atun-fresco salmon-ahumado arenque-escabeche ostras huevas
caviar higado-vacuno higado-pollo higado-cerdo higado-cocido pate foie-gras leberwurst menudos-pollo
queso-brie queso-camembert queso-azul queso-roquefort salame salame-italiano pepperoni chorizo-seco
vino-tinto vino-blanco vino-rosado cerveza cerveza-light ron vodka whisky vino-dulce sake ginebra
licor-cafe licor-crema cachaca clerico jamon-cocido pechuga-pavo-fiambre mortadela pastron
queso-de-cerdo paleta-cocida aderezo-roquefort ponche-huevo sandwich-fiambre brotes-alfalfa
brotes-lentejas anchoa-banco pez-limon""")

for i, g in grupo_de.items():
    if g not in GRUPOS and g not in LIMPIOS:
        raise SystemExit(f"Grupo sin clasificar: {g}")
    if g == "plato-listo" and i not in FIJO:
        raise SystemExit(f"Plato sin clasificar: {i}")
    contiene[i] = set(FIJO[i]) if i in FIJO else set(GRUPOS.get(g, "").split())
    contiene[i] |= MAS[i]
desconocidos = (set(FIJO) | {k for k, v in MAS.items() if v}) - set(grupo_de)
if desconocidos:
    raise SystemExit(f"No están en el catálogo: {sorted(desconocidos)}")

(RAIZ / "assets/contiene.json").write_text(
    "{\n" + ",\n".join(f"  {json.dumps(i)}: {json.dumps(sorted(contiene[i]))}" for i in grupo_de) + "\n}\n"
)
print(len(grupo_de), "alimentos")
