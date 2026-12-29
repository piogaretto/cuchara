"""Precios de referencia de España para generar_precios_paises.py.

id: (euros por kilo o litro, fuente, detalle). Lo que se vende por unidad o
con hueso se pasa a kilo con un supuesto, que el detalle dice.
"""

ES_FUENTES = {
    "mercadona": {"nombre": "Mercadona", "url": "https://tienda.mercadona.es", "fecha": "2026-12-28",
                  "nota": "Precio de la tienda online de fines de diciembre de 2026, leído en finditapp.es."},
    "carrefour": {"nombre": "Carrefour", "url": "https://www.carrefour.es/supermercado", "fecha": "2026-12-28",
                  "nota": "Precio de la tienda online de fines de diciembre de 2026, leído en finditapp.es."},
    "dia": {"nombre": "Dia", "url": "https://www.dia.es", "fecha": "2026-12-28",
            "nota": "Precio de la tienda online de fines de diciembre de 2026, leído en finditapp.es."},
    "ahorramas": {"nombre": "Ahorramas", "url": "https://www.ahorramas.com", "fecha": "2026-12-28",
                  "nota": "Precio de la tienda online de fines de diciembre de 2026, leído en finditapp.es."},
    "alcampo": {"nombre": "Alcampo", "url": "https://www.compraonline.alcampo.es", "fecha": "2026-12-29",
                "nota": "Precio de la tienda online de fines de diciembre de 2026, leído en finditapp.es."},
    "eci": {"nombre": "El Corte Inglés", "url": "https://www.elcorteingles.es/supermercado", "fecha": "2026-10-15",
            "nota": "Precio de la tienda online en octubre de 2026. Es más caro que la media, sobre todo en carnes."},
    "estimado": {"nombre": "Estimado", "url": None, "fecha": "2026-12-29",
                 "nota": "Sin precio a la vista: el precio uruguayo por la relación de precios del grupo."},
}

