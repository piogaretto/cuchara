"""Arma assets/precios_ar.json y assets/precios_br.json.

Los precios con fuente salen de las tiendas online y relevamientos citados
abajo (16/12/2026). Para los alimentos sin precio a la vista se estima: el
precio uruguayo de assets/precios.json por la relación de precios entre los
dos países dentro del mismo grupo de alimentos (la mediana de los que sí
tienen precio publicado), o la mediana general si el grupo no tiene ninguno.

Uso: python3 tool/generar_precios_paises.py
"""
import json
import statistics
from pathlib import Path

from generar_alimentos import AMPLIACION

RAIZ = Path(__file__).resolve().parent.parent

AR_FUENTES = {
    "dia": {"nombre": "Supermercados Día", "url": "https://diaonline.supermercadosdia.com.ar", "fecha": "2026-12-16",
            "nota": "Precio de lista de la tienda online (sin ofertas)."},
    "dia-22": {"nombre": "Supermercados Día", "url": "https://diaonline.supermercadosdia.com.ar", "fecha": "2026-12-22",
               "nota": "Precio de lista de la tienda online (sin ofertas)."},
    "ipcva": {"nombre": "IPCVA", "url": "https://www.ipcva.com.ar", "fecha": "2026-11-30",
              "nota": "Relevamiento de noviembre de 2026 en carnicerías y supermercados del AMBA."},
    "cepa": {"nombre": "Observatorio de Frutas y Verduras (CEPA)", "url": "https://centrocepa.com.ar", "fecha": "2026-05-31",
             "nota": "Promedio en supermercados (Coto, Carrefour, Jumbo, MásOnline) de mayo de 2026; las verduras subieron desde entonces."},
    "estimado": {"nombre": "Estimado", "url": None, "fecha": "2026-12-16",
                 "nota": "Sin precio a la vista: el precio uruguayo por la relación de precios del grupo."},
}
# id: (precio por kg o litro en ARS, fuente, detalle)
AR = {
    "arroz-blanco": (2240, "dia", "Arroz largo fino Ala 1 kg, $2.240"),
    "arroz-parboiled": (2630, "dia", "Arroz parboil Molinos Ala 1 kg, $2.630"),
    "arroz-integral": (2100, "dia", "Arroz integral Cuquets 1 kg, $2.100"),
    "lentejas": (5253, "dia", "Lentejas Día 400 g, $2.101"),
    "garbanzos": (4953, "dia", "Garbanzos Día 400 g, $1.981"),
    "porotos-alubia": (7890, "dia", "Porotos alubia Día 400 g, $3.156"),
    "fideos-secos": (3900, "dia", "Spaghetti Luchetti 500 g, $1.950"),
    "aceite-girasol": (3967, "dia", "Aceite de girasol Día 1,5 l, $5.950"),
    "harina-trigo": (1275, "dia", "Harina 0000 Día 1 kg, $1.275"),
    "avena": (6000, "dia", "Avena tradicional Morixe 400 g, $2.400"),
    "atun-al-agua": (19492, "dia", "Lomitos de atún al natural Día 354 g, $6.900"),
    "leche-entera": (1965, "dia", "Leche entera Día sachet 1 l, $1.965"),
    "leche-semidescremada": (2390, "dia", "Leche semidescremada Día larga vida 1 l, $2.390"),
    "leche-descremada": (2225, "dia", "La Serenísima Multidefensa 1 % 1 l, $2.225"),
    "yogur-griego": (18017, "dia", "Yogur griego natural Yogurísimo 300 g, $5.405"),
    "huevos": (7317, "dia", "Huevo blanco grande Día 12 u., $4.390; supuesto 50 g por huevo"),
    "pollo-entero": (4390, "dia", "Pollo entero, $4.390/kg"),
    "mani": (9980, "dia", "Maní pelado y salado Día 500 g, $4.990 (sin sal no figura)"),
    "mantequilla-mani": (10103, "dia", "Pasta de maní King 485 g, $4.900"),
    "miel": (21277, "dia", "Miel Aleluya 470 g, $10.000"),
    "merluza": (31800, "dia", "Filet de merluza Día 500 g, $15.900"),
    "carne-picada-magra": (18725, "dia", "Picada especial Catter Meat 400 g, $7.490"),
    "bebida-soja": (4200, "dia", "Ades soja 1 l, $4.200"),
    "tomate": (3290, "dia", "Tomate redondo, $3.290/kg"),
    "banana": (2790, "dia", "Banana, $2.790/kg"),
    "zanahoria": (1390, "dia", "Zanahoria, $1.390/kg"),
    "papa": (1310, "cepa", "Papa, ~$1.310/kg en supermercados"),
    "cebolla": (1213, "cepa", "Cebolla, $1.213/kg en supermercados"),
    "lechuga": (4966, "cepa", "Lechuga, $4.966/kg en supermercados"),
    "boniato": (1929, "cepa", "Batata, $1.929/kg en supermercados"),
    "zapallo": (682, "cepa", "Zapallo, $682/kg en supermercados"),
}

