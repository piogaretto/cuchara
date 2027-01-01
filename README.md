# Cuchara

![Cuchara](marca/cuchara-claro.png)

App Flutter (Android primero) de recetas saludables que se adaptan al objetivo
calórico de cada persona.

## Cómo correrla

```bash
flutter pub get
flutter run        # con un celular Android o un emulador conectado
flutter test
```

Sin configurar nada, la app anda solo con las recetas oficiales. Para la
comunidad (cuentas, recetas de usuarios, estrellas, guardadas, moderación) hay
que crear el proyecto gratis de Supabase: ver [supabase/README.md](supabase/README.md).

Hecha con Flutter 3.50 (Dart 3.14). Usa `material_ui`, el paquete que
reemplaza a `package:flutter/material.dart` desde Flutter 3.47.

## Cómo funciona el ajuste

1. **Meta diaria** = (gasto diario + gasto extra) × factor del objetivo
   (bajar ×0,80 · mantener ×1,00 · subir ×1,12).
   Ej.: 2000 + 500 = 2500, bajando de peso → 2000 kcal.
   En un día sin entrenar no baja de 1200 kcal (mujeres) o 1500 (hombres), o
   de lo que se gasta si es menos. Ver [docs/necesidades.md](docs/necesidades.md).
   El gasto diario se calcula con el cuerpo (Mifflin-St Jeor × 1,2) si no se
   escribe. El gasto extra es, en este orden: lo entrenado hoy según Health
   Connect, el número que puso la persona, o una estimación por la actividad
   elegida (`Perfil.gastoPorActividad`). Vale uno solo: nunca se suman.
2. **Meta por comida**: desayuno 25 %, almuerzo 35 %, merienda 10 %, cena 30 %,
   snack 10 % (`lib/logic/calculo_calorico.dart`).
3. **Ajuste** (`lib/logic/ajustador_receta.dart`): solo se tocan los
   ingredientes marcados `"ajustable": true`, siempre entre su `minimo` y
   `maximo`.
   - Para bajar calorías se recorta primero el ingrediente más denso
     (aceite, cereales…).
   - Para subir, se agrandan todos los ajustables en la misma proporción.
   - Si la meta queda a ±5 %, listo; si no se puede, queda la versión más
     cercana y la app lo avisa.

## Cargar tus recetas

Hay tres archivos:

- `assets/alimentos.json`: el catálogo. Cada alimento tiene sus valores
  **cada 100 g/ml** y un `grupo` que dice qué papel cumple en una receta
  (`leche`, `cereal`, `proteina-principal`, `fruta`, `aceite`…). Son 1208. Los
  que no se cocinan igual que el resto de su grupo llevan una `forma` (`bife`,
  `hierba`, `con-sabor`…): solo se reemplazan entre los de la misma forma.
- `assets/recetas.json`: las recetas, que nombran alimentos del catálogo.
  Las cantidades son **por porción**.
- `assets/precios.json`: el precio aproximado de cada alimento en Uruguay,
  en pesos por kg (o por litro si se mide en ml), con su fuente: Disco, Ta-Ta,
  El Naranjo o la Lista Inteligente del MEF, con fecha. Los que dicen
  `"fuente": "estimado"` son supuestos a revisar. Un alimento nuevo necesita
  su precio (hay un test que lo controla). Los de los demás países están en
  `precios_ar.json`, `_br`, `_cl`, `_py`, `_bo`, `_pe`, `_ec`, `_co`, `_ni`, `_hn`, `_sv`, `_gt`,
  `_ve`, `_pa`, `_cr`, `_es` y `_mx`, que arma
  `tool/generar_precios_paises.py`: lo que no tiene precio publicado se estima
  a partir del uruguayo.
