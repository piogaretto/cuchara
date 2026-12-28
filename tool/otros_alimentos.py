"""Alimentos que no están en USDA SR28: lo brasileño y lo rioplatense.

Los usan tool/generar_alimentos.py (nutrientes), tool/generar_medidas.py
(medidas caseras) y tool/generar_precios_paises.py (precio de las caseras).

- TACO: Tabela Brasileira de Composição de Alimentos, 4ª ed. (NEPA/UNICAMP,
  2011), que se puede reproducir citando la fuente. No trae azúcares, folato,
  B12, vitaminas D, E y K, colina, selenio ni aminoácidos: quedan "sin dato".
- BLS: Bundeslebensmittelschlüssel 4.0 (Max Rubner-Institut, 2025, CC BY 4.0).
  Solo macros y sodio.
- CASERAS: comidas de acá que no están en ninguna tabla. Se calculan con una
  receta común: lo que suman los ingredientes, repartido en lo que pesa ya
  cocido. No descuentan las vitaminas que se pierden al cocinar.

Los valores de TACO y BLS que se usan están en tool/otras_tablas.json.
"""

# id|nombre|género|grupo|forma|unidad|fila de TACO|medidas en g
_TACO = '''
acai-pulpa|Açaí (pulpa)|m|fruta|acai|g|168|unidad=100
acai-guarana|Açaí con guaraná|m|dulce||g|167|bocha=60,vaso=200,inicial=vaso
caju|Cajú (fruta)|m|fruta|caju|g|186|unidad=90,chico=80
cupuacu|Cupuaçu|m|fruta||g|192|taza=180
jabuticaba|Jabuticaba|f|fruta|jabuticaba|g|203|unidad=5,taza=150,inicial=taza
caja-pulpa|Cajá (pulpa)|m|fruta||g|185|unidad=100
umbu|Umbú|m|fruta||g|254|unidad=15
fruta-pan|Fruta de pan|f|fruta|fruta-pan|g|196|taza=220
atemoya|Atemoya|f|fruta|atemoya|g|174|unidad=190
pequi|Pequi|m|fruta|pequi|g|241|unidad=10
chontaduro|Chontaduro cocido (pupuña)|m|cocido||g|596|unidad=30
pinon-araucaria|Piñones de araucaria cocidos|mp|cocido||g|595|unidad=7,punado=50,inicial=punado
dulce-guayaba|Dulce de guayaba (goiabada)|m|dulce||g|199|rodaja=40
dulce-membrillo|Dulce de membrillo|m|dulce||g|506|rodaja=40
dulce-zapallo|Dulce de zapallo|m|dulce||g|500|cucharada=20
rapadura|Rapadura|f|endulzante|rapadura|g|510|cubo=55
pacoca|Paçoca de maní|f|dulce||g|579|unidad=20
cocada|Cocada|f|dulce||g|499|unidad=70
quindim|Quindim|m|dulce||g|509|unidad=35
dulce-banana|Dulce de banana en barra|m|dulce||g|176|barra=30
curau|Crema dulce de choclo (curau)|f|dulce||g|29|taza=240
mazamorra-leche|Mazamorra con leche|f|dulce||g|20|taza=240
pamonha|Pamonha de choclo|f|plato-listo||g|47|unidad=160
torta-chocolate|Torta de chocolate|f|galletita-dulce||g|16|porcion=60
torta-coco|Torta de coco|f|galletita-dulce||g|17|porcion=60
torta-maiz|Torta dulce de maíz|f|galletita-dulce||g|18|porcion=60
torta-mandioca|Torta dulce de mandioca|f|galletita-dulce||g|15|porcion=80
harina-lacteada|Harina lacteada|f|crocante|lacteada|g|36|cucharada=10
farina|Fariña (harina de mandioca)|f|harina|farina|g|121|cucharada=16,taza=150
farina-tostada|Fariña tostada|f|harina|farina|g|122|cucharada=16,taza=150
farofa|Farofa|f|plato-listo||g|131|cucharada=15
mandioca-cocida|Mandioca hervida|f|cocido||g|129|porcion=100,cucharada=30
mandioca-frita|Mandioca frita|f|plato-listo||g|132|porcion=80
biscoito-polvilho|Rosquitas de almidón (polvilho)|fp|snack||g|99|unidad=3,punado=20,inicial=punado
tapioca-manteca|Tapioca con manteca|f|plato-listo||g|551|unidad=50
cuscuz-maiz|Cuscuz de maíz|m|cocido||g|533|porcion=135
jilo|Jiló|m|verdura-acompanamiento|jilo|g|127|unidad=40
maxixe|Pepinillo criollo (maxixe)|m|verdura-acompanamiento|jilo|g|134|unidad=25
taioba|Taioba|f|hoja-verde|taioba|g|156|hoja=30
yuyo-colorado|Hojas de amaranto (yuyo colorado)|fp|hoja-verde|taioba|g|104|taza=28
arracacha|Arracacha (mandioquinha)|f|tuberculo|arracacha|g|87|unidad=120
arracacha-cocida|Arracacha hervida|f|cocido||g|86|porcion=100
surubi|Surubí|m|proteina-principal|pescado-rio|g|312|filet=150
surubi-cocido|Surubí a la plancha|m|cocido||g|313|filet=120
sabalo|Sábalo|m|proteina-principal|pescado-rio|g|288|filet=150
sabalo-cocido|Sábalo asado|m|cocido||g|289|filet=120
mojarra|Mojarra|f|proteina-principal|pescado-chico|g|298|unidad=20
sardina-fresca|Sardina fresca|f|proteina-principal|pescado-chico|g|321|unidad=40
sardina-cocida|Sardina asada|f|cocido||g|318|unidad=30
cornalitos-fritos|Cornalitos fritos|mp|plato-listo||g|300|porcion=100
merluza-frita|Merluza frita|f|plato-listo||g|303|filet=100
giba|Giba de cebú (cupim)|f|proteina-principal|giba|g|354|
giba-cocida|Giba de cebú asada|f|cocido||g|353|porcion=100
muslo-pollo-piel|Muslo de pollo con piel|m|proteina-principal||g|412|unidad=140
pechuga-pollo-piel|Pechuga de pollo con piel|f|proteina-principal|pechuga-piel|g|407|unidad=290
pollo-asado|Pollo al horno sin piel|m|cocido||g|403|porcion=120
chorizo-pollo|Chorizo de pollo|m|fiambre||g|418|unidad=80
chorizo-pollo-cocido|Chorizo de pollo a la plancha|m|cocido||g|420|unidad=60
chorizo-cerdo-cocido|Chorizo de cerdo a la plancha|m|cocido||g|423|unidad=60
charque-cocido|Charque cocido|m|cocido||g|384|porcion=80
asado-cocido|Asado de tira a la parrilla|m|cocido||g|347|porcion=120
picana-cocida|Picaña a la plancha|f|cocido||g|381|bife=100
nalga-cocida|Nalga cocida|f|cocido||g|351|bife=100
peceto-cocido|Peceto cocido|m|cocido||g|363|rodaja=30
falda-cocida|Falda cocida|f|cocido||g|361|porcion=100
paleta-cocida-vacuna|Paleta vacuna cocida|f|cocido||g|374|porcion=100
osobuco-cocido|Osobuco cocido sin grasa|m|cocido||g|371|porcion=120
lengua-cocida|Lengua cocida|f|cocido||g|365|rodaja=25
mondongo-cocido|Mondongo hervido|m|cocido||g|332|porcion=120
corazones-pollo-cocidos|Corazones de pollo a la plancha|mp|cocido||g|395|unidad=7,porcion=70,inicial=porcion
pierna-cerdo-asada|Pierna de cerdo al horno|f|cocido||g|435|porcion=100
costilla-cerdo-asada|Costillar de cerdo asado|m|cocido||g|430|porcion=120
hamburguesa-cocida|Medallón de carne a la plancha|m|cocido||g|417|unidad=80
albondigas-fritas|Albóndigas de carne fritas|fp|plato-listo||g|331|unidad=30
porotos-carioca-cocidos|Porotos carioca cocidos|mp|cocido||g|561|cucharada=17,taza=180
porotos-caupi-cocidos|Porotos caupí cocidos|mp|cocido||g|563|cucharada=17,taza=170
queso-minas|Queso minas fresco|m|queso|minas|g|461|rebanada=45
queso-minas-curado|Queso minas semicurado|m|queso|minas|g|462|rebanada=30
requeijao|Requeijão cremoso|m|queso|untable-cremoso|g|468|cucharada=30,cucharadita=7.5
petit-suisse|Petit suisse de frutilla|m|yogur|petit|g|466|pote=45
bebida-lactea|Bebida láctea de durazno|f|bebida||ml|446|
leche-fermentada|Leche fermentada (tipo Yakult)|f|bebida||ml|460|unidad=80,vaso=200
mate-cocido|Mate cocido o cebado|m|bebida||ml|476|taza=240,vaso=200
jugo-cana|Jugo de caña de azúcar|m|bebida||ml|473|
bebida-guarana|Refresco de guaraná|m|bebida||ml|481|lata=350,vaso=200
cachaca|Cachaza|f|bebida||ml|472|medida=45
jugo-caju|Jugo de cajú concentrado|m|bebida||ml|188|
capuchino-polvo|Capuchino en polvo|m|dulce||g|512|cucharada=14,cucharadita=7
noquis-papa|Ñoquis de papa cocidos|mp|cocido||g|136|taza=150,porcion=200,inicial=porcion
coxinha|Coxinha de pollo|f|plato-listo||g|386|unidad=50
croqueta-carne|Croquetas de carne|fp|plato-listo||g|388|unidad=30
empada-pollo|Tartaleta de pollo (empada)|f|plato-listo||g|389|unidad=55
kibe-frito|Kibe frito|m|plato-listo||g|442|unidad=50
kibe-horno|Kibe al horno|m|plato-listo||g|440|porcion=100
pastel-carne-frito|Pastel frito de carne|m|plato-listo||g|56|unidad=32
pastel-queso-frito|Pastel frito de queso|m|plato-listo||g|58|unidad=32
acaraje|Acarajé|m|plato-listo||g|525|unidad=100
arroz-carrero|Arroz a la carrero|m|plato-listo||g|526|porcion=250
baiao-de-dois|Baião de dois (arroz con porotos)|m|plato-listo||g|527|porcion=250
bife-caballo|Bife a caballo|m|plato-listo||g|529|porcion=180
croquetas-arroz|Croquetas de arroz fritas|fp|plato-listo||g|530|unidad=30
camarones-bahiana|Camarones a la bahiana|mp|plato-listo||g|531|porcion=200
ninos-envueltos|Niños envueltos en repollo|mp|plato-listo||g|532|unidad=75
cuscuz-paulista|Cuscuz paulista|m|plato-listo||g|534|porcion=135
guiso-mondongo|Guiso de mondongo|m|plato-listo||g|536|porcion=250
estrogonof-carne|Estrogonof de carne|m|plato-listo||g|537|porcion=200
estrogonof-pollo|Estrogonof de pollo|m|plato-listo||g|538|porcion=200
porotos-tropeiro|Porotos tropeiro con fariña|mp|plato-listo||g|539|porcion=200
feijoada|Feijoada|f|plato-listo||g|540|porcion=250
fideos-bolonesa|Fideos con boloñesa|mp|plato-listo||g|542|porcion=250
pure-zapallo|Puré de zapallo (quibebe)|m|plato-listo||g|544|porcion=150
ensalada-rusa|Ensalada rusa|f|plato-listo||g|545|porcion=150
salpicon-pollo|Salpicón de pollo|m|plato-listo||g|547|porcion=150
tabule|Tabule|m|plato-listo||g|549|porcion=150
vaca-atolada|Guiso de costilla con mandioca|m|plato-listo||g|553|porcion=250
vatapa|Vatapá|m|plato-listo||g|554|porcion=150
yakisoba|Yakisoba|m|plato-listo||g|556|porcion=250
'''

