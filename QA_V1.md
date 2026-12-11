# Plan de QA de Pivot 1.0 (para DeepSeek)

Escrito el 10/12/2026. Lee `AGENTS.md` completo antes de empezar: vale todo lo que dice, salvo lo que este plan cambia para el QA.

## 1. Qué tienes que hacer y qué no

- **Objetivo:** probar la app completa, sección por sección y rol por rol, y anotar todo lo que falle o no cumpla las reglas de Pivot. Al terminar, Victor debe saber qué falta para cerrar la versión 1.0.
- **Solo pruebas y reportas. No cambias código.** Mientras pruebas, Claude está cambiando la app en `main` (ronda estética del 10/12). Si los dos tocamos los mismos archivos, se pisan los cambios. No hagas commits en `app/`, `supabase/` ni en los archivos de reglas. Lo único que escribes es `QA_RESULTADOS.md` (sección 6).
- **Nada en la liga real.** Quindes Volcánicos es una liga real con personas y dinero de verdad. Nunca uses un token de Quindes ni toques sus datos. Todo se prueba en la «Liga de prueba QA» (sección 3).
- **Nada de dinero real ni datos personales reales.** En los pagos usa montos chicos de prueba, dentro de la liga de prueba.
- **No pruebes envíos de avisos masivos** (`adminEnviarPush` a todos) ni nada que mande correos: aunque la liga sea de prueba, el servidor es el de verdad.

## 2. Cómo se prueba (sin navegador)

DeepSeek no usa Chrome, así que el QA tiene tres partes:

1. **Leer el código de cada pantalla** (`app/lib/<sección>/`): qué muestra, qué botones tiene, qué acción del servidor llama y con qué parámetros (`api.get('acción', {...})` o `api.post(...)`). Con eso se revisan textos, permisos, estados vacíos y de carga, diseño (sección 5) y la lógica de la pantalla.
2. **Probar el servidor de verdad**, haciendo lo mismo que hace la app: llamar a la Edge Function con las cuentas de prueba, con `curl` o un script en Python o Node.
   - URL: `https://uusbnreitoobqssizbfq.supabase.co/functions/v1/api`, con los encabezados `apikey` y `Authorization: Bearer <clave>`. La clave pública es `ApiConfig.anonKey`, en `app/lib/core/api.dart`.
   - Entrar: `GET ?action=validarPin&nombre=QA Pivot&password=<contraseña>` devuelve `token` (y `adminToken` si es Pivot). Cada acción siguiente lleva `token=` (y `adminToken=` las de Pivots), con los mismos parámetros que manda la app.
   - Para cada flujo: hazlo con la cuenta que corresponde y después revisa el resultado con otra (por ejemplo, QA Mes marca Asistiré y QA Pivot lo ve en la asistencia). Prueba también lo que **no** debería poder hacer cada rol (por ejemplo, QA Clase llamando a una acción de Pivots).
   - Escribe los scripts en una carpeta tuya fuera del repo, y no los subas.
3. **Revisar la base, solo lectura**, si tienes el conector de Supabase: `select` filtrando siempre por la liga de prueba (`liga_id = '0a000000-0000-4000-8000-0000000000aa'`). Sirve para ver que lo que hiciste por la API quedó bien guardado. Nunca `insert`, `update`, `delete` ni migraciones: los datos se crean por la API, como lo haría una persona.

Lo visual (cómo se ve, animaciones, tamaños) lo revisa Victor en el teléfono. Si al leer el código ves algo que seguramente se ve mal (un texto que se corta, algo tapado por la barra), repórtalo como «revisar en el teléfono».

Haz `git pull` al empezar cada sesión. En cada reporte anota el commit que leíste (`git log -1`).

## 3. Liga y cuentas de prueba (ya creadas)

**Liga de prueba QA** (oculta en el directorio de ligas; se borra al terminar el QA). Tiene dos equipos:

- **Equipo Mes:** cobra $20 por mes, vence el 15, con 1 clase de gracia.
- **Equipo Clase:** cobra $5 por clase. Es el equipo inicial, donde entra la gente nueva.

