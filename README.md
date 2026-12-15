# Recetas

App Flutter (Android primero) de recetas saludables que se adaptan al objetivo
calórico de cada persona.

## Cómo correrla

```bash
flutter pub get
flutter run        # con un celular Android o un emulador conectado
flutter test
```

Hecha con Flutter 3.50 (Dart 3.14). Usa `material_ui`, el paquete que
reemplaza a `package:flutter/material.dart` desde Flutter 3.47.

## Cómo funciona el ajuste

1. **Meta diaria** = (gasto diario + gasto extra) × factor del objetivo
   (bajar ×0,80 · mantener ×1,00 · subir ×1,12).
   Ej.: 2000 + 500 = 2500, bajando de peso → 2000 kcal.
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

Las recetas están en `assets/recetas.json`. Las cantidades son **por porción**
y los valores nutricionales **cada 100 g/ml**:

```json
{
  "id": "bowl-pollo-arroz",
  "titulo": "Bowl de pollo con arroz integral",
  "descripcion": "…",
  "tipoComida": "almuerzo",           // desayuno | almuerzo | merienda | cena | snack
  "tiempoMinutos": 35,
  "etiquetas": ["alto en proteína"],
  "ingredientes": [
    {"nombre": "Pechuga de pollo", "cantidad": 150, "unidad": "g",
     "kcalPor100": 120, "proteinaPor100": 23, "grasaPor100": 2.6},
    {"nombre": "Arroz integral (crudo)", "cantidad": 70, "unidad": "g",
     "kcalPor100": 360, "ajustable": true, "minimo": 30, "maximo": 100}
  ],
  "pasos": ["…"]
}
```

Las 4 recetas que trae son ejemplos con valores nutricionales aproximados.

## Estructura

```
lib/
  models/   Receta, Ingrediente, Perfil
  logic/    cálculo de metas y ajustador de recetas (Dart puro, con tests)
  data/     repositorios: recetas (JSON local) y perfil (shared_preferences)
  state/    providers de Riverpod
  ui/       pantallas Para vos, Explorar, Perfil y detalle
```

## Preparado para recetas de usuarios (no implementado)

Cada receta ya tiene `autorId`, `origen` (`oficial` | `usuario`) y `estado`
(`borrador` | `pendiente` | `publicada`); la app solo muestra las publicadas.
Las pantallas leen las recetas a través de `RepositorioRecetas`, así que
cuando haya backend (Firebase o Supabase) alcanza con sumar otra
implementación de ese repositorio.

## Diseño

Pensado para usarse en la cocina, con el celular apoyado en la mesada:
listas que se leen de un vistazo en lugar de grillas de tarjetas, y
cantidades en columna con cifras tabulares.

- **Color:** el acento es remolacha (`#8C2155`) en lugar del verde
  "saludable" de siempre. Todo sale de los roles de color de Material 3,
  así que el tema oscuro funciona solo y sigue la configuración del sistema.
- **Tipografía:** Figtree, incluida en la app (`assets/fonts`, licencia OFL),
  aplicada sobre la escala tipográfica de Material.
- **Movimiento:** hay uno solo. Al pasar de "Original" a "Para vos" o al
  cambiar las porciones, las cantidades corren hasta su nuevo valor. Si el
  sistema tiene las animaciones desactivadas, el cambio es instantáneo.
- **Navegación:** barra inferior en el teléfono y riel lateral en pantallas
  de 600 dp o más.

Para regenerar las capturas de todas las pantallas, en claro y en oscuro:
`flutter test capturas_test --update-goldens` (quedan en `capturas_test/png`).