BR_FUENTES = {
    "sonda": {"nombre": "Sonda Supermercados (São Paulo)", "url": "https://www.sondadelivery.com.br", "fecha": "2026-12-16",
              "nota": "Preço da loja online; alguns itens com oferta do dia."},
    "sonda-22": {"nombre": "Sonda Supermercados (São Paulo)", "url": "https://www.sondadelivery.com.br", "fecha": "2026-12-22",
                 "nota": "Preço da loja online; algumas páginas eram cópias de outubro a dezembro."},
    "procon-sp": {"nombre": "Procon-SP, pesquisa da cesta básica", "url": "https://www.procon.sp.gov.br", "fecha": "2026-10-31",
                  "nota": "Preço médio na cidade de São Paulo em outubro de 2026."},
    "atacadao": {"nombre": "Atacadão", "url": "https://www.atacadao.com.br", "fecha": "2026-12-16", "nota": "Preço unitário da loja online."},
    "estimado": {"nombre": "Estimado", "url": None, "fecha": "2026-12-16",
                 "nota": "Sem preço à vista: o preço uruguaio pela relação de preços do grupo."},
}
BR = {
    "tofu-firme": (67.96, "sonda", "Tofu Imperial Goshen Vegges 500 g, R$ 33,98"),
    "pechuga-pollo": (29.69, "sonda", "Filé de peito de frango Pioneiro congelado 1 kg, R$ 29,69"),
    "carne-picada-comun": (41.78, "sonda", "Carne moída Friboi 500 g, R$ 20,89"),
    "carne-picada-magra": (81.38, "sonda", "Carne moída de patinho D'Cheff 500 g, R$ 40,69"),
    "merluza": (50.38, "sonda", "Filé de merluza New Fish 500 g, R$ 25,19"),
    "salmon": (99.90, "sonda", "Filé de salmão com pele 800 g, R$ 79,92"),
    "atun-al-agua": (108.25, "sonda", "Atum sólido natural Gomes da Costa 120 g, R$ 12,99"),
    "arroz-blanco": (6.59, "sonda", "Arroz branco Camil 1 kg, R$ 6,59"),
    "arroz-integral": (7.03, "sonda", "Arroz integral Prato Fino 1 kg, R$ 7,03"),
    "arroz-parboiled": (4.89, "sonda", "Arroz parboilizado Blue Ville 1 kg, R$ 4,89"),
    "quinoa": (126.45, "sonda", "Quinoa em grãos Vitalin 200 g, R$ 25,29"),
    "lentejas": (29.98, "sonda", "Lentilha Yoki 400 g, R$ 11,99"),
    "garbanzos": (31.05, "sonda", "Grão-de-bico Kisabor 400 g, R$ 12,42"),
    "porotos-negros": (8.68, "sonda", "Feijão-preto Carunchão 1 kg, R$ 8,68"),
    "porotos-colorados": (12.99, "sonda", "Feijão rajado Kicaldo 1 kg, R$ 12,99"),
    "porotos-alubia": (17.59, "sonda", "Feijão-branco Kicaldo 1 kg, R$ 17,59"),
    "avena": (29.90, "sonda", "Aveia em flocos finos Macroforma 500 g, R$ 14,95"),
    "salvado-avena": (13.98, "atacadao", "Farelo de aveia Kodilar 500 g, R$ 6,99"),
    "soja-texturizada": (22.43, "sonda", "Proteína de soja texturizada Camil 400 g, R$ 8,97"),
    "fideos-integrales": (13.18, "sonda", "Macarrão integral Orquídea 500 g, R$ 6,59"),
    "fideos-secos": (6.90, "procon-sp", "Macarrão com ovos 500 g, R$ 3,45"),
    "harina-trigo": (4.32, "procon-sp", "Farinha de trigo, R$ 4,32/kg"),
    "papa": (7.75, "procon-sp", "Batata, R$ 7,75/kg"),
    "cebolla": (8.36, "procon-sp", "Cebola, R$ 8,36/kg"),
    "huevos": (16.83, "procon-sp", "Ovos brancos, R$ 10,10 a dúzia; 50 g por ovo"),
    "pollo-entero": (11.17, "procon-sp", "Frango resfriado inteiro, R$ 11,17/kg"),
    "leche-polvo-entera": (44.28, "procon-sp", "Leite em pó integral 400 g, R$ 17,71"),
    "pan-blanco": (18.07, "procon-sp", "Pão francês, R$ 18,07/kg"),
    "aceite-girasol": (17.77, "sonda", "Óleo de girassol Liza 900 ml, R$ 15,99"),
    "aceite-canola": (24.43, "sonda", "Óleo de canola Liza 900 ml, R$ 21,99"),
    "aceite-oliva": (59.80, "atacadao", "Azeite extra virgem Andorinha 500 ml, R$ 29,90"),
    "leche-entera": (5.79, "sonda", "Leite integral Italac 1 l, R$ 5,79"),
    "leche-descremada": (5.79, "sonda", "Leite desnatado Italac 1 l, R$ 5,79"),
    "leche-semidescremada": (6.55, "sonda", "Leite semidesnatado Itambé 1 l, R$ 6,55"),
    "leche-sin-lactosa": (5.99, "sonda", "Leite desnatado zero lactose Batavo 1 l, R$ 5,99"),
    "yogur-descremado": (16.82, "sonda", "Iogurte natural desnatado Batavo 1,15 kg, R$ 19,34"),
    "yogur-griego": (41.38, "sonda", "Iogurte grego original Danone 340 g, R$ 14,07"),
    "queso-magro": (44.98, "sonda", "Queijo minas frescal light Polenghi 400 g, R$ 17,99"),
    "requeson": (49.98, "sonda", "Queijo cottage Tirolez 400 g, R$ 19,99"),
    "mantequilla-mani": (33.31, "sonda", "Pasta de amendoim Fit Food 450 g, R$ 14,99"),
    "mani": (26.16, "sonda", "Amendoim torrado com casca De Marchi 500 g, R$ 13,08"),
    "semillas-chia": (98.93, "sonda", "Chia em grãos Da Magrinha 150 g, R$ 14,84"),
    "bebida-almendras": (25.29, "sonda", "Bebida de amêndoa A Tal da Castanha 1 l, R$ 25,29"),
    "proteina-whey": (306.64, "sonda", "Whey concentrado Puravida 450 g, R$ 137,99"),
    "tomate": (25.50, "sonda", "Tomate italiano, R$ 25,50/kg"),
    "banana": (3.99, "sonda", "Banana nanica 1,1 kg, R$ 4,39"),
    "manzana": (10.66, "sonda", "Maçã 1 kg, R$ 10,66"),
    "palta": (18.80, "sonda", "Abacate avocado 550 g, R$ 10,34"),
    "brocoli": (58.25, "sonda", "Brócolis ninja bandeja 200 g, R$ 11,65"),
    "zanahoria": (8.24, "sonda", "Cenoura 550 g, R$ 4,53"),
    "zapallito": (13.50, "sonda", "Abobrinha italiana 600 g, R$ 8,10"),
}