- `assets/contenido_ar.json` y `assets/contenido_pt.json`: los nombres de cada
  país. El catálogo y las recetas se escriben como se habla en Uruguay; el de
  Argentina trae solo lo que allá se dice distinto (batata, gaseosa, pasta de
  maní) y el portugués, todo. Una receta nueva que nombre algo de eso en el
  título, la descripción o los pasos necesita su entrada (hay un test).
  Los de los demás países (`contenido_cl.json`, etc.) no se escriben a
  mano: los arma `python3 tool/generar_contenido_paises.py` con las palabras de
  cada país. Hay que correrlo después de sumar recetas o alimentos.
- En Chile, Bolivia, Perú, Ecuador, Colombia, Venezuela, Panamá, España y México se habla de tú: `python3 tool/generar_tuteo.py` arma
  `lib/l10n/es_tu.dart` a partir de los textos de `lib/l10n/pt.dart`. Hay que
  correrlo después de sumar un texto con voseo.

```json
{
  "id": "avena-banana",
  "titulo": "Avena con banana y mantequilla de maní",
  "tipoComida": "desayuno",           // desayuno | almuerzo | merienda | cena | snack
  "ingredientes": [
    {"alimento": "avena", "cantidad": 60, "ajustable": true, "minimo": 30, "maximo": 80},
    {"alimento": "leche-descremada", "cantidad": 200},
    {"alimento": "mantequilla-mani", "cantidad": 15, "ajustable": true,
     "minimo": 0, "maximo": 25, "opcional": true}
  ],
  "pasos": ["…"]
}
```

- `ajustable`: el ajuste calórico puede moverlo entre `minimo` y `maximo`.
- `opcional`: la receta funciona sin él, así que se puede sacar si a alguien
  no le gusta.

Los valores de las recetas y del catálogo son aproximados, de ejemplo.

Lo que los pasos usan sin pesarlo (sal, ajo, limón) no hace falta cargarlo: el
detalle lo junta solo en "También vas a usar" (`lib/logic/a_gusto.dart`).

## Alimentos que no te gustan o te caen mal

Lo que la persona necesita (vegetariana, celíaca, presión alta, embarazo…) está
en `docs/necesidades.md`. Todo alimento nuevo se clasifica en
`tool/generar_contiene.py`.

Tocando un ingrediente en una receta, o desde **Perfil → Alimentos que no
comés**, se marca un alimento como "no me gusta" o "me cae mal" y se elige
qué hacer con él:

- **Que la app lo reemplace** (lo de siempre, no hay que elegir nada): en
  cada receta se usa el alimento del **mismo grupo y la misma unidad** que
  menos cambia la proteína y las calorías de ese ingrediente, en la cantidad
  equivalente; entre parecidos gana el más barato, y si cargaste
  presupuesto el precio pesa más (`reemplazoAutomatico`).
- **Elegir el reemplazo a mano** (opcional): solo se ofrecen alimentos del
  mismo grupo, del más parecido al menos parecido. La leche de un batido
  puede pasar a bebida de almendras, nunca a carne. Se mantiene la cantidad
  y después el ajuste calórico corrige el resto.
- **Sacarlo, sin reemplazo**: si en la receta es `opcional`, se saca. Si la receta lo
  necesita, deja de aparecer en Para vos (en Explorar sigue, con un aviso).

La lógica está en `lib/logic/personalizador.dart` y corre antes del ajuste
calórico.

## Mi día: todos los nutrientes

La pestaña **Mi día** junta lo que comés (recetas con sus porciones, en su
versión para vos u original, y alimentos sueltos por gramos) y muestra una
barra por nutriente con el % de lo que necesitás: energía, macros, fibra,
grasas (saturadas, omega-3, omega-6…), 13 vitaminas, 10 minerales y los 9
aminoácidos esenciales. Lo general queda a la vista y el resto se abre al
tocar cada sección.

- **Lo que necesitás** sale de las Ingestas Dietéticas de Referencia (DRI) de
  las Academias Nacionales de EE. UU., según sexo, edad y peso del perfil
  (`lib/logic/nutrientes.dart`). Sodio y grasas saturadas se muestran como
  límite.
