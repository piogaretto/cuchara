# Repartir la app y sus actualizaciones (sin Play Store)

## Cómo funciona
1. En GitHub, **Actions → Publicar versión → Run workflow**. Elegís cuánto sube la versión
   y escribís una línea de qué cambió:
   - **arreglo**: 1.2.3 → 1.2.4 (correcciones chicas)
   - **novedad**: 1.2.3 → 1.3.0 (algo nuevo para usar)
   - **grande**: 1.2.3 → 2.0.0 (un cambio grande)
2. El workflow corre los tests, arma el APK firmado y crea una Release con
   `recetas.apk` y `version.json`.
3. Cada app instalada, al abrirse, lee
   `https://github.com/piogaretto/cuchara/releases/latest/download/version.json`.
   Si el código de versión es mayor que el instalado, muestra "Hay una versión nueva"
   → **Actualizar** → baja el APK (verifica el SHA-256) → Android pide confirmar la instalación.

La versión parte de la última Release publicada y el workflow la anota en
`pubspec.yaml` al terminar. Aparte, Android usa un código interno que sube solo
en cada publicación (100 + número de corrida); es lo que compara la app instalada.

## Primera instalación de un familiar o amigo
Mandales el link `https://github.com/piogaretto/cuchara/releases/latest/download/recetas.apk`.
Al abrirlo, Android pide permitir instalar desde el navegador (una sola vez).
La primera vez que la app se actualice a sí misma, pide lo mismo para Cuchara.

## La clave de firma
Android solo acepta una actualización firmada con la **misma clave** que la instalada.
Si se pierde, todos tienen que desinstalar y reinstalar (y pierden su perfil).
Guardá una copia de `recetas.jks` y `key.properties` fuera de la compu y fuera del repo.

Secretos del repo (Settings → Secrets and variables → Actions):
`RECETAS_KEYSTORE_BASE64`, `RECETAS_KEYSTORE_PASSWORD`, `RECETAS_KEY_ALIAS`, `RECETAS_KEY_PASSWORD`.

Para compilar firmado en tu compu: copiá `recetas.jks` y `key.properties` a `android/`
(están en `.gitignore`) y corré `flutter build apk --release`.

## Probar sin publicar
`flutter run --release --dart-define=URL_ACTUALIZACIONES=https://.../version.json`

## Nombre del repo
El repo se llamaba `recetas` y pasó a `cuchara`. La versión 1.0.0 ya instalada consulta
la URL vieja y GitHub la redirige, así que **no crees nunca otro repo llamado `recetas`**
en tu cuenta: eso corta la redirección. El APK se sigue llamando `recetas.apk` para que
los links que ya mandaste sigan andando.