# Ampliación del catálogo (22/12/2026). Va aparte para que sus precios no muevan
# las estimaciones de los alimentos que ya estaban.
AR_AMPLIACION = {
    "asado-de-tira": (17162, "ipcva", "Asado de tira, $17.162/kg de promedio"),
    "jamon-cocido": (29950, "dia-22", "Jamón cocido Paladini 200 g, $5.990"),
    "frankfurter": (8895, "dia-22", "Salchichas Opi 190 g, $1.690"),
    "arvejas-congeladas": (10829, "dia-22", "Arvejas congeladas Día 350 g, $3.790"),
    "arvejas-lata": (2441, "dia-22", "Arvejas secas remojadas Día 340 g, $830"),
    "tomate-lata": (4225, "dia-22", "Tomate perita Arcor 400 g, $1.690"),
    "pure-tomate": (2632, "dia-22", "Tomate triturado Día 950 g, $2.500"),
    "aceitunas-verdes": (18786, "dia-22", "Aceitunas verdes descarozadas Día 140 g, $2.630"),
    "aceitunas-negras": (20764, "dia-22", "Aceitunas negras Castell 280 g, $5.814"),
    "muzzarella": (25920, "dia-22", "Muzzarella Día 250 g, $6.480"),
    "queso-parmesano": (41467, "dia-22", "Queso rallado Día 150 g, $6.220"),
    "queso-crema": (11438, "dia-22", "Queso crema Día 480 g, $5.490"),
    "queso-crema-light": (11438, "dia-22", "Queso crema light Día 480 g, $5.490"),
    "crema-leche": (11995, "dia-22", "Crema de leche Día 200 ml, $2.399"),
    "manteca": (19450, "dia-22", "Manteca sin sal Día 200 g, $3.890"),
    "azucar": (1420, "dia-22", "Azúcar común Día 1 kg, $1.420"),
    "azucar-mascabo": (3436, "dia-22", "Azúcar rubia mascabo Ledesma 800 g, $2.749"),
    "dulce-leche": (7250, "dia-22", "Dulce de leche Día 400 g, $2.900"),
    "sal": (2380, "dia-22", "Sal fina Día 500 g, $1.190"),
    "mostaza": (4614, "dia-22", "Mostaza Natura 500 g, $2.307"),
    "mayonesa": (3570, "dia-22", "Mayonesa Día 500 ml, $1.785"),
    "vinagre-manzana": (4060, "dia-22", "Vinagre de manzana Día 500 ml, $2.030"),
    "vinagre-vino": (3380, "dia-22", "Vinagre de vino Día 500 ml, $1.690"),
    "aceto-balsamico": (16860, "dia-22", "Aceto reducción Cocinero 250 ml, $4.215"),
}