- **La actividad del perfil** (poca, moderada, fuerza o resistencia) define
  la proteína por kilo: 0,8 (RDA), 1,2 (piso para activos, ACSM/AND/DC 2016),
  1,8 para fuerza (2,0 si estás bajando de peso; Morton 2018, Helms 2014) y
  1,4 para resistencia (ISSN 2017). Se puede elegir a mano entre 0,8 y 2,4.
  Con esa proteína se reparte la meta de calorías (`lib/logic/macros.dart`):
  grasas al 30 % sin entrenar y al 25 % entrenando, y el resto va a
  carbohidratos, nunca menos de 130 g (si hace falta, las grasas bajan hasta
  el 20 %). Así las tres metas suman tus calorías. Los aminoácidos esenciales
  suben en la misma proporción que la proteína, y la fibra es la DRI o 14 g
  cada 1000 kcal, lo que sea mayor. Las vitaminas y los minerales no cambian
  con la actividad: las DRI no lo hacen. Si pasás una ingesta máxima tolerable
  (UL), la barra se pone roja.
- **La composición de los alimentos** viene de USDA SR28, de dominio público.
  `assets/alimentos.json` se genera con `tool/generar_alimentos.py`, que dice
  qué alimento de USDA corresponde a cada uno. Si falta un dato, el nutriente
  aparece con un asterisco. Lo que USDA no tiene está en `tool/otros_alimentos.py`:
  alimentos y platos brasileños de la tabla TACO (NEPA/UNICAMP, 4ª ed., 2011), cuatro
  de BLS 4.0 (Max Rubner-Institut, 2025, CC BY 4.0; solo macros y sodio) y comidas
  rioplatenses (milanesa, fainá, torta frita) calculadas con una receta común.
- **Las medidas caseras** (un huevo mediano, una taza) están en `assets/medidas.json` y las genera
  `tool/generar_medidas.py` con los pesos de USDA SR28 y las correcciones de `A_MANO`.
- Las tablas son para mayores de 14 años, sin embarazo ni lactancia.

## Racha, nivel y logros

En Para vos cada comida tiene **La comí**: anota la receta en el diario de hoy
y llena el anillo del día. Con todas las comidas hechas hay confeti. Todo sale
del diario (`lib/logic/logros.dart`):

- **Racha**: días seguidos con algo anotado; sigue viva hasta que termina hoy.
- **Puntos**: 10 por comida (hasta 6 por día), 30 por día redondo (desayuno,
  almuerzo, merienda y cena) y 20 por logro. Los puntos dan el nivel.
- **Logros**: 11 medallas; las nuevas se festejan una sola vez.

## Presupuesto

En Perfil se puede poner cuánto querés gastar en comida por mes. Se reparte
por día (÷ 30,4) y por comida igual que las calorías. Si una receta sale más
cara que lo de esa comida, se cambian ingredientes por otros del mismo grupo
más baratos, de a uno, hasta que entre: si un solo cambio alcanza, el que
menos se aleja de la receta (muslo antes que soja); si no, el que más ahorra.
Las proteínas se cambian por la cantidad que da la misma proteína (150 g de
pollo pasan a 65 g de soja texturizada seca); el resto conserva la cantidad,
y nunca por algo un 25 % más calórico. Lo que no entra igual queda al final
de su comida, marcado. El presupuesto se cambia desde Para vos (el botón con
el monto) o en Perfil, y se aplica al instante.

Explorar muestra el precio por porción de cada receta, también las de la
gente: sale solo de sus ingredientes, que son del catálogo.

## Estructura

```
lib/
  models/   Receta, Ingrediente, Alimento, Perfil, Preferencias
  logic/    metas, personalizador (preferencias) y ajustador (Dart puro, con tests)
  data/     repositorios: alimentos y recetas (JSON local), perfil y preferencias (shared_preferences)
  state/    providers de Riverpod
  ui/       pantallas Para vos, Explorar, Perfil y detalle
```

## Comunidad

Las recetas de usuarios viven en Supabase (`lib/data/comunidad.dart`,
reglas en `supabase/migrations/`). Las pantallas hablan con
`RepositorioComunidad`; en los tests se usa `test/comunidad_en_memoria.dart`.