Tiene entrenamientos los lunes, miércoles y sábado de 19:00 a 21:00 en «Cancha de prueba» y dos formas de pago de prueba (transferencia y efectivo). El pago al equipo técnico está activo, con el 25 %.

| Usuario | Rol |
|---|---|
| QA Pivot | Pivot con todas las áreas, en Equipo Mes |
| QA Finanzas | Pivot solo de Finanzas, en Equipo Mes |
| QA Coach | Equipo técnico (Coach aprobado) |
| QA Mes | Persona de Equipo Mes |
| QA Clase | Persona de Equipo Clase |
| QA Personal | Personal de liga (NSO) |

Todas entran con usuario y contraseña. La contraseña y los códigos de invitación te los pasa Victor por chat: no los copies en el repo ni en `QA_RESULTADOS.md`.

Para probar una cuenta nueva, regístrala por la API con el código de invitación de un equipo (acción `inscribirPersona` con `equipo=<código>`), con un nombre que empiece con «QA» y un correo `@example.com`.

Antes del bloque 2, arma con QA Pivot (por la API) lo mínimo para probar: una fiesta, una tarea, un curso y algo prestado en Inventario.

## 4. Orden de las pasadas

Haz una pasada por bloque y reporta al terminar cada bloque, sin esperar al final. Dentro de cada bloque, prueba con todos los roles que lo usan.

| # | Bloque | Qué mirar en especial |
|---|---|---|
| 1 | Crear cuenta, crear liga, entrar con usuario y contraseña, enlace de invitación (crear liga solo en el código: necesita Google o un correo verificado) | Victor ya vio que el asistente de crear liga se contradice: por ejemplo, si eliges que el equipo no cobra cuota, después igual te pregunta cuánto cobra. Revisa cada paso contra las respuestas anteriores, en el modo Rápido y en Paso a paso. Una cuenta de Google que ya tiene liga no debería poder crear otra con el mismo usuario. El botón de Google no debe parpadear y todos los botones deben tener el mismo ancho. |
| 2 | Calendario: línea de tiempo, detalle de evento, Asistiré y No asistiré, suscripción a clase y a mes, comprobante, cancelar con motivo, asistencia anticipada, temporada de descanso | Cobros según el equipo (por mes o por clase), clase de gracia y saldo a favor. Mira también que el precio mostrado coincida con el cobrado. |
| 3 | Actividad: Novedades, Tareas, Cursos, Pagos y suscripciones | Tareas con cada rol: tomar, soltar, rescatar y archivar. |
| 4 | Fiestas y eventos sociales | +1, Qué llevar, amigo secreto, playlist, preguntas e invitación. |
| 5 | Progreso: Resumen, Estadísticas, Evaluar, Contenidos, Reglamento | Los números siempre con nombre y unidad, encabezados fijos al hacer scroll y desplegables (que solo haya uno abierto a la vez). |
| 6 | Liga: equipos, fichas de personas, Equipo técnico, Personal de liga, Pivots, Comunidad, Inventario, Reglas | Que cada rol vea solo lo que le corresponde. La información de emergencia solo la ven Pivots. |
| 7 | Finanzas (QA Pivot y QA Finanzas) | Registrar pago, anular con motivo, cuotas del mes, pago al equipo técnico, Tesorería, revisar cuentas. Nada se borra: todo se anula. |
| 8 | Mi perfil y Ajustes de la liga | Cada fila abre lo que dice, buscador, notificaciones, equipamiento, cambios sin guardar. |
| 9 | Notificaciones | En el código: qué aviso se manda en cada caso, a quién y qué pantalla abre (`push/`). Sin mandar avisos de verdad. |
| 10 | Sin conexión | En el código: qué se guarda para ver sin internet y qué queda en cola (`core/cola_offline.dart`). |
| 11 | Partidos, marcador y modo partido (solo roller derby) | Postulación, roster y faltas por la API; el marcador en vivo lo prueba Victor. |

**Pantallas en obra:** Claude está cambiando la barra superior de todas las secciones, la barra inferior, los buscadores, los pills y las pestañas, la barra del Calendario, Tareas, Liga y Reglas, y Qué llevar. En esas pantallas, revisa la lógica y el servidor pero no el diseño, porque van a cambiar.