BR_AMPLIACION = {
    "lomo-vacuno": (153.98, "sonda-22", "Filé mignon em bife 500 g, R$ 76,99"),
    "cuadril": (69.98, "sonda-22", "Alcatra em bife 500 g, R$ 34,99"),
    "bife-angosto": (69.98, "sonda-22", "Contrafilé Friboi bife 500 g, R$ 34,99"),
    "bondiola": (40.69, "sonda-22", "Copa-lombo suína temperada Prieto 800 g, R$ 32,55"),
    "sardinas-lata": (115.73, "sonda-22", "Sardinha em óleo Coqueiro 75 g, R$ 8,68"),
    "camarones": (82.23, "sonda-22", "Camarão sete-barbas descascado New Fish 400 g, R$ 32,89"),
    "higado-vacuno": (25.28, "sonda-22", "Fígado bovino 500 g, R$ 12,64"),
    "corazon-vacuno": (17.58, "sonda-22", "Coração bovino 500 g, R$ 8,79"),
    "jamon-cocido": (31.88, "sonda-22", "Presunto sem capa Sadia 250 g, R$ 7,97"),
    "chorizo-seco": (19.9, "sonda-22", "Linguiça calabresa Seara 500 g, R$ 9,95"),
    "porotos-caupi": (7.59, "sonda-22", "Feijão-fradinho Kicaldo 1 kg, R$ 7,59"),
    "porotos-pinto": (10.66, "sonda-22", "Feijão-carioca Camil 1 kg, R$ 10,66"),
    "harina-arroz": (9.89, "sonda-22", "Farinha de arroz Urbano 1 kg, R$ 9,89"),
    "harina-avena": (31.09, "sonda-22", "Farinha de aveia integral Quaker 450 g, R$ 13,99"),
    "mandioca": (16.48, "sonda-22", "Mandioca Caisp a vácuo 600 g, R$ 9,89"),
    "calabaza": (8.05, "sonda-22", "Abóbora paulista 600 g, R$ 4,83"),
    "berenjena": (13.3, "sonda-22", "Berinjela 600 g, R$ 7,98"),
    "morron-verde": (22.22, "sonda-22", "Pimentão verde 600 g, R$ 13,33"),
    "morron-amarillo": (26.17, "sonda-22", "Pimentão amarelo 600 g, R$ 15,70"),
    "girgolas": (73.1, "sonda-22", "Cogumelo shimeji branco Caisp 200 g, R$ 14,62"),
    "pepino": (7.7, "sonda-22", "Pepino comum 600 g, R$ 4,62"),
    "kale": (37.36, "sonda-22", "Couve-manteiga orgânica Caisp, a mais parecida, 250 g, R$ 9,34"),
    "tomate-lata": (24.73, "sonda-22", "Tomate pelado Sacciali 400 g, R$ 9,89"),
    "mango": (9.87, "sonda-22", "Manga palmer 550 g, R$ 5,43"),
    "papaya": (17.06, "sonda-22", "Mamão formosa 1,4 kg, R$ 23,89"),
    "melon": (7.71, "sonda-22", "Melão amarelo 2,1 kg, R$ 16,19"),
    "sandia": (3.63, "sonda-22", "Melancia 10 kg, R$ 36,33"),
    "uva": (13.98, "sonda-22", "Uva vermelha 500 g, R$ 6,99"),
    "limon": (14.44, "sonda-22", "Limão-siciliano 500 g, R$ 7,22"),
    "lima": (10.05, "sonda-22", "Limão-taiti 550 g, R$ 5,53"),
    "pasas-uva": (31.76, "sonda-22", "Uva-passa preta sem semente 250 g, R$ 7,94"),
    "ciruelas-secas": (74.36, "sonda-22", "Ameixa seca sem caroço 250 g, R$ 18,59"),
    "castanas-caju": (164.2, "sonda-22", "Castanha-de-caju Amigos do Bem 150 g, R$ 24,63"),
    "castanas-para": (300.6, "sonda-22", "Castanha-do-pará Rebela 150 g, R$ 45,09"),
    "semillas-sesamo": (135.6, "sonda-22", "Gergelim Vitao 150 g, R$ 20,34"),
    "muzzarella": (45.9, "sonda-22", "Queijo muçarela pedaço 500 g, R$ 22,95"),
    "queso-dambo": (49.9, "sonda-22", "Queijo prato fatiado 200 g, R$ 9,98"),
    "queso-parmesano": (143.54, "sonda-22", "Queijo parmesão Faixa Azul 195 g, R$ 27,99"),
    "queso-azul": (89.87, "sonda-22", "Queijo gorgonzola Quatá 150 g, R$ 13,48"),
    "crema-leche": (43.8, "sonda-22", "Creme de leite fresco Verde Campo 500 g, R$ 21,90"),
    "manteca": (58.95, "sonda-22", "Manteiga sem sal D'or 200 g, R$ 11,79"),
    "margarina": (19.58, "sonda-22", "Margarina Delícia 500 g, R$ 9,79"),
    "aceite-soja": (10.99, "sonda-22", "Óleo de soja Liza 900 ml, R$ 9,89"),
    "azucar": (4.61, "sonda-22", "Açúcar refinado Guarani 1 kg, R$ 4,61"),
    "azucar-mascabo": (18.47, "sonda-22", "Açúcar mascavo Guimarães 1 kg, R$ 18,47"),
    "ajo": (70.38, "sonda-22", "Alho Bello 500 g, R$ 35,19"),
}


