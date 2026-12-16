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

RAIZ = Path(__file__).resolve().parent.parent

AR_FUENTES = {
    "dia": {"nombre": "Supermercados Día", "url": "https://diaonline.supermercadosdia.com.ar", "fecha": "2026-12-16",
            "nota": "Precio de lista de la tienda online (sin ofertas)."},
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
}
BR_SUPUESTOS = {
    "muslo-pollo": (16.0, "Estimado: entre o frango inteiro (R$ 11,17/kg) e o peito (R$ 29,69/kg)"),
}

# Grupos parecidos en precio se juntan para estimar.
FAMILIA = {
    "tuberculo": "verduras", "verdura-acompanamiento": "verduras", "verdura-cruda": "verduras", "hoja-verde": "verduras",
    "fruta": "frutas", "palta": "frutas",
    "leche": "lacteos", "yogur": "lacteos", "queso": "lacteos", "leche-en-polvo": "lacteos",
    "cereal": "secos", "harina": "secos", "copos-desayuno": "secos", "legumbre": "secos", "crocante": "secos",
    "fruto-seco": "untables", "untable": "untables", "semillas": "untables",
}


def armar(reales, fuentes, moneda, supuestos=None):
    supuestos = supuestos or {}
    alimentos = json.loads((RAIZ / "assets/alimentos.json").read_text())
    uy = json.loads((RAIZ / "assets/precios.json").read_text())["precios"]
    grupo = {a["id"]: FAMILIA.get(a["grupo"], a["grupo"]) for a in alimentos}
    ratios = {}
    for i, (p, _, _) in reales.items():
        if uy[i]["porKg"] > 0:
            ratios.setdefault(grupo[i], []).append(p / uy[i]["porKg"])
    todos = [r for rs in ratios.values() for r in rs]
    general = statistics.median(todos)
    precios = {}
    for a in alimentos:
        i = a["id"]
        if i in reales:
            p, f, d = reales[i]
            precios[i] = {"porKg": p, "fuente": f, "detalle": d}
        elif i in supuestos:
            p, d = supuestos[i]
            precios[i] = {"porKg": p, "fuente": "estimado", "detalle": d}
        else:
            r = statistics.median(ratios[grupo[i]]) if grupo[i] in ratios else general
            base = uy[i]["porKg"]
            precios[i] = {
                "porKg": redondear(base * r, moneda),
                "fuente": "estimado",
                "detalle": (f"Precio uruguayo ($ {base:g}) × {r:.3g}, la relación de precios de alimentos parecidos"
                            if grupo[i] in ratios else f"Precio uruguayo ($ {base:g}) × {r:.3g}, la relación general"),
            }
    return {
        "moneda": moneda,
        "unidad": "precio por kg, o por litro si el alimento se mide en ml",
        "relacionConUruguay": round(general, 4),
        "fuentes": fuentes,
        "precios": precios,
    }, general


for nombre, reales, fuentes, moneda, supuestos in [
    ("ar", AR, AR_FUENTES, "ARS", AR_SUPUESTOS),
    ("br", BR, BR_FUENTES, "BRL", BR_SUPUESTOS),
]:
    datos, general = armar(reales, fuentes, moneda, supuestos)
    (RAIZ / f"assets/precios_{nombre}.json").write_text(json.dumps(datos, ensure_ascii=False, indent=1) + "\n")
    print(nombre, "relación general", round(general, 4), "con fuente", len(reales), "estimados",
          sum(1 for p in datos["precios"].values() if p["fuente"] == "estimado"))
