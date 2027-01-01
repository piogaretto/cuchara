# Qué hace buena a una receta de Cuchara

La vara con la que se escriben las recetas nuevas. `test/calidad_recetas_test.dart`
la controla para las recetas de su lista: una receta nueva se suma ahí.

## La vara (por porción)

| Criterio | Mínimo | Por qué |
|---|---|---|
| Proteína | ≥ 20 % de las kcal (5 g cada 100 kcal) | Saciedad y músculo; ~20–25 g por comida principal alcanza para estimular la síntesis muscular (Moore, Witard; revisión en PMC11251220). |
| Fibra | ≥ 14 g cada 1000 kcal | Referencia de la DRI (IOM). La GBD pone el óptimo en ~24 g/día. |
| Grasa saturada | < 10 % de las kcal | Recomendación de OMS y de las guías dietarias. |
| Almuerzo y cena | ≥ 150 g de verdura | La GBD ubica el óptimo en ~360 g/día de verdura; dos comidas la cubren. |
| Almuerzo y cena | Pescado, ≥ 25 g de grano integral o ≥ 40 g de legumbre seca | Los tres huecos con más peso en la carga de enfermedad (ver abajo). |

La sal no se cuenta porque va «a gusto»: los pasos no la cuantifican y se
recomienda poca (la sal es el riesgo dietario n.° 1 de la GBD).

## De dónde sale

- **GBD 2017 Diet Collaborators, Lancet 2019** ([PMC6899507](https://pmc.ncbi.nlm.nih.gov/articles/PMC6899507)):
  los riesgos dietarios que más muertes explican son mucha sal, pocos granos
  integrales y poca fruta; después, pocas verduras, pocos frutos secos y poco
  omega‑3 de pescado. Óptimos por día: integrales 125 g, legumbres 60 g,
  frutos secos 21 g, verdura 360 g, fruta 250 g, EPA+DHA 250 mg.
- **Guía alimentaria para la población uruguaya (MSP, 2016)**
  ([resumen FAO](https://www.fao.org/nutrition/education/dietary-guidelines/regions/uruguay/en/)):
  verdura y fruta en todas las comidas, pescado al menos una vez por semana,
  cocinar con aceite, poca sal y azúcar, comida casera.
- **Densidad energética** (Rolls, [PMC4182946](https://pmc.ncbi.nlm.nih.gov/articles/PMC4182946)):
  platos con mucha agua y verdura (sopas, guisos) llenan con menos kcal; una
  sopa antes de comer bajó ~20 % lo que se comió después.
- **NRF9.3** (Drewnowski, [PubMed 20368382](https://pubmed.ncbi.nlm.nih.gov/20368382/)):
  puntaje de densidad de nutrientes (9 a favor, 3 a limitar) que usamos para
  comparar recetas entre sí.

## Lo que mostró medir las 177 recetas (2026-12-18)

- Solo 5 tenían pescado.
- Solo 17 de 104 almuerzos y cenas tenían algún grano integral.
- 28 de 104 tenían al menos 40 g de legumbre.
- 22 de 177 tenían frutos secos o semillas.
- Los desayunos casi nunca traían verdura.

Las primeras 10 recetas de `test/calidad_recetas_test.dart` apuntan a esos huecos; las 15
siguientes (2026-12-18) priorizan además el precio: lentejas, porotos, soja, arroz y
fideos integrales, repollo, zanahoria y acelga.

`económica` en recetas nuevas: costo cada 1000 kcal ≤ el percentil 75 de las recetas
que ya la tenían (~$ 123 en Uruguay). Las
que tienen pescado cuestan más que la mediana ($ 120–150 la porción contra
~$ 48): con presupuesto bajo, la app cambia el pescado por soja con la misma
proteína, como en el resto de las recetas.

Las 55 de 2026-12-22 cubren lo que casi no había: carne vacuna y de cerdo magra con
legumbre o grano integral, mondongo, sardinas, caballa, pescadilla, tilapia, pejerrey y
mejillones, platos de Argentina y Brasil (carbonada, locro, feijoada, moqueca) y más
desayunos y colaciones. Para eso, la vara cuenta también como grano integral el burgol,
la cebada integral y el pan pita integral, y como pescado los nuevos.

Las 80 de 2026-12-29 (de 297 a 377) suman granos y verduras que ninguna receta usaba:
mijo, trigo sarraceno, cuscús, porotos caupí, hinojo, repollitos de Bruselas, okra,
corvina, camarones, hígado, ananá, melón, ciruela y maracuyá. `nutritiva` va solo en las
que cubren al menos el 90 % de su parte de vitaminas y minerales (el test pide 85 %).

Las 40 de 2026-12-29 (417 en total) son dulces: 15 desayunos y 25 meriendas y postres,
endulzados con fruta, dátiles o poca miel; la proteína de soja y la harina integral las
llevan a la vara.

Las 48 también de 2026-12-29 (465 en total) son platos típicos de Uruguay, Argentina y
Brasil. Las etiquetas `típica de Uruguay`, `típica de Argentina` y `típica de Brasil`
van en ellas y en las típicas que ya estaban; un plato rioplatense lleva las dos primeras.
El trigo en grano cuenta como integral.

Las 43 de 2026-12-30 (508 en total) son fáciles: de 2 a 4 ingredientes, contando el aceite
y sin contar agua, sal, limón y condimentos. 30 son almuerzos y cenas, que casi no había
con tan pocos. Para llegar a la vara usan legumbres en lata, verdura congelada y pescado en
lata; por eso 120 g de legumbre ya cocida cuentan como 40 g de seca. La etiqueta
`pocos ingredientes` va en toda receta con cuatro o menos y el test lo controla. Otras 70 del mismo tipo el mismo
día (47 almuerzos y cenas, 11 desayunos, 12 snacks) llevan el total a 578.

Las 50 de 2026-12-30 (628 en total) son para presupuestos bajos: 14 almuerzos, 14 cenas,
12 desayunos, 5 meriendas y 5 snacks. Con $ 4.000 al mes para una persona, solo 38 de las 578
anteriores entraban sin cambiar ingredientes, y 4 eran desayunos. Estas entran todas, a 1800 y a
2200 kcal por día, y además pasan la vara; `test/presupuesto_test.dart` lo controla. Usan
legumbres secas, hígado, cerdo y pollo en porciones de 55 a 75 g, masas integrales caseras,
repollo, zanahoria y acelga.

Las 40 de 2027-01-01 (668 en total) son un polvo de proteína casero de soja texturizada y
cacao (pedido de j), 11 meriendas, 7 desayunos, 11 almuerzos y 10 cenas. El polvo se hace con
la texturizada porque ya viene cocida: los porotos crudos molidos conservan inhibidores de
tripsina. Las recetas que lo aprovechan llevan `proteina-soja-50`, que tiene los mismos
nutrientes que la soja texturizada.

`sin gluten` no va si los pasos piden salsa de soja, que casi siempre lleva trigo.
