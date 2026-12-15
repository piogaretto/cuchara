# Repartir la app y sus actualizaciones (sin Play Store)

## Cómo funciona
1. En GitHub, **Actions → Publicar versión → Run workflow**, con una línea de qué cambió.
2. El workflow corre los tests, arma el APK firmado y crea una Release con
   `recetas.apk` y `version.json`.
3. Cada app instalada, al abrirse, lee
   `https://github.com/piogaretto/cuchara/releases/latest/download/version.json`.
   Si el código de versión es mayor que el instalado, muestra "Hay una versión nueva"
   → **Actualizar** → baja el APK (verifica el SHA-256) → Android pide confirmar la instalación.

El código de versión sube solo (100 + número de corrida). El nombre (`1.0.0`)
sale de `pubspec.yaml`: cambialo cuando quieras que se note.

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
