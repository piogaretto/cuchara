# Lo que necesita cada persona

En **Perfil → Lo que necesitás** se elige entre las de `lib/models/necesidad.dart`.
Hay dos tipos.

## Las que evitan alimentos

Dieta, alergias e intolerancias, y el embarazo. Cada alimento dice qué lleva en
`assets/contiene.json` (lo arma `tool/generar_contiene.py`; ante la duda, lo
lleva). Lo prohibido se cambia solo si el plato sigue siendo el mismo (leche,
yogur, queso, pan, fideos). La carne de un guiso o la harina de una masa no se
cambian: la receta no se ofrece. La avena cuenta como gluten, como en el código
alimentario argentino ([ANMAT](https://argentina.gob.ar/sites/default/files/celiaquia_-_guia_rapida_para_consumidores.pdf)).

## Las que ordenan

No prohíben nada: suman al puntaje de cada receta (`lib/logic/necesidades.dart`)
y algunas mueven una meta de Mi día.

| Necesidad | Qué mira | Meta |
|---|---|---|
| Presión alta | Sodio | 1500 mg, el ideal de la [AHA](https://newsroom.heart.org/facts/blood-pressure-life-s-essential-8-health-factor) |
| Colesterol alto | Grasa saturada | Menos del 6 % de las kcal (AHA) |
| Diabetes o prediabetes | Hasta 10 g de carbohidratos por gramo de fibra, poca azúcar agregada | |
| Hierro, huesos, tránsito | Hierro, calcio, fibra (14 g cada 1000 kcal) | Vegetarianos: hierro × 1,8 (DRI) |
| Embarazo y lactancia | Folato, hierro y calcio | [DRI de la etapa](https://pressbooks.pub/consumernutrition/back-matter/appendix-2-dietary-reference-intake-tables/); +340, +452 y +330 kcal; no se baja de peso |
| Me lleno rápido, me quedo con hambre | kcal por gramo ya cocido | |
| Poco tiempo | Minutos | |

La sal «a gusto» de los pasos no se cuenta: el sodio es el de los ingredientes.

## Bajar o subir

El ritmo (tranquilo, normal, rápido) va de −10 a −25 % bajando y de +6 a +20 %
subiendo. El [NHS](https://www.nhs.uk/live-well/healthy-weight/managing-your-weight/healthy-ways-to-gain-weight/)
recomienda sumar de 300 a 500 kcal por día, de a poco. Con un IMC menor a 18,5
el perfil avisa que no conviene bajar.

La meta de un día sin entrenar no baja de 1200 kcal en mujeres y 1500 en
hombres, lo mínimo que indica la guía
[AHA/ACC/TOS 2013](https://pmc.ncbi.nlm.nih.gov/articles/PMC5819889/table/T4).
Si alguien gasta menos que eso, su meta es lo que gasta. Lo entrenado se suma
aparte.

## Antes de los 18

- No se puede elegir «Bajar»: la
  [Canadian Paediatric Society](https://cps.ca/en/documents/position/dieting-in-adolescence)
  desaconseja restringir la comida en la adolescencia. Quien lo tenía elegido
  pasa a mantener, con un aviso en Para vos.
- El gasto sale de las
  [DRI de energía 2023](https://www.canada.ca/en/health-canada/services/food-nutrition/healthy-eating/dietary-reference-intakes/tables/equations-estimate-energy-requirement.html)
  para 14 a 18 años, poco activos. Mifflin-St Jeor es de adultos y da entre
  400 y 700 kcal menos.
- La balanza no corrige la meta: crecer también suma peso.

## El gasto real

`lib/logic/gasto_real.dart`: en las últimas tres semanas, las kcal comidas en
promedio menos 7700 kcal por cada kilo que se subió (o más, por cada uno que se
bajó). Hacen falta 12 días completos y 6 pesadas en dos semanas o más.

- Un día es dudoso si le falta desayuno, almuerzo o cena, o si no llega a la
  mitad de la meta. Se pregunta «¿Anotaste todo?» y sin respuesta no cuenta.
- Cada entrada del diario guarda sus kcal al anotarla (`EntradaDia.kcal`). Los
  días de antes de eso no cuentan.
- Si da menos que el gasto en reposo o más de 2,5 veces, no se usa.
- Con el gasto real, la meta es el gasto más o menos lo del ritmo buscado. Sin
  él, se corrige solo con la balanza. En los dos casos, hasta 200 kcal por
  semana y 500 en total, con un aviso en Para vos.
