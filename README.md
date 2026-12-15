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
