# Plan de QA de Pivot 1.0 (para DeepSeek)

Escrito el 10/12/2026. Lee `AGENTS.md` completo antes de empezar: vale todo lo que dice, salvo lo que este plan cambia para el QA.

## 1. Qué tienes que hacer y qué no

- **Objetivo:** probar la app completa, sección por sección y rol por rol, y anotar todo lo que falle o no cumpla las reglas de Pivot. Al terminar, Victor debe saber qué falta para cerrar la versión 1.0.
- **Solo pruebas y reportas. No cambias código.** Mientras pruebas, Claude está cambiando la app en `main` (ronda estética del 10/12). Si los dos tocamos los mismos archivos, se pisan los cambios. No hagas commits en `app/`, `supabase/` ni en los archivos de reglas. Lo único que escribes es el doc de QA (sección 6).
- **Nada en la liga real.** Quindes Volcánicos es una liga real con personas y dinero de verdad. Ahí no marques Asistiré, no pagues, no apruebes ni rechaces nada, no crees eventos ni tareas y no mandes avisos. Todo se prueba en la liga de prueba (sección 3).
- **Nada de dinero real ni datos personales reales.** En los pagos usa montos chicos de prueba, dentro de la liga de prueba.
- **No pongas contraseñas ni datos de tarjetas.** Si una pantalla los pide, Victor entra por ti.

## 2. Dónde se prueba

1. **Web:** https://pivot-d65f4.web.app en Chrome, en tamaño de teléfono (DevTools, 390 × 844) y también en uno más chico (360 × 740). La web se publica sola en cada push, así que siempre es la última versión.
2. **Android:** el APK del último build de App Android (GitHub Actions) en el emulador de la PC de Victor (Android SDK ya instalado). Lo que solo funciona en Android: notificaciones push, ficha de emergencia, modo sin conexión, marcador por red local y actualización de la app.
3. **Código (lectura):** clona `pivot-app-debug/reservas` y haz `git pull` al empezar cada sesión. Úsalo para entender qué debería pasar y para las revisiones automáticas de la sección 5. Si tienes el conector de Supabase, solo consultas `select`: nunca `insert`, `update`, `delete` ni migraciones.

En cada reporte anota la versión que probaste (en Mi perfil, abajo, o el número del build).

## 3. Liga y cuentas de prueba (lo prepara Victor)

Hace falta una liga de prueba, creada desde la app con Crear liga, y una cuenta por rol. Para no mezclar datos, ninguna de estas cuentas está en Quindes.

| Cuenta | Rol en la liga de prueba |
|---|---|
| QA Pivot | Pivot con todas las áreas (creó la liga) |
| QA Finanzas | Pivot solo de Finanzas |
| QA Coach | Equipo técnico (Coach) |
| QA Mes | Persona de un equipo que paga por mes |
| QA Clase | Persona de un equipo que paga por clase |
| QA Personal | Personal de liga |
| QA Nueva | Cuenta nueva que entra con el enlace de invitación |

La liga de prueba tiene dos equipos: uno que cobra por mes con clase de gracia y otro que cobra por clase.

Antes de empezar, arma con la cuenta QA Pivot lo mínimo para probar: entrenamientos de las próximas 2 semanas, una fiesta, una tarea, un curso y algo prestado en Inventario.

## 4. Orden de las pasadas

Haz una pasada por bloque y reporta al terminar cada bloque, sin esperar al final. Dentro de cada bloque, prueba con todos los roles que lo usan.

