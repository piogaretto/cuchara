# Backend de la comunidad (Supabase)

## Por qué Supabase

- **Gratis y alcanza de sobra para arrancar**: 500 MB de base, 50.000 usuarios
  activos por mes, 1 GB de archivos y 5 GB de tráfico. Una receta pesa ~2 KB:
  entran cientos de miles.
- **Postgres con reglas por fila (RLS)**: quién puede ver, publicar o moderar
  lo decide la base, no la app. Estrellas, guardadas y reportes son relaciones,
  y en SQL salen naturales (en Firestore habría que mantener contadores a mano
  y pagar cada lectura).
- **Firebase** quedó descartado porque desde 2024 su almacenamiento de archivos
  exige el plan pago (Blaze, con tarjeta), y Firestore cobra por lectura: una
  lista de Explorar con 200 recetas son 200 lecturas cada vez.
- La contra del plan gratis: si el proyecto pasa **7 días sin uso se pausa**.
  `.github/workflows/mantener-supabase.yml` hace una consulta cada 3 días para
  evitarlo (y se despierta a mano desde el panel si hiciera falta).

## Qué hay en la base

`migrations/20261215000000_comunidad.sql` crea:

| Tabla | Para qué |
|---|---|
| `perfiles` | Nombre público de cada cuenta, `es_moderador`, `bloqueado`. Se crea sola al registrarse. |
| `recetas` | Recetas de usuarios. Ingredientes con los mismos ids de `assets/alimentos.json`. |
| `guardadas` | Una fila por persona y receta. El contador se actualiza solo. |
| `calificaciones` | De 1 a 5 estrellas por persona y receta, oficiales (`oficial:<id>`) o de la comunidad (uuid). No se califica lo propio ni lo que no está publicado. Privadas: cada uno ve solo las suyas. |
| `puntajes` | Suma y cantidad de votos por receta, públicos y mantenidos por un trigger. Explorar ordena con un promedio bayesiano (3 votos de 3,5) para que una receta con un solo 5 no gane a una con veinte 4,8. |
| `reportes` | Motivo de cada reporte. Con 3 reportes distintos la receta sale de Explorar y vuelve a revisión. |

Flujo de una receta: **borrador → en revisión → publicada** (o **rechazada**,
con motivo, y el autor la puede corregir y reenviar). Solo moderación publica.
Si el autor edita una receta publicada, vuelve a revisión. Máximo 10 recetas
nuevas por persona por día. `borrar_mi_cuenta()` borra la cuenta y todo lo
que subió (Google Play lo exige para apps con cuentas).

## Proyecto actual

Ya está creado y configurado (15/12/2026): proyecto **recetas**
(`vwspvckmhjiwhbjggwms`, plan Free, región us-east-2), tablas y reglas
cargadas, "Confirm email" apagado, y la URL y la clave publicable puestas en
`lib/data/config_supabase.dart`. Lo único pendiente es hacerte moderador
(paso 5). Los pasos de abajo quedan para rehacerlo desde cero.

## Puesta en marcha (una sola vez, ~10 minutos)

1. Entrá a <https://supabase.com>, iniciá sesión con GitHub y creá un proyecto
   (`recetas`, región *South America (São Paulo)*, plan Free). Guardá la
   contraseña de la base en algún lado.
2. **SQL Editor → New query**: pegá todo el contenido de
   `migrations/20261215000000_comunidad.sql` y tocá **Run**.
3. **Authentication → Sign In / Providers → Email**: apagá **Confirm email**.
   El correo que trae Supabase gratis solo manda mails a miembros del equipo
   (y 2 por hora), así que con eso prendido nadie más podría registrarse.
   Cuando quieras confirmar emails y que funcione "Me olvidé la contraseña",
   configurá un SMTP propio gratuito (por ejemplo Resend, 3.000 mails/mes) en
   **Authentication → Emails → SMTP Settings** y, en la plantilla
   **Reset password**, poné el código: `Tu código es {{ .Token }}`.
4. **Project Settings → API Keys**: copiá la **Project URL** y la
   **Publishable key**. No son secretas (van dentro de la app; las reglas de la
   base son las que protegen). Ponelas en `lib/data/config_supabase.dart`
   (o pasalas al compilar con
   `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...`).
5. Creá tu cuenta desde la app (Perfil → Entrar o crear cuenta) y hacete
   moderador en el SQL Editor:
   ```sql
   update perfiles set es_moderador = true
   where id = (select id from auth.users where email = 'TU-EMAIL');
   ```
   Desde ahí ves **Perfil → Para revisar** con las recetas a aprobar.

Para bloquear a alguien que sube cosas inapropiadas:
`update perfiles set bloqueado = true where nombre = '...';`
(no puede crear ni editar recetas; lo publicado se puede borrar desde la app).

## Probar las reglas

Las reglas se probaron en Postgres 16 con un esquema `auth` mínimo que imita
al de Supabase: publicar sin ser moderador, tocar contadores ajenos, darse
moderación, calificar en nombre de otro o lo propio o lo pendiente, tocar `puntajes`, reportes duplicados, ocultar con 3
reportes, límite diario, cuenta bloqueada y borrar cuenta.

El proyecto real tiene cargadas las dos migraciones (la de estrellas el 2026-12-15, que reemplazó a "me gusta"), y se probaron contra el servidor.

## Entrar con Google

- Proyecto de Google Cloud `cuchara-517814` (cuenta de j), pantalla de permisos
  "Cuchara" publicada (en producción; solo pide nombre y email, no necesita
  verificación mientras no tenga logo).
- Cliente **web** "Supabase (web)": su ID va en Supabase → Authentication →
  Providers → Google → Client IDs y en `googleWebClientId`
  (`lib/data/config_supabase.dart`). No es secreto.
- Cliente **Android** "Cuchara Android (firma de Releases)": paquete
  `uy.recetas.recetas` y SHA-1 de la clave de `firma/recetas.jks`
  (`F0:0C:4F:B2:…:78:45`). Si cambia la clave, hay que cargar la huella nueva;
  los APK de `flutter run` (firma debug) no pueden entrar con Google salvo que
  se agregue otro cliente Android con la huella debug.
- La app usa `google_sign_in` + `signInWithIdToken` (sin pasar por el
  navegador). Migración `20261215030000_google_y_privadas.sql` cargada.