**Ya encontrado al crear la liga (QA-001, lo arregla Claude):** pasar a alguien a Personal de liga guarda `tier_modo = 'fijo'`, que la base no acepta (solo `auto`, `quinde` o `mirlxs`). Registrarse con el enlace de Personal de liga o cambiar a alguien a Personal de liga falla.

## 5. Qué revisar en cada pantalla

1. **Función:** cada botón hace lo que dice y lo que se guarda sigue ahí al volver, al recargar y al entrar con otro rol.
2. **Permisos:** quien no debe ver algo no lo ve, ni siquiera vacío.
3. **Estados:** vacío (que aparezca la tarjeta tipo Cursos sin cursos), cargando (que haya esqueleto y no una línea roja ni la pantalla en blanco) y error (sin conexión o con datos raros).
4. **Textos:** español neutro, sin voseo, lenguaje con x, Pivots y nunca admin, liga y nunca club, sin «», sin flechas y sin faltas de ortografía.
5. **Diseño (DISENO.md):** colores del tema, pills 100 % redondos, todos los buscadores iguales, nada para escribir en una hoja de abajo, y todo lo que aparece o desaparece con animación.
6. **Tamaños:** nada cortado con «…» en títulos, nada tapado por la barra de abajo o por el teclado.

Revisiones automáticas en el código. Córrelas una vez al empezar y repórtalas juntas, como un solo reporte por tipo:

```
cd app
flutter analyze
flutter test
grep -rnE "Color\(0x|Colors\.(black|white)" lib --include=*.dart | grep -v core/tema.dart
grep -rnE "podés|tenés|tocá|fijate|querés|elegí|mirá" lib --include=*.dart
grep -rnE "«|»|→|›" lib --include=*.dart
grep -rn "BorderRadius.circular(" lib --include=*.dart
```

El último comando sirve para encontrar pills con radio fijo: revisa a mano cuáles son pills. Para las hojas de abajo con campos de texto, busca `abrirHoja` y `showModalBottomSheet` y fíjate si adentro hay un `TextField` o un `TextFormField`.

## 6. Cómo reportar

DeepSeek no tiene acceso al doc de Google, así que reporta en el repo, en **`QA_RESULTADOS.md`** (en la raíz). Es el único archivo que DeepSeek puede cambiar y subir: `git pull --rebase`, editas solo ese archivo y haces commit y push solo de él, con el título «QA: bloque N».

Formato del archivo:

- **Bugs**, uno por párrafo, numerados desde QA-002 (QA-001 ya está, lo encontró Claude):
  `QA-002 · Gravedad · Sección › pantalla · Rol (cuenta) · Commit`
  `Pasos: 1… 2… 3…`
  `Esperado: …  Pasó: …`
  Las gravedades son cuatro. **Bloquea**: no deja seguir o toca dinero o datos. **Grave**: algo que no funciona. **Menor**: algo raro que no impide usar la app. **Texto o diseño**.
- **Dudas**, cuando no sabes si algo es un bug o una decisión: en la sección «Preguntas», numeradas, con 2 o 3 opciones y la que recomiendas.
- **Bloques cerrados:** al terminar cada bloque, una línea en «Bloques»: `Bloque N (fecha, commit): sin problemas en …`.
- Si algo es **Bloquea**, avísale a Victor también por chat.
- Antes de anotar un bug, busca si ya está en el archivo o en `CHANGELOG.md`.
- Comillas angulares y flechas: reporta solo las que aparecen en textos visibles de la app (no en comentarios), todas juntas en un solo reporte con la lista de archivos y líneas.

## 7. Cómo se cruza con el trabajo de Claude

- Claude toma los bugs de `QA_RESULTADOS.md`, los arregla y, debajo de cada uno, escribe `Arreglado en la versión X`.
- En tu siguiente sesión, vuelve a probar primero esos bugs. Si quedaron bien, bórralos. Si no, escribe debajo `Sigue (fecha, versión): …`.
- Cuando no quede ningún Bloquea ni Grave abierto y todos los bloques tengan su línea en Pendientes, el QA de la 1.0 está cerrado.