def redondear(v, moneda):
    if moneda == "BRL":
        return round(v, 2) if v < 100 else round(v, 1)
    return int(round(v / 10) * 10) if v > 1000 else int(round(v))


# Supuestos a mano donde la relación del grupo engaña: en Uruguay la suprema
# sale 3,3 veces el pollo entero; en Argentina, unas 2,2.
AR_SUPUESTOS = {
    "pechuga-pollo": (9900, "Supuesto: unas 2,25 veces el pollo entero de Día ($4.390/kg)"),
    "muslo-pollo": (6200, "Supuesto: entre el pollo entero y la pechuga"),
    "queso-magro": (14500, "Supuesto: queso cremoso light de góndola"),
    "ricota-magra": (7000, "Supuesto: ricota de 500 g a unos $3.500"),
    "aceite-soja": (3967, "Supuesto: igual que el de girasol ($3.967/l)"),
}
BR_SUPUESTOS = {
    "muslo-pollo": (16.0, "Estimado: entre o frango inteiro (R$ 11,17/kg) e o peito (R$ 29,69/kg)"),
    "nalga": (60.48, "Supuesto: como o coxão duro em bife, 500 g, R$ 30,24"),
    "pechuga-pavo-fiambre": (60, "Supuesto: casi el doble que el presunto (R$ 31,88/kg)"),
    "salame": (90, "Supuesto: casi el triple que el presunto (R$ 31,88/kg)"),
    "mortadela": (22, "Supuesto: menos que el presunto (R$ 31,88/kg)"),
    "panceta": (45, "Supuesto: más que el presunto (R$ 31,88/kg)"),
    "frankfurter": (15, "Supuesto: algo menos que la linguiça calabresa (R$ 19,90/kg)"),
    "morcilla": (35, "Supuesto: más que la linguiça calabresa (R$ 19,90/kg)"),
    "name": (10, "Supuesto: algo menos que la mandioca (R$ 16,48/kg)"),
    "quiabo": (15, "Supuesto: verdura común en Brasil, como la berenjena (R$ 13,30/kg)"),
    "chayote": (7, "Supuesto: verdura común en Brasil, como el pepino (R$ 7,70/kg)"),
    "anana": (6.66, "Abacaxi pérola, R$ 9,99 a unidade; supuesto 1,5 kg"),
    "acerola": (20, "Supuesto: fruta común en Brasil"),
    "maracuya": (14, "Supuesto: fruta común en Brasil, como el limón (R$ 14,44/kg)"),
    "leche-coco": (25, "Supuesto: mucho más común que en Uruguay"),
    "agua-coco": (12, "Supuesto: mucho más común que en Uruguay"),
}

