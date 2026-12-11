# Tarea para DeepSeek (11/12/2026 tarde, preparada por Claude)

Lee primero `AGENTS.md` completo y las secciones de arriba de `MANIFEST.md`. Síguelo al pie de la letra:
- español neutro;
- colores solo en `core/tema.dart`;
- `dart format -l 160` solo en lo que cambies;
- `flutter analyze` sin problemas nuevos y `flutter test` en verde;
- MANIFEST y CHANGELOG;
- commit en español y push.

Haz `git pull --rebase` antes de cada commit.

**No toques** estos archivos, que Claude cambia en paralelo:
- `core/flotante.dart`, `core/barra_flotante.dart`, `core/fondo_pivot.dart`, `core/secciones_fijas.dart`, `core/asistente.dart`, `core/tema.dart`, `core/espacio_barra.dart`;
- `inicio_shell.dart`;
- `eventos/timeline_screen.dart`, `eventos/calendario_panel.dart`;
- `tareas/tareas_screen.dart`;
- `coach/coach_screen.dart`, `equipo/habilidades_screen.dart`;
- todo asistente: crear evento, crear equipo, excepciones, pagos, crear perfil, crear liga.

Si algo tuyo los necesita, anótalo como «Falta» y sigue.

## Parte A: ajustes chicos

1. **Novedades** (`actividad/actividad_screen.dart`): la tarjeta informativa «¿Qué hay en Novedades?» queda muy lejos de la sección de abajo. Iguala los espacios a los de Tareas o Contenidos: 12 px entre la tarjeta informativa y lo que sigue.
2. **Detalle de un evento** (`eventos/detalle_screen.dart`):
   - El botón Armar plan de la barra (`_BotonArmarPlanBarra`) pasa a ser solo ícono, redondo (que implemente `AccionRedonda`, ver `LupaSeccion` en `pivots/buscador_liga.dart`), con `tooltip: 'Armar plan'`.
   - El pill de la fecha y el nombre de la izquierda (`_titulo`) debe mostrar la fecha completa en el teléfono, también en las fiestas, donde hoy se corta. Si no entra, que el texto use `TextoDeslizante` en vez de cortarse.
3. **Qué llevar** (`eventos/social/`): al cambiar entre las pestañas de la barra (Yo llevo y Falta), por un instante aparece «El resto lleva». Encuentra por qué (probablemente un `AnimatedSwitcher` o `PageView` que pasa por la página del medio, o un `setState` que arma primero otra vista) y haz que la transición vaya directo de una pestaña a la otra.
4. **Botones ovalados que deberían ser redondos.** Ejemplo: Editar en Regalo robado, en las fiestas. Busca en `eventos/social/` y en el resto de `lib/` los botones que solo tienen ícono y se ven ovalados: `StadiumBorder`, `BorderRadius` en botones de ícono, `IconButton.styleFrom` con tamaño distinto de ancho y alto, `TextButton` o `FilledButton` con solo un ícono. Pásalos a círculo: `CircleBorder` y el mismo ancho y alto.
5. **Fecha y ventanas con desenfoque.** `showDatePicker`, `showDateRangePicker`, `showTimePicker` y cualquier `showDialog` o `showModalBottomSheet` que quede deben verse como las ventanas de `core/dialogo.dart`, con el fondo desenfocado:
   - crea en `core/dialogo.dart` los ayudantes `elegirFecha`, `elegirRangoFechas` y `elegirHora`, que llamen a los de Flutter con `builder:` envolviendo el hijo en el mismo desenfoque que `DialogoVidrio`;
   - reemplaza todas las llamadas de la app por esos ayudantes.

   **El selector de rango por dentro no lo cambies:** lo rediseña Claude.
6. **Sin conexión:**
   - Los logos de los equipos en Liga no cargan sin conexión. Guárdalos en caché con `cached_network_image` si ya está en `pubspec.yaml`; si no está, usa la caché de imágenes que ya use la app para las fotos de perfil (búscala).
   - Reglas (`pivots/reglas_liga_screen.dart`) no carga sin conexión. Guarda la última respuesta de las reglas y muéstrala sin conexión, como hace el calendario con lo último guardado (busca «viendo lo último guardado»). Las reglas no son datos sensibles.
7. **Reglas:** «Nuevo viaje» y «Reparto por defecto» (fondos de viaje) todavía explican cada control dentro del formulario. Pásalo a una sola `BannerAyuda` arriba, con clave propia (`reglas_viaje_nuevo`, `reglas_viaje_reparto`), igual que hiciste con las otras cinco.

## Parte B: QA

Sigue con el QA de `QA_V1.md` donde quedaste (bloque 3 o lo que falte del 2), en la liga de prueba `liga-prueba-qa` (id `0a000000-0000-4000-8000-0000000000aa`):
- Nunca toques Quindes Volcánicos.
- Todo insert manual va con `liga_id` explícito.
- Anota en `QA_RESULTADOS.md` con la numeración que sigue (QA-032 en adelante).
- **No arregles bugs de dinero, reservas ni cobros:** anótalos con pasos y causa, y los arregla Claude. Los QA-027 a QA-031 también los arregla Claude.

## Al terminar

Deja este archivo en el repo con cada punto marcado «Hecho» o «Falta: …». No lo borres: Claude lo lee y lo borra.

## Estado (DeepSeek, 11/12 noche)

1. Novedades con 12 px entre la tarjeta informativa y la sección: **Hecho** (BannerAyuda.margenAbajo: 12, EncabezadoSeccion(arriba: 0) y test que mide el hueco).
2. Detalle de un evento: **Hecho**. Armar plan es solo ícono, redondo (AccionRedonda, tooltip «Armar plan») y la fecha y el nombre usan TextoDeslizante.
3. Qué llevar sin el destello de «El resto lleva»: **Hecho**. Era el 
ound() del índice de la animación de las pestañas, que marcaba la del medio durante ~75 ms; ahora usa TabController.index. Con test.
4. Óvalos a círculos: **Hecho** en las fiestas (lápiz de Regalo robado y de las demás tarjetas a 44×44, pill de la acción de la barra en círculo). No aparecieron otros botones de solo ícono con fondo ovalado en las pantallas revisadas.
5. Fechas y ventanas con desenfoque: **Hecho** con elegirFecha, elegirRangoFechas y elegirHoraSistema en core/dialogo.dart y 23 llamadas reemplazadas. **Falta**: 	areas/tareas_screen.dart:685, liga/crear_liga_screen.dart:1692 y justes/excepcion_screen.dart:592, que están en la lista de archivos vedados.
6. Sin conexión: **Hecho**. LogoEquipo usa cached_network_image (la misma caché que las fotos) y se precarga; Reglas guarda la última respuesta 14 días y muestra el aviso «Sin conexión · viendo lo último guardado», con test.
7. Fondos de viaje: **Hecho**. «Nuevo viaje» y «Reparto por defecto» tienen su BannerAyuda (
eglas_viaje_nuevo y 
eglas_viaje_reparto); montos, fechas y el resumen quedan como dato.

Parte B (QA): **Hecho** el bloque 3, con QA-032 a QA-041 en QA_RESULTADOS.md. Quedó sin probar rescatar del Baúl de verdad (no hay tareas vencidas y el cron corre a las 6:00).

Aviso para Claude: **QA-034 es Bloquea y de datos**: getTareasArchivadas y getTareasPendientesValidacion responden sin token y getMisTareas devuelve tareas de otra persona sin identificador.