_POR_FUENTE = {
    "mercadona": {
        # Lácteos y huevos
        "leche-entera": (0.96, "Leche entera"), "leche-semidescremada": (0.83, "Leche semidesnatada"),
        "leche-descremada": (0.81, "Leche desnatada"), "leche-sin-lactosa": (0.91, "Leche desnatada sin lactosa"),
        "huevos": (4.75, "Huevos M, docena 2,85 €; supuesto 50 g por huevo"), "claras": (2.75, "Claras de huevo"),
        "yogur-entero": (1.33, "Yogur natural"), "yogur-griego": (1.93, "Yogur griego natural"),
        "manteca": (7.80, "Mantequilla sin sal"), "queso-fresco": (4.10, "Queso fresco de Burgos"),
        "queso-dambo": (7.56, "Queso gouda tierno, el más parecido"), "requeson": (6.75, "Queso cottage"),
        "queso-edam": (6.83, "Queso edam en lonchas"), "muzzarella": (7.20, "Mozzarella"),
        "queso-crema": (4.67, "Queso de untar"), "queso-crema-light": (7.22, "Queso de untar light"),
        "queso-cabra": (13.25, "Rulo de cabra"), "crema-light": (3.08, "Nata para cocinar"),
        # Aceites, cereales, harinas y pan
        "aceite-oliva": (3.67, "Aceite de oliva virgen extra, 3 l a 11 €"), "aceite-girasol": (1.72, "Aceite de girasol, 5 l a 8,60 €"),
        "arroz-blanco": (1.15, "Arroz redondo"), "arroz-integral": (1.65, "Arroz integral"), "arroz-sushi": (1.15, "Arroz redondo"),
        "fideos-secos": (1.20, "Macarrones"), "harina-trigo": (0.59, "Harina de trigo, 5 kg"), "azucar": (0.85, "Azúcar blanco"),
        "avena": (1.63, "Copos de avena"), "quinoa": (5.30, "Quinoa"), "pan-integral": (1.40, "Pan de molde integral"),
        "pan-rallado": (1.13, "Pan rallado"), "pan-centeno": (1.88, "Pan de centeno"), "pan-pita": (6.67, "Pan de pita"),
        # Legumbres y conservas
        "lentejas": (1.75, "Lentejas"), "garbanzos": (1.90, "Garbanzos"), "porotos-pinto": (2.30, "Alubia pinta"),
        "atun-al-agua": (11.11, "Atún al natural, 3 latas, por peso neto"), "atun-en-aceite": (10.00, "Atún en aceite, por peso neto"),
        "tomate-triturado": (1.25, "Tomate triturado"), "tomate-lata": (1.25, "Tomate triturado, el más parecido"),
        "choclo-lata": (3.69, "Maíz dulce, por peso neto"), "anana-lata": (3.47, "Piña en su jugo"), "durazno-lata": (3.65, "Melocotón en almíbar"),
        "leche-coco": (3.25, "Leche de coco"),
        # Verduras y frutas
        "papa": (0.86, "Patata, 5 kg"), "tomate": (2.00, "Tomate pera"), "zanahoria": (1.20, "Zanahoria"),
        "morron-rojo": (2.90, "Pimiento rojo"), "zapallito": (1.90, "Calabacín"), "calabaza": (3.00, "Calabaza cacahuete en trozo"),
        "brocoli": (2.70, "Brócoli"), "lechuga-repollada": (2.25, "Lechuga iceberg a 0,90 €; supuesto 400 g"),
        "cebolla": (1.40, "Cebolla"), "pepino": (1.85, "Pepino"), "escarola": (6.67, "Escarola"),
        "banana": (2.45, "Plátano de Canarias"), "manzana": (1.80, "Manzana golden"), "pera": (2.00, "Pera"),
        "naranja": (0.95, "Naranja, 5 kg"), "mandarina": (1.75, "Mandarina"), "limon": (1.90, "Limón"), "kiwi": (3.36, "Kiwi"),
        "anana": (1.60, "Piña entera"), "palta": (5.30, "Aguacate"),
        # Carnes, pescados y fiambres
        "pollo-entero": (3.50, "Pollo entero"), "muslo-pollo": (4.20, "Contramuslo sin piel"),
        "lomo-cerdo": (4.50, "Lomo de cerdo"), "solomillo-cerdo": (7.50, "Solomillo de cerdo"), "costilla-cerdo": (5.30, "Costilla de cerdo"),
        "tofu-firme": (6.36, "Tofu firme 275 g, 1,75 €"), "lubina": (12.50, "Lubina"), "mejillones": (11.80, "Mejillón con concha a 2,95 €/kg; supuesto que rinde la cuarta parte"),
        "salmon-ahumado": (35.00, "Salmón ahumado 300 g, 10,50 €"),
        "jamon-cocido": (7.78, "Jamón cocido"), "pechuga-pavo-fiambre": (10.22, "Pechuga de pavo en lonchas"),
        "chorizo-seco": (6.91, "Chorizo oreado 359 g, 2,48 €"),
        # Frutos secos, semillas y dulces
        "almendras": (11.50, "Almendras"), "mani-tostado-salado": (3.60, "Cacahuetes tostados con sal"),
        "mani": (3.60, "Cacahuetes tostados, los más parecidos"), "avellanas": (19.25, "Avellanas"),
        "mantequilla-mani": (5.30, "Crema de cacahuete"), "semillas-chia": (8.20, "Semillas de chía"), "semillas-lino": (7.93, "Semillas de lino"),
        "pasas-uva": (6.60, "Pasas"), "datiles": (6.60, "Dátiles"), "coco-rallado": (10.00, "Coco rallado"), "arandanos": (14.22, "Arándanos"),
        "miel": (5.00, "Miel"), "mermelada": (3.63, "Mermelada"), "cacao-amargo": (16.60, "Cacao puro"),
        "turron-almendras": (9.60, "Turrón de almendra"),
        # Condimentos y bebidas
        "sal": (0.45, "Sal fina 1 kg"), "ketchup": (1.75, "Ketchup 600 g, 1,05 €"), "salsa-soja": (4.80, "Salsa de soja"),
        "levadura-fresca": (8.00, "Levadura fresca"), "cafe": (8.80, "Café molido 500 g, 4,40 €"),
        "agua-tonica": (1.50, "Tónica"), "bebida-isotonica": (1.33, "Bebida isotónica"), "bebida-energizante": (4.00, "Bebida energética"),
    },
    "carrefour": {
        "pechuga-pollo": (6.19, "Pechuga de pollo"), "pechuga-pavo": (8.58, "Pechuga de pavo en filetes"),
        "merluza": (10.99, "Merluza de volanta"), "zapallo": (1.74, "Calabaza"), "repollo-colorado": (1.99, "Col lombarda"),
        "uva": (4.38, "Uva"), "kefir": (2.20, "Kéfir"), "manteca-salada": (8.20, "Mantequilla con sal"),
        "harina-avena": (2.30, "Harina de avena"), "hamburguesa-cocida": (13.29, "Hamburguesa de vacuno"),
        "cerveza": (0.79, "Cerveza, lata 33 cl a 0,26 €"),
    },
    "dia": {
        "salmon": (15.78, "Salmón congelado"), "camarones": (13.60, "Gambas peladas congeladas"), "nueces": (10.98, "Nueces peladas"),
        "ajo": (6.36, "Ajo"), "carne-picada-magra": (15.97, "Carne picada de vacuno baja en grasa"),
        "frankfurter": (2.56, "Salchichas Frankfurt 640 g, 1,64 €"), "chocolate-amargo": (11.50, "Chocolate negro 100 g, 1,15 €"),
    },
    "alcampo": {"soja-texturizada": (8.36, "Soja texturizada 250 g, 2,09 €")},
    "ahorramas": {"leche-polvo-descremada": (9.15, "Leche desnatada en polvo")},
    "eci": {
        "carne-picada-comun": (13.00, "Carne picada de vacuno"), "lomo-vacuno": (55.95, "Solomillo de ternera"),
        "bife-angosto": (35.95, "Entrecot de ternera"), "cuadril": (26.95, "Cadera de ternera"), "nalga": (26.95, "Tapa de ternera"),
        "bola-de-lomo": (26.95, "Babilla de ternera"), "peceto": (26.95, "Redondo de ternera"), "aguja": (23.95, "Aguja de ternera"),
        "paleta-vacuna": (23.95, "Espaldilla de ternera"), "colita-cuadril": (23.95, "Rabillo de cadera"),
        "vacio": (17.95, "Falda de ternera"), "falda": (17.95, "Falda de ternera"), "osobuco": (22.95, "Morcillo de ternera"),
        "picana": (35.95, "Tapilla de vacuno joven"), "entrana": (25.97, "Entraña"), "ternera-pulpa": (22.95, "Ternera magra troceada"),
        "repollo": (1.99, "Repollo"), "repollo-crespo": (1.99, "Repollo rizado"), "coliflor": (3.95, "Coliflor entera"),
        "repollo-chino": (4.99, "Col china"), "pak-choi": (5.78, "Pak choi 500 g, 2,89 €"), "chauchas": (5.90, "Judía verde"),
        "berenjena": (2.59, "Berenjena"), "puerro": (3.75, "Puerro"), "portobello": (7.96, "Champiñón portobello"),
        "morron-verde": (2.95, "Pimiento verde"), "frutillas": (9.98, "Fresas 500 g, 4,99 €"),
        "frambuesas": (24.60, "Frambuesas 150 g, 3,69 €"), "durazno": (3.25, "Melocotón"), "manzana-fuji": (2.99, "Manzana fuji"),
    },
}


def _euros(v):
    return f"{v:.2f}".replace(".", ",")


ES = {
    i: (v, fuente, detalle if "€" in detalle else f"{detalle}, {_euros(v)} € el kilo o litro")
    for fuente, precios in _POR_FUENTE.items()
    for i, (v, detalle) in precios.items()
}

# Donde la relación del rubro engaña.
ES_SUPUESTOS = {
    "proteina-soja-50": (8.36, "Supuesto: como la soja texturizada"),
    "gluten-trigo": (9, "Supuesto: gluten de trigo en bolsa de 1 kg"),
    "champinones": (5, "Supuesto: algo menos que el portobello"),
    "tempeh": (13, "Supuesto: el doble que el tofu"),
}
