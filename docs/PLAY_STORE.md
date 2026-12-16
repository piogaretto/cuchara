# Preparación para Play Store

Decisión de j (16/12/2026): por ahora el repo **sigue público** y la app se
sigue repartiendo por las Releases de GitHub. El código queda listo para
subir a Play cuando se decida, y para pasar a privado más adelante sin romper
las actualizaciones. Todos los derechos reservados (ver LICENSE).

## Google Play

### Ya resuelto en el código
- **Sabor `play`** (`flutter build appbundle --flavor play`): sin el permiso
  `REQUEST_INSTALL_PACKAGES` ni la actualización propia. Play prohíbe que una
  app se actualice sola por fuera de Play. El sabor `directo` (GitHub) sigue igual.
- **AAB firmado**: "Publicar versión" con la casilla *Armar también el AAB*
  lo deja en la Release. Si además está el secreto `PLAY_SERVICE_ACCOUNT_JSON`
  (cuenta de servicio de Google Cloud invitada en Play Console → Usuarios y
  permisos), lo sube solo como borrador a la prueba interna. La primera subida
  es a mano: la API de Play no crea la app.
- **Mismo código de versión** para APK y AAB (100 + corrida), siempre sube,
  como pide Play.
- **Páginas de 16 KB** (obligatorio en Play para apps que apuntan a Android 15+):
  Flutter estable ya compila así y los plugins que usamos no traen librerías
  nativas propias.
- **Borrar cuenta desde la app**: ya está en Perfil → Cuenta.
- **Política de privacidad**: `PRIVACIDAD.md` ya cubre Health Connect y Supabase;
  la URL pública que pide Play puede ser la de `PRIVACIDAD.md` en este repo
  mientras siga público.
- **targetSdk**: el que pone Flutter (36 hoy), cumple lo que pide Play.

### Decisiones de j antes de la primera subida
- **Nombre del paquete** (`uy.recetas.recetas`). Una vez subido a Play no se
  puede cambiar nunca. Mantenerlo permite que quien tiene el APK de GitHub pase
  a la versión de Play sin desinstalar (si Play firma con la misma clave, ver
  abajo). Cambiarlo (p. ej. `uy.cuchara.app`) queda más prolijo pero es otra app:
  hay que reinstalar y crear otro cliente Android en Google Cloud.
- **Clave de firma en Play**: en *Play App Signing* elegir "usar mi propia
  clave" y subir `recetas.jks` (con la herramienta PEPK que da la consola).
  Así la huella SHA-1 no cambia y el login con Google sigue andando.
- **Mail de contacto** para la ficha y para pedidos de borrar cuenta.

### Pasos en la consola (los hace j)
1. Cuenta de desarrollador personal: USD 25, una vez. Verificación de identidad.
2. Como cuenta personal nueva, Play exige una **prueba cerrada con al menos
   12 testers durante 14 días seguidos** antes de pedir producción.
   Hay que juntar 12 cuentas de Gmail (familia/amigos) que se anoten y la tengan instalada.
3. Ficha: ícono 512 (`marca/`), gráfico destacado 1024×500, 2+ capturas
   (`capturas_test/`), descripción corta y larga.
4. Clasificación de contenido, público objetivo (mayores de 13/18, no niños).
5. **Seguridad de los datos**: cuenta (mail, nombre) y recetas que sube la
   persona (Supabase, para la comunidad); datos de salud y actividad física
   leídos de Health Connect, usados solo en el teléfono; sin anuncios; no se
   venden ni se comparten; se pueden borrar.
6. **Health Connect**: formulario de declaración de permisos de salud,
   justificando cada uno (leer ejercicio, calorías totales, calorías activas)
   para "sumar el gasto de los entrenamientos a la meta del día". Google lo revisa
   aparte y puede tardar.
7. **Borrar cuenta**: Play pide también una URL web donde pedir el borrado
   (texto listo en [descargas-README.md](descargas-README.md), falta el mail).
8. Apps de salud: declarar la categoría y aclarar que no es consejo médico.

Fuentes: [requisito de testers](https://support.google.com/googleplay/android-developer/answer/14151465),
[política de REQUEST_INSTALL_PACKAGES](https://support.google.com/googleplay/android-developer/answer/12085295).

## Más adelante: código privado, descargas públicas

El problema: las apps de la 1.7.x o anteriores buscan actualizaciones en
`github.com/piogaretto/cuchara/releases/...`. Si este repo pasa a privado sin
más, esas URLs dan 404 y nadie se entera de las versiones nuevas. Lo mismo la
1.0.0, que entra por la URL vieja `recetas` y GitHub la redirige acá.

La solución: un repo **público aparte, sin código**, que solo tiene Releases.

| Paso | Quién | Qué |
|---|---|---|
| 1 | Claude | Hecho: la app ya mira primero `cuchara-descargas` y después este repo, y el workflow sube a los dos cuando está configurado. Mientras ese repo no exista, todo sigue saliendo de acá. |
| 2 | j | Crear `piogaretto/cuchara-descargas` **público**, con el README de [descargas-README.md](descargas-README.md). |
| 3 | j | Crear un token fine-grained (GitHub → Settings → Developer settings → Fine-grained tokens) con acceso **solo** a `cuchara-descargas`, permiso *Contents: Read and write*. Cargarlo en este repo como secreto `DESCARGAS_TOKEN`, y la variable `DESCARGAS_REPO` = `piogaretto/cuchara-descargas` (Settings → Secrets and variables → Actions → Variables). |
| 4 | j / Claude | Publicar una versión. Sale en los dos repos: las apps viejas la ven acá, y desde esa versión miran `cuchara-descargas`. |
| 5 | j | Esperar a que todos (familia, amigos) abran la app y actualicen a una versión que ya mire `cuchara-descargas` (la primera que salga con este PR, probablemente la 1.8.0). El que no actualice antes del paso 7 tiene que bajar el APK a mano desde `cuchara-descargas` (no pierde nada: misma firma). |
| 6 | j | En Google Cloud (proyecto `cuchara-517814`) → Pantalla de consentimiento: cambiar página principal y política de privacidad a las de `cuchara-descargas`, porque las de este repo dejan de verse. |
| 7 | j | **Privatizar este repo** (Settings → General → Danger Zone → Change visibility). Es irreversible en lo práctico: lo que ya se publicó pudo haberse clonado (hoy 0 forks, 0 estrellas). |

Después de privatizar:
- GitHub Actions en repos privados tiene 2.000 minutos gratis por mes. Una
  publicación usa ~15 min, cada PR ~10, el ping a Supabase ~1. Alcanza de sobra.
- Los links de descarga para mandar: `https://github.com/piogaretto/cuchara-descargas/releases/latest/download/recetas.apk`.
- Más adelante se puede sacar la subida a este repo del workflow; no molesta.
