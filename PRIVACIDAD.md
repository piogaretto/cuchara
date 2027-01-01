# Política de privacidad de Cuchara

_Última actualización: 1 de enero de 2027_

Cuchara es una app de recetas saludables. Esta página explica qué datos usa y para qué.

## Lo que queda en tu teléfono

Tu perfil (edad, peso, altura, actividad, objetivo, presupuesto), lo que marcás en
**Lo que necesitás** (dieta, alergias, salud, embarazo), tus preferencias
de alimentos y lo que anotás en Mi día se guardan en el teléfono. No los mandamos a
ningún servidor nuestro.

Si en tu teléfono está activada la copia de seguridad de Google, Android puede
incluir los datos de Cuchara en la copia que guarda en tu cuenta de Google. Nosotros no
tenemos acceso a esa copia, y la podés apagar en los ajustes del teléfono.

En Ajustes, **Guardar una copia** escribe esos datos en un archivo, donde vos elijas.
El archivo no tiene contraseña y trae datos de tu salud: guardalo en un lugar tuyo y
no lo compartas. No incluye tu sesión.

Si tenés cuenta, las recetas que creaste y las que guardaste también se copian al
teléfono, para verlas sin conexión. Esa copia se borra al cerrar sesión.

## Health Connect (opcional)

Si en Perfil activás **Sumar mis entrenamientos**, Cuchara lee de Health Connect
tus entrenamientos y las calorías que gastaste en ellos (los permisos de leer
ejercicio, calorías totales y calorías activas), solo para sumarlas a tu meta del
día. Si activás **Traer mi peso**, lee tus pesadas para mostrar tu tendencia. Esos
datos se usan en el teléfono: no se guardan aparte ni se mandan a ningún servidor.

Si activás **Ver mis pasos**, Cuchara lee de Health Connect el total de pasos del día,
que anotan otras apps, solo para mostrártelo. No lo guarda ni lo manda a ningún servidor.

Si en Ajustes activás **Mandar mis comidas** o **Mandar mi peso**, Cuchara escribe
en Health Connect lo que anotás en Mi día (con sus nutrientes) o el peso que anotás
a mano, de los últimos 14 días. Quedan en tu teléfono, y ahí los pueden leer solo las
apps a las que vos les des permiso en Health Connect; lo que haga cada app con ellos
depende de su propia política. Al apagarlo, Cuchara deja de mandar; lo ya mandado se
borra con **Dejar de mandar y borrar lo mandado**. Las copias que otra app ya haya
guardado se borran desde esa app.

En **Conectar tus apps**, Cuchara mira si tenés instaladas las apps de esa guía, solo
para mostrarlas primero. No se manda a ningún lado.

Podés sacar los permisos cuando quieras desde los ajustes de Health Connect.

## Compartir recetas y listas

Si tocás compartir en una receta o en la lista de compras, el texto va a la app que
elijas (WhatsApp, por ejemplo). Cuchara no se guarda a quién ni por dónde.

## Lo que se guarda en el servidor, si creás una cuenta

La cuenta es opcional y sirve para la comunidad. Si entrás con email o con Google,
guardamos en [Supabase](https://supabase.com) (el servicio que usamos de base de datos):

- tu email y el nombre que se muestra en tus recetas (con Google, el nombre de tu
  cuenta de Google; lo podés cambiar);
- las recetas que creás, privadas o compartidas;
- las recetas que guardás, las estrellas que ponés y los reportes que hacés.

De Google solo pedimos tu nombre, tu email y tu foto de perfil básica (los permisos
`openid`, `email` y `profile`). No accedemos a tus correos, archivos ni contactos.

## Quién ve qué

- Las recetas privadas solo las ves vos.
- Las recetas que compartís las revisa moderación y, una vez publicadas, las ve
  cualquiera, con tu nombre.
- Tus estrellas, guardadas y tu email no son públicos. Se publica solo el promedio
  de estrellas de cada receta.

No vendemos ni compartimos tus datos con nadie, ni los usamos para publicidad.

## Borrar tus datos

En Perfil → Comunidad → **Borrar cuenta** se borran al instante tu cuenta, tus
recetas, guardadas y estrellas. También podés pedirlo abriendo un issue en
[github.com/piogaretto/cuchara](https://github.com/piogaretto/cuchara/issues).