- **Explorar**: todas las recetas juntas (de la gente y de Cuchara), con
  buscador por receta, ingrediente o persona, filtro por origen y tipo, podio
  de las más valoradas y orden por valoración, novedad o calorías.
- **Detalle**: estrellas de 1 a 5 para cualquier receta, guardar (las guardadas se suman a Para vos y se
  adaptan igual que las oficiales), reportar; el autor edita o borra.
- **Recetas privadas o compartidas**: al crear una receta se elige "Solo yo"
  (aparece en Para vos y Mi día, adaptada, y nadie más la ve, ni moderación)
  o "Todos" (pasa por revisión y después sale en Explorar). Se puede cambiar
  desde el detalle con "Compartir" o "Hacer privada".
- **Subir una receta**: ingredientes del catálogo con cantidad por porción,
  marcando qué se ajusta (entre ½ y 1½ de lo escrito) y qué es opcional.
  Queda en revisión hasta que moderación la publica.
- **Perfil → Comunidad**: entrar o crear cuenta, mis recetas, guardadas,
  para revisar (solo moderación), cerrar sesión y borrar cuenta.

## Sin conexión y respaldo

- Las recetas propias y las guardadas de la comunidad quedan copiadas en el
  teléfono (`lib/state/comunidad.dart`, `_conCopia`): se muestra la copia al
  abrir y después lo que diga el servidor. Al cerrar sesión se borran.
- **Ajustes → Tus datos** guarda y recupera un archivo con todo lo que hay en
  `shared_preferences`, salvo lo que lista `_queda` en `lib/data/respaldo.dart`
  (la sesión, sobre todo). Un dato nuevo entra solo; si tiene su propio formato,
  sumar su lectura a `_probar`, que controla la copia antes de darla por buena.

## Diseño

Pensado para usarse en la cocina, con el celular apoyado en la mesada:
listas que se leen de un vistazo en lugar de grillas de tarjetas, y
cantidades en columna con cifras tabulares.

- **Marca:** una cuchara en diagonal con una yema en el cuenco, sobre
  cobalto. Los originales están en `marca/` (SVG): `cuchara.svg` es el
  frente del ícono adaptativo de Android (dibujo dentro de la zona segura
  de 66 dp), `monocromo.svg` el ícono temático de Android 13+ e `icono.svg`
  el ícono completo. Los PNG de `android/app/src/main/res/mipmap-*` salen
  de esos SVG con cairosvg.
- **Color:** azul cobalto (`#2346A8`, el de las ollas enlozadas) como
  semilla, y amarillo yema (`#FFE08A` claro / `#5A4500` oscuro) en
  `secondaryContainer`, que marca lo elegido: la pestaña activa, los
  segmentos y los botones tonales. Nada de verde "saludable" ni terracota.
  Todo sale de los roles de color de Material 3, así que el tema oscuro
  funciona solo y sigue la configuración del sistema.
- **Tipografía:** Figtree, incluida en la app (`assets/fonts`, licencia OFL),
  aplicada sobre la escala tipográfica de Material.
- **Iconos de otras apps:** en "Conectar tus apps" se muestra el icono real de
  las que están instaladas. Los de respaldo (`assets/apps`) son marcas de sus
  dueños: Strava, Hevy y Xiaomi salen de Simple Icons (CC0); Samsung Health,
  Google Health, Garmin Connect y MyFitnessPal, de Arcticons (CC BY-SA 4.0,
  con trazo más grueso y fondo de color).
- **Movimiento:** hay uno solo. Al pasar de "Original" a "Para vos" o al
  cambiar las porciones, las cantidades corren hasta su nuevo valor. Si el
  sistema tiene las animaciones desactivadas, el cambio es instantáneo.
- **Navegación:** barra inferior en el teléfono y riel lateral en pantallas
  de 600 dp o más.

Para regenerar las capturas de todas las pantallas, en claro y en oscuro:
`flutter test capturas_test --update-goldens` (quedan en `capturas_test/png`).