| # | Bloque | Qué mirar en especial |
|---|---|---|
| 1 | Crear cuenta, crear liga, entrar con Google, usuario y PIN, enlace de invitación | Victor ya vio que el asistente de crear liga se contradice: por ejemplo, si eliges que el equipo no cobra cuota, después igual te pregunta cuánto cobra. Revisa cada paso contra las respuestas anteriores, en el modo Rápido y en Paso a paso. Una cuenta de Google que ya tiene liga no debería poder crear otra con el mismo usuario. El botón de Google no debe parpadear y todos los botones deben tener el mismo ancho. |
| 2 | Calendario: línea de tiempo, detalle de evento, Asistiré y No asistiré, suscripción a clase y a mes, comprobante, cancelar con motivo, asistencia anticipada, temporada de descanso | Cobros según el equipo (por mes o por clase), clase de gracia y saldo a favor. Mira también que el precio mostrado coincida con el cobrado. |
| 3 | Actividad: Novedades, Tareas, Cursos, Pagos y suscripciones | Tareas con cada rol: tomar, soltar, rescatar y archivar. |
| 4 | Fiestas y eventos sociales | +1, Qué llevar, amigo secreto, playlist, preguntas e invitación. |
| 5 | Progreso: Resumen, Estadísticas, Evaluar, Contenidos, Reglamento | Los números siempre con nombre y unidad, encabezados fijos al hacer scroll y desplegables (que solo haya uno abierto a la vez). |
| 6 | Liga: equipos, fichas de personas, Equipo técnico, Personal de liga, Pivots, Comunidad, Inventario, Reglas | Que cada rol vea solo lo que le corresponde. La información de emergencia solo la ven Pivots. |
| 7 | Finanzas (QA Pivot y QA Finanzas) | Registrar pago, anular con motivo, cuotas del mes, pago al equipo técnico, Tesorería, revisar cuentas. Nada se borra: todo se anula. |
| 8 | Mi perfil y Ajustes de la liga | Cada fila abre lo que dice, buscador, notificaciones, equipamiento, cambios sin guardar. |
| 9 | Notificaciones (Android) | Que cada aviso llegue a quien corresponde y, al tocarlo, abra su pantalla. |
| 10 | Sin conexión (Android, modo avión) | Se ve lo guardado, lo que anotes queda pendiente y se sube al volver la conexión. |
| 11 | Partidos, marcador y modo partido (solo roller derby) | Con 2 teléfonos o un teléfono y la web. |

**Pantallas en obra:** Claude está cambiando la barra superior de todas las secciones, la barra inferior, los buscadores, los pills y las pestañas, la barra del Calendario, Tareas, Liga y Reglas, y Qué llevar. En esas pantallas, prueba solo que funcionen y no reportes cómo se ven, porque van a cambiar. Cuando Claude avise que terminó, se hace una pasada visual aparte.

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

Todo va en el doc «Pivot — QA por sección» (id `12Exhxe8_ZH3MvM60IQtEI2kONrWcaVppOMSR8DiQnWo`):

- **Bugs** (pestaña Bugs): un párrafo por bug, numerado desde QA-001, con este formato:
  `QA-001 · Gravedad · Sección › pantalla · Rol (cuenta) · Versión`
  `Pasos: 1… 2… 3…`
  `Esperado: …  Pasó: …`
  Las gravedades son cuatro. **Bloquea**: no deja seguir o toca dinero o datos. **Grave**: algo que no funciona. **Menor**: algo raro que no impide usar la app. **Texto o diseño**.
- **Dudas** (pestaña Preguntas), cuando no sabes si algo es un bug o una decisión: numeradas, con 2 o 3 opciones y la que recomiendas.
- **Lo que está bien:** al cerrar cada bloque, en Pendientes, una línea: `QA DeepSeek, bloque N (fecha, versión): sin problemas en …`.
- Si algo es **Bloquea**, avísale a Victor también por chat.
- No borres ni cambies notas de otros. Antes de anotar un bug, busca si ya está en el doc o en `CHANGELOG.md`.

## 7. Cómo se cruza con el trabajo de Claude

- Claude toma los bugs de la pestaña Bugs, los arregla y, debajo de cada uno, escribe `Arreglado en la versión X`.
- En tu siguiente sesión, vuelve a probar primero esos bugs. Si quedaron bien, bórralos. Si no, escribe debajo `Sigue (fecha, versión): …`.
- Cuando no quede ningún Bloquea ni Grave abierto y todos los bloques tengan su línea en Pendientes, el QA de la 1.0 está cerrado.