# Grupos parecidos en precio se juntan para estimar.
FAMILIA = {
    "tuberculo": "verduras", "verdura-acompanamiento": "verduras", "verdura-cruda": "verduras", "hoja-verde": "verduras",
    "fruta": "frutas", "palta": "frutas",
    "leche": "lacteos", "yogur": "lacteos", "queso": "lacteos", "leche-en-polvo": "lacteos",
    "cereal": "secos", "harina": "secos", "copos-desayuno": "secos", "legumbre": "secos", "crocante": "secos",
    "fruto-seco": "untables", "untable": "untables", "semillas": "untables",
    "marisco": "proteina-principal", "achura": "proteina-principal", "fiambre": "proteina-principal",
    "aromatico": "verduras", "legumbre-cocida": "conservas", "conserva": "conservas", "tomate-conserva": "conservas",
    "crema": "lacteos", "grasa": "lacteos", "fruta-seca": "untables",
}


def relaciones(reales, uy, grupo):
    """La relación de precios con Uruguay de cada familia, y la general."""
    ratios = {}
    for i, (p, _, _) in reales.items():
        if uy[i]["porKg"] > 0:
            ratios.setdefault(grupo[i], []).append(p / uy[i]["porKg"])
    general = statistics.median([r for rs in ratios.values() for r in rs])
    return {g: statistics.median(rs) for g, rs in ratios.items()}, general


def armar(reales, ampliacion, fuentes, moneda, supuestos):
    alimentos = json.loads((RAIZ / "assets/alimentos.json").read_text())
    uy = json.loads((RAIZ / "assets/precios.json").read_text())["precios"]
    grupo = {a["id"]: FAMILIA.get(a["grupo"], a["grupo"]) for a in alimentos}
    nuevos = {fila[0] for fila in AMPLIACION}
    originales, general = relaciones(reales, uy, grupo)
    todas, _ = relaciones({**reales, **ampliacion}, uy, grupo)
    con_fuente = {**reales, **ampliacion}
    precios = {}
    for a in alimentos:
        i = a["id"]
        if i in con_fuente:
            p, f, d = con_fuente[i]
            precios[i] = {"porKg": p, "fuente": f, "detalle": d}
        elif i in supuestos:
            p, d = supuestos[i]
            precios[i] = {"porKg": p, "fuente": "estimado", "detalle": d}
        else:
            r = (todas if i in nuevos else originales).get(grupo[i])
            base = uy[i]["porKg"]
            precios[i] = {
                "porKg": redondear(base * (r or general), moneda),
                "fuente": "estimado",
                "detalle": (f"Precio uruguayo ($ {base:g}) × {r:.3g}, la relación de precios de alimentos parecidos"
                            if r else f"Precio uruguayo ($ {base:g}) × {general:.3g}, la relación general"),
            }
    return {
        "moneda": moneda,
        "unidad": "precio por kg, o por litro si el alimento se mide en ml",
        "relacionConUruguay": round(general, 4),
        "fuentes": fuentes,
        "precios": precios,
    }, general


for nombre, reales, ampliacion, fuentes, moneda, supuestos in [
    ("ar", AR, AR_AMPLIACION, AR_FUENTES, "ARS", AR_SUPUESTOS),
    ("br", BR, BR_AMPLIACION, BR_FUENTES, "BRL", BR_SUPUESTOS),
]:
    datos, general = armar(reales, ampliacion, fuentes, moneda, supuestos)
    (RAIZ / f"assets/precios_{nombre}.json").write_text(json.dumps(datos, ensure_ascii=False, indent=1) + "\n")
    print(nombre, "relación general", round(general, 4), "con fuente", len(reales) + len(ampliacion), "estimados",
          sum(1 for p in datos["precios"].values() if p["fuente"] == "estimado"))