# Como _TACO, con el código de BLS.
_BLS = '''
bebida-avena|Bebida de avena sin azúcar|f|leche|bebida-avena|ml|C660000|
skyr|Skyr natural|m|yogur|skyr|g|M710100|pote=150,cucharada=15
levadura-nutricional|Levadura nutricional en copos|f|condimento||g|K762400|cucharada=5,cucharadita=2
seitan-cocido|Seitán cocido|m|cocido||g|C558000|porcion=100
'''

# id|nombre|género|grupo|unidad|ingredientes en g (o ml)|cuánto pesa ya hecho|medidas
_CASERAS = '''
milanesa-carne|Milanesa de carne frita|f|plato-listo|g|nalga 600, huevos 100, pan-rallado 150, aceite-girasol 75, sal 4|800|unidad=130
milanesa-carne-horno|Milanesa de carne al horno|f|plato-listo|g|nalga 600, huevos 100, pan-rallado 150, aceite-girasol 20, sal 4|720|unidad=120
milanesa-pollo|Milanesa de pollo frita|f|plato-listo|g|pechuga-pollo 600, huevos 100, pan-rallado 150, aceite-girasol 75, sal 4|800|unidad=130
milanesa-pollo-horno|Milanesa de pollo al horno|f|plato-listo|g|pechuga-pollo 600, huevos 100, pan-rallado 150, aceite-girasol 20, sal 4|720|unidad=120
milanesa-napolitana|Milanesa napolitana|f|plato-listo|g|nalga 600, huevos 100, pan-rallado 150, aceite-girasol 75, sal 4, jamon-cocido 120, muzzarella 200, salsa-tomate 200|1250|unidad=210
milanesa-soja|Milanesa de soja al horno|f|plato-listo|g|soja-texturizada 200, huevos 100, harina-trigo 80, pan-rallado 120, aceite-girasol 30, sal 5, agua 400|800|unidad=80
faina|Fainá|m|plato-listo|g|harina-garbanzo 250, agua 750, aceite-girasol 60, sal 8|850|porcion=80
torta-frita|Torta frita|f|plato-listo|g|harina-trigo 500, grasa-vacuna 50, agua 250, sal 10, aceite-girasol 90|820|unidad=80
choripan|Choripán|m|plato-listo|g|chorizo-fresco 113, pan-frances 80|165|unidad=165
chivito|Chivito al pan|m|plato-listo|g|lomo-vacuno 130, pan-hamburguesa 80, jamon-cocido 25, muzzarella 40, panceta 15, huevos 50, lechuga 20, tomate 50, mayonesa 20, aceite-girasol 5|385|unidad=385
pancho-muzzarella|Pancho con muzzarella|m|plato-listo|g|frankfurter 50, pan-pancho 50, muzzarella 40, mostaza 5|142|unidad=142
empanada-jamon-queso|Empanada de jamón y queso|f|plato-listo|g|harina-trigo 300, grasa-vacuna 60, agua 130, sal 6, jamon-cocido 200, muzzarella 300, huevos 50|920|unidad=77
empanada-pollo|Empanada de pollo|f|plato-listo|g|harina-trigo 300, grasa-vacuna 60, agua 130, sal 8, pechuga-pollo 400, cebolla 250, morron-rojo 100, huevos 50, aceite-girasol 20|1000|unidad=83
empanada-verdura|Empanada de acelga y queso|f|plato-listo|g|harina-trigo 300, grasa-vacuna 60, agua 130, sal 8, acelga 500, cebolla 150, muzzarella 100, huevos 100, aceite-girasol 20|1000|unidad=83
empanada-humita|Empanada de choclo|f|plato-listo|g|harina-trigo 300, grasa-vacuna 60, agua 130, sal 8, choclo 400, cebolla 100, leche-entera 250, maicena 20, muzzarella 100|1100|unidad=90
tortilla-papa|Tortilla de papas|f|plato-listo|g|papa 700, huevos 300, cebolla 150, aceite-girasol 60, sal 6|980|porcion=165
revuelto-gramajo|Revuelto gramajo|m|plato-listo|g|papa 400, huevos 250, jamon-cocido 120, arvejas-lata 80, cebolla 80, aceite-girasol 60, sal 3|780|porcion=200
polenta-tuco|Polenta con tuco|f|plato-listo|g|polenta 200, agua 1000, salsa-tomate 300, carne-picada-comun 250, cebolla 100, queso-parmesano 40, aceite-girasol 15, sal 6|1650|porcion=300
guiso-lentejas-chorizo|Guiso de lentejas con chorizo|m|plato-listo|g|lentejas 300, chorizo-fresco 150, papa 300, zanahoria 150, cebolla 150, morron-rojo 80, tomate-lata 300, aceite-girasol 15, sal 6, agua 1000|2100|porcion=300
arroz-con-pollo|Arroz con pollo|m|plato-listo|g|arroz-blanco 300, muslo-pollo 600, cebolla 150, morron-rojo 100, zanahoria 100, arvejas-lata 100, salsa-tomate 200, aceite-girasol 25, sal 7, agua 600|1900|porcion=300
puchero|Puchero de carne y verduras|m|plato-listo|g|osobuco 600, papa 500, zapallo 400, zanahoria 200, choclo 250, repollo 250, boniato 250, sal 8|2250|porcion=350
humita|Humita|f|plato-listo|g|choclo 600, zapallo 150, cebolla 150, leche-entera 150, muzzarella 100, aceite-girasol 20, sal 4|1080|porcion=250
locro|Locro|m|plato-listo|g|mote-lata 500, porotos-alubia 100, zapallo 500, carne-picada-comun 100, chorizo-fresco 100, panceta 50, osobuco 200, cebolla 100, sal 5, agua 700|2000|porcion=350
pascualina|Pascualina|f|plato-listo|g|harina-trigo 300, aceite-girasol 50, agua 130, acelga 800, cebolla 150, ricota-entera 200, huevos 300, queso-parmesano 40, sal 8|1550|porcion=195
tarta-jamon-queso|Tarta de jamón y queso|f|plato-listo|g|harina-trigo 200, manteca 70, agua 80, jamon-cocido 200, muzzarella 250, huevos 150, leche-entera 100, sal 3|920|porcion=115
tarta-zapallitos-queso|Tarta de zapallitos|f|plato-listo|g|harina-trigo 200, aceite-girasol 50, agua 80, zapallito 700, cebolla 200, huevos 150, muzzarella 100, sal 6|1250|porcion=155
pastel-carne|Pastel de carne con puré|m|plato-listo|g|carne-picada-comun 500, papa 900, cebolla 200, morron-rojo 80, huevos 100, leche-entera 100, manteca 20, aceite-girasol 15, sal 8|1700|porcion=280
canelones-verdura|Canelones de verdura y ricota|mp|plato-listo|g|harina-trigo 120, huevos 100, leche-entera 650, acelga 500, ricota-entera 250, manteca 40, maicena 30, salsa-tomate 300, queso-parmesano 40, sal 6|1750|unidad=145
noquis-tuco|Ñoquis con tuco|mp|plato-listo|g|papa 800, harina-trigo 250, huevos 50, salsa-tomate 400, carne-picada-comun 200, cebolla 100, aceite-girasol 15, sal 8|1750|porcion=350
sorrentinos|Sorrentinos de jamón y queso cocidos|mp|cocido|g|harina-trigo 300, huevos 150, jamon-cocido 150, muzzarella 200, ricota-entera 200, sal 3|1300|unidad=30,porcion=240,inicial=porcion
pizza-casera|Pizza casera de muzzarella|f|plato-listo|g|harina-trigo 500, agua 300, aceite-girasol 25, levadura-seca 7, sal 10, salsa-tomate 250, muzzarella 400|1320|porcion=165
fugazzeta|Fugazzeta|f|plato-listo|g|harina-trigo 500, agua 300, aceite-girasol 40, levadura-seca 7, sal 10, cebolla 500, muzzarella 500|1600|porcion=200
sandwich-miga|Sándwich de miga de jamón y queso|m|plato-listo|g|pan-blanco 35, jamon-cocido 15, queso-dambo 15, manteca 5|70|unidad=70
sandwich-caliente|Sándwich caliente de jamón y queso|m|plato-listo|g|pan-blanco 60, jamon-cocido 30, queso-dambo 40, manteca 5|125|unidad=125
sandwich-milanesa|Sándwich de milanesa completo|m|plato-listo|g|nalga 100, huevos 17, pan-rallado 25, aceite-girasol 13, pan-frances 100, lechuga 20, tomate 50, mayonesa 20, sal 1|325|unidad=325
ensalada-mixta|Ensalada de lechuga y tomate|f|plato-listo|g|lechuga 150, tomate 200, cebolla 40, aceite-girasol 15, vinagre-vino 8, sal 2|415|porcion=140
ensalada-zanahoria-huevo|Ensalada de zanahoria y huevo|f|plato-listo|g|zanahoria 300, huevos 150, aceite-girasol 15, jugo-limon 15, sal 2|480|porcion=160
ensalada-cesar|Ensalada César con pollo|f|plato-listo|g|lechuga 250, pechuga-pollo 300, crutones 60, queso-parmesano 40, aderezo-cesar 80, sal 2|655|porcion=250
ensalada-tomate-muzzarella|Ensalada caprese|f|plato-listo|g|tomate 400, muzzarella 200, aceite-oliva 20, albahaca 10, sal 2|630|porcion=160
huevos-rellenos|Huevos rellenos|mp|plato-listo|g|huevos 300, atun-al-agua 80, mayonesa 60, sal 1|435|unidad=36
bunuelos-acelga|Buñuelos de acelga fritos|mp|plato-listo|g|acelga 400, harina-leudante 150, huevos 100, leche-entera 80, aceite-girasol 80, sal 4|700|unidad=35
vitel-tone|Vitel toné|m|plato-listo|g|peceto 1000, atun-al-agua 170, mayonesa 250, crema-leche 100, anchoas 30, alcaparras 20, sal 4|1300|porcion=160
matambre-relleno|Matambre relleno|m|plato-listo|g|falda 1000, huevos 200, zanahoria 200, morron-rojo 100, espinaca 80, gelatina-sin-sabor 10, sal 10|1200|rodaja=60
pure-mixto|Puré mixto de papa y zapallo|m|plato-listo|g|papa 500, zapallo 500, leche-entera 80, manteca 25, sal 4|1080|porcion=200
salsa-blanca|Salsa blanca|f|plato-listo|g|leche-entera 500, manteca 40, harina-trigo 40, sal 3, nuez-moscada 0.5|540|cucharada=17,taza=250
tuco-carne|Tuco con carne|m|plato-listo|g|carne-picada-comun 400, tomate-lata 600, cebolla 200, morron-rojo 80, zanahoria 100, aceite-girasol 25, sal 6|1150|taza=250,cucharada=17
chimichurri|Chimichurri|m|condimento|g|aceite-girasol 130, vinagre-vino 80, agua 60, perejil 40, ajo 20, oregano 8, aji-molido 6, sal 8|340|cucharada=15,cucharadita=5
salsa-criolla|Salsa criolla|f|condimento|g|tomate 200, cebolla 150, morron-rojo 100, morron-verde 50, aceite-girasol 60, vinagre-vino 50, sal 5|600|cucharada=16
pasta-frola|Pasta frola de membrillo|f|galletita-dulce|g|harina-leudante 350, manteca 150, azucar 120, huevos 100, dulce-membrillo 500|1100|porcion=110
alfajor-maicena|Alfajor de maicena|m|galletita-dulce|g|maicena 300, harina-trigo 200, manteca 200, azucar 150, yemas 55, polvo-hornear 10, dulce-leche 500, coco-rallado 50|1330|unidad=45
alfajor-chocolate|Alfajor de chocolate con dulce de leche|m|galletita-dulce|g|harina-trigo 250, manteca 100, azucar 100, huevos 50, cacao-amargo 25, dulce-leche 400, chocolate-semiamargo 250|1080|unidad=55
panqueque-dulce-leche|Panqueque con dulce de leche|m|dulce|g|harina-trigo 125, huevos 100, leche-entera 250, manteca 15, dulce-leche 300|700|unidad=70
budin-pan|Budín de pan|m|dulce|g|pan-frances 300, leche-entera 1000, huevos 200, azucar 250, pasas-uva 50|1550|porcion=150
arroz-con-leche-casero|Arroz con leche casero|m|dulce|g|arroz-blanco 200, leche-entera 1500, azucar 120, canela 2|1400|taza=240,porcion=180,inicial=porcion
isla-flotante|Isla flotante|f|dulce|g|claras 250, azucar 300, yemas 80, leche-entera 300|800|porcion=100
ensalada-frutas|Ensalada de frutas|f|dulce|g|manzana 300, banana 200, naranja 300, durazno 200, frutillas 150, jugo-naranja 200, azucar 30|1350|taza=220
postre-chaja|Chajá|m|dulce|g|bizcochuelo 300, crema-batida 300, durazno-lata 300, dulce-leche 150, claras 60, azucar 120|1200|porcion=120
torta-ricota|Torta de ricota|f|galletita-dulce|g|harina-leudante 300, manteca 120, azucar 270, huevos 200, ricota-entera 600, ralladura-limon 5|1380|porcion=140
bizcochos-grasa|Bizcochos salados de grasa|mp|pan|g|harina-trigo 500, grasa-vacuna 200, agua 250, sal 14, levadura-seca 8|830|unidad=30
pan-casero|Pan casero con grasa|m|pan|g|harina-trigo 1000, agua 550, grasa-vacuna 70, sal 20, levadura-seca 10|1480|rebanada=40
scon-queso|Scones de queso|mp|pan|g|harina-leudante 400, manteca 100, queso-dambo 150, huevos 50, leche-entera 150, sal 5|760|unidad=45
cafe-con-leche|Café con leche entera|m|bebida|ml|cafe 120, leche-entera 120|240|taza=240,vaso=200
cafe-con-leche-descremada|Café con leche descremada|m|bebida|ml|cafe 120, leche-descremada 120|240|taza=240,vaso=200
cafe-cortado|Café cortado|m|bebida|ml|cafe-expreso 45, leche-entera 25|70|pocillo=70
capuchino|Capuchino con leche entera|m|bebida|ml|cafe-expreso 40, leche-entera 150|190|taza=190
submarino|Submarino (leche con chocolate)|m|bebida|ml|leche-entera 220, chocolate-semiamargo 25|235|taza=235
te-con-leche|Té con leche|m|bebida|ml|te-negro 180, leche-entera 60|240|taza=240
limonada|Limonada con azúcar|f|bebida|ml|jugo-limon 60, agua 400, azucar 40|480|vaso=200
licuado-banana|Licuado de banana con leche|m|bebida|ml|banana 120, leche-entera 200, azucar 10|320|vaso=200
licuado-frutilla|Licuado de frutillas con leche|m|bebida|ml|frutillas 150, leche-entera 200, azucar 10|350|vaso=200
clerico|Clericó|m|bebida|ml|vino-blanco 750, jugo-naranja 200, manzana 150, durazno 150, banana 100, azucar 60|1350|vaso=200
'''


def _filas(texto):
    return [linea.split('|') for linea in texto.strip().split('\n')]


def _medidas(texto):
    m = dict(p.split('=') for p in texto.split(',') if p)
    return {k: v if k == 'inicial' else float(v) for k, v in m.items()}


# id, nombre, género, grupo, forma, unidad, fila en la tabla
TABLAS = [
    (id_, nombre, genero, grupo, forma or None, unidad, f'{tabla} {fila}')
    for tabla, texto in (('TACO', _TACO), ('BLS', _BLS))
    for id_, nombre, genero, grupo, forma, unidad, fila, _ in _filas(texto)
]

# id, nombre, género, grupo, unidad, {ingrediente: g o ml}, peso ya hecho
CASERAS = [
    (id_, nombre, genero, grupo, unidad,
     {i: float(c) for i, c in (par.split() for par in ingredientes.split(', '))}, float(rinde))
    for id_, nombre, genero, grupo, unidad, ingredientes, rinde, _ in _filas(_CASERAS)
]

MEDIDAS = {f[0]: _medidas(f[-1]) for t in (_TACO, _BLS, _CASERAS) for f in _filas(t)}
