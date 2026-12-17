# Auditoría de estilos y componentes — Pivot (Android)

Fecha: 2026-12-17 · Solo lectura de código (`app/lib/`). Patrón de referencia: `DISENO.md`, `core/tema.dart`, `core/flotante.dart`, `core/hoja_vidrio.dart`, `core/esqueleto.dart`, `ajustes/componentes.dart`.

Cada línea: `archivo:línea — [categoría] observación`. Categorías: **Nav**, **Hoja**, **Card**, **Botón**, **Campo**, **Skeleton**, **Fade**.

---

## Calendario (timeline_screen.dart)

- `eventos/timeline_screen.dart:935` — [Nav] usa `VeloArriba(margenAbajo: margenVerticalBarra)`: geometría correcta (72 / pill 58 / 7 arriba-abajo / 16 lados).
- `eventos/timeline_screen.dart:657` — [Fade] `scrollTo(duration: 500 ms)` suelto en vez de `Movimiento`.
- `eventos/timeline_screen.dart:2098` — [Card] `BorderRadius.circular(3)` con número (punto chico de tarea; menor).
- `eventos/timeline_screen.dart:891-892` — [Fade] `Future.delayed(350/900 ms)` para saltos/tour (no es animación de UI; menor).
- `eventos/timeline_screen.dart:2679` y `core/menu_acciones.dart:115` — [Botón] FABs del menú de acciones con la forma del tema (rectangular 20); ver tema.dart:593.

## Novedades / Actividad (actividad_screen.dart, bandeja_screen.dart)

- `actividad/actividad_screen.dart:196` — [Nav] `title: Text(..., fontWeight: w800)`: redundante, `TituloFlotante` ya aplica w800 (mismo peso que otras pantallas usan w700; inconsistencia menor).
- `actividad/actividad_screen.dart:535/570/614` — [Botón] `FilledButton.tonal` (fondo `p.suave`, nivel informativa) en vez de `secundaria`.
- `pivots/bandeja_screen.dart:488` — [Hoja] `mostrarDialogo` con un `TextField` para responder un pedido (escribir debería ir en `abrirFormulario`; no es hoja, pero rompe la regla de «escribir en formulario»).

## Tareas (tareas_screen.dart, tarea_screen.dart, crear_tarea_screen.dart, recurrentes/archivadas)

- `tareas/tareas_screen.dart:231-249` — [Nav] `BarraPivot` con buscador y filtros en la barra: correcto; `titleSpacing: 0` al buscar (menor).
- `tareas/tarea_screen.dart:240` — [Botón] `FilledButton.styleFrom(minimumSize: Size.fromHeight(52))`: alto 52 suelto (el tema es 48, `EstiloBoton` es 56).
- `tareas/crear_tarea_screen.dart:840` — [Botón] duplica `EstiloBoton.principal` (`Size.fromHeight(56) + StadiumBorder`) en vez de usarlo.
- `tareas/tareas_widgets.dart:340` y `tareas_screen.dart:1347/1386` — [Botón] `FilledButton.tonalIcon/tonal` (fondo `suave`).
- `tareas/tareas_screen.dart:295` — [Botón] FAB `extended` rectangular (radio 20 del tema).

## Progreso (coach_screen.dart, entrenamiento_screen.dart, mi_progreso_*, estadisticas_*)

- `coach/entrenamiento_screen.dart:601-647` — [Nav] `_BarraPills` con `VeloArriba(margenAbajo: margenVerticalBarra)`: geometría correcta (72/58/7/16).
- `coach/coach_screen.dart:59-63` — [Nav] `barraCoach` título con `w700` (otras pantallas usan w800 o no lo fuerzan).
- `coach/coach_screen.dart:2097` (+ `2485-2541`) — [Hoja] **infracción**: `_nuevaNota` abre `abrirHoja` con `_EditorNota`, que tiene `TextField` multilinea y `BotonDictar` (teclado). Debe ir en `abrirFormulario`.
- `coach/coach_screen.dart:2864/2883` — [Skeleton] `Center(CircularProgressIndicator)` a pantalla completa en vez de `Esqueleto`.
- `coach/coach_screen.dart:736/2222/2676` — [Skeleton] ya usa `Esqueleto` (bien).
- `coach/entrenamiento_screen.dart:477` — [Nav] padding superior `8 + MediaQuery.paddingOf(context).top` en vez de `aireArriba(context)`.

## Liga / Equipo (equipo_screen.dart, comunidad, estadisticas, desglose, roles)

- `equipo/equipo_screen.dart:322-333` — [Nav] `BarraPivot` correcto (buscador en la barra, sin alto propio).
- `equipo/equipo_screen.dart:336` — [Botón] FAB `extended` rectangular (radio 20).
- `equipo/equipo_screen.dart:379` — [Botón] `OutlinedButton` suelto para «Reintentar» (OK por tema, alto 48).
- `equipo/equipo_screen.dart:734` — [Nav] `SizedBox(height: (_pivot ? 88 : 16) + padding.bottom)` aire abajo manual en vez de `aireAbajo`.
- `equipo/equipo_screen.dart:1687/1783` — [Nav] padding superior manual `32 + padding.top` / `4 + padding.top`.
- `equipo/desglose_screen.dart:149` — [Fade] `animateTo(duration: 700 ms)` suelto.
- `equipo/equipo_screen.dart:298` — [Fade] `animateTo(duration: 400 ms)` suelto (usa `Movimiento.curva` pero duración literal).

## Ajustes / Mi perfil (ajustes_screen.dart, componentes.dart, datos_screens, cuenta, identidad, notificaciones, pagos)

- `ajustes/ajustes_screen.dart:267-287` — [Nav] `BarraPivot` con buscador (correcto).
- `ajustes/ajustes_screen.dart:303` — [Nav] padding superior `8 + MediaQuery.paddingOf(context).top` y abajo `40 + padding.bottom` en vez de `aireArriba`/`aireAbajo` (el contenido arranca detrás de la pill del buscador).
- `ajustes/componentes.dart:192-193` — [Nav] `SubAjustes` título con `w700` (inconsistente).
- `ajustes/componentes.dart:218-234` — [Hoja] `editarTexto` usa `abrirFormulario` (correcto; patrón a copiar).

## Finanzas (tesoreria_screen.dart, planes, cobros, revision, pago_coaches, cierre, transparencia)

- `finanzas/tesoreria_screen.dart:101-103` — [Nav] `BarraPivot` con buscador (correcto).
- `finanzas/tesoreria_screen.dart:2070/2187/2760/2908` — [Botón] FABs `extended` rectangulares (radio 20).
- `finanzas/tesoreria_screen.dart:1370/3439` — [Botón] duplica `EstiloBoton.principal` (`56 + StadiumBorder`) en vez de usarlo.
- `finanzas/tesoreria_screen.dart:431/439/2887/3404` — [Botón] `FilledButton.tonalIcon/tonal` (fondo `suave`).
- `finanzas/tesoreria_screen.dart:419-423` — [Botón] `OutlinedButton.icon` con `styleFrom(padding 10)` y `foregroundColor` propio (estilo suelto).
- `finanzas/tesoreria_screen.dart:642-646` y `pago_coaches_screen.dart:607` y `cobros_programados_screen.dart:119` — [Botón] botones «crear» con `OutlinedButton.icon styleFrom(48)` en vez de `BotonCrear`.
- `finanzas/tesoreria_screen.dart:1041` — [Hoja] `mostrarDialogo` con `TextField` («Motivo» al anular): escribir en ventana, no en `abrirFormulario`.

## Reglas (reglas_liga_screen.dart, reglamento_screen.dart, editores_liga, categorias_screen)

- `pivots/reglas_liga_screen.dart:1309-1331` — [Nav] `BarraPivot` con buscador + botón Historial (correcto).
- `reglamento/reglamento_screen.dart:239-249` — [Nav] `BarraPivot` con `titleSpacing: 16` (menor).
- `reglamento/reglamento_screen.dart:190` — [Skeleton] `Center(CircularProgressIndicator)` en vez de `Esqueleto`.
- `pivots/editores_liga.dart:174-184` — [Hoja] `mostrarDialogo` con `TextField` (monto): escribir en ventana.
- `pivots/categorias_screen.dart:2103-2111` — [Hoja] `mostrarDialogo` con `TextField` (nombre del equipo): escribir en ventana.
- `pivots/categorias_screen.dart:586` — [Botón] `TextButton.icon` «Cambiar» (OK, enlace en fila).

## Inventario (inventario_screen.dart, inventario_asistentes.dart)

- `equipo/inventario_screen.dart:481` y `938/1426/1693` — [Nav] `BarraPivot` correcto.
- `equipo/inventario_screen.dart:488/1068/1466` — [Botón] FABs `extended` rectangulares.
- `equipo/inventario_screen.dart:695/740/787` — [Hoja] `mostrarDialogo` con `TextField` (nombre/talla): escribir en ventana, no `abrirFormulario`.
- `equipo/inventario_asistentes.dart:857` — [Skeleton] `Center(CircularProgressIndicator)`.
- `equipo/inventario_asistentes.dart:94/510/513` — [Campo] `TextFormField` con `isDense: true` (no es el patrón de la app).

## Ligas en Pivot (directorio_screen.dart)

- `liga/directorio_screen.dart:35-37` — [Nav] `_barra` título con `w700` (inconsistente con w800).
- `liga/directorio_screen.dart:244` — [Botón] usa `EstiloBoton.principal` (correcto).
- `liga/directorio_screen.dart:734` — [Nav] padding abajo `32 + padding.bottom` en vez de `aireAbajo` (subsección sin barra de abajo; menor).

## Qué llevar / fiestas (social_vista.dart, social_widgets, social_evento, social_piezas)

- `eventos/social/social_vista.dart:118-148` — [Nav] `BarraPivot` envuelto en `PreferredSize(Size.fromHeight(BarraPivot.alto))` (redundante pero correcto).
- `eventos/social/social_vista.dart:158` y `1236` — [Skeleton] `Center(CircularProgressIndicator)` en vez de `Esqueleto` (Qué llevar carga con rueda).
- `eventos/social/social_evento.dart:884` — [Skeleton] `Center(CircularProgressIndicator)`.
- `eventos/social/social_juego_screen.dart:289` — [Fade] `Duration(milliseconds: 250 + i*60)` suelto (stagger de tarjetas).
- `eventos/social/social_widgets.dart:890` — [Fade] `duration: 500 ms` suelto.

## Ficha de persona (persona_screen.dart)

- `equipo/persona_screen.dart:138-139` — [Nav] `BarraPivot` con `_PillPersona` (pill propio, correcto).
- `equipo/persona_screen.dart:1166/1304` — [Skeleton] `Center(CircularProgressIndicator)` en Asistencias externas / No paga un mes.
- `equipo/persona_screen.dart:164` — [Nav] padding abajo `40 + padding.bottom` en vez de `aireAbajo` (subsección sin barra; menor).

## Crear liga (crear_liga_screen.dart)

- `liga/crear_liga_screen.dart` — [Nav] usa `CabeceraAsistente` (sin `AppBar`), correcto según DISENO 5.
- `liga/crear_liga_screen.dart:905-911` — [Campo] `_montoCampo` con `InputDecoration(prefixText/suffixText)` (patrón del tema, correcto).
- `liga/crear_liga_screen.dart:972/995` — [Botón] `FilledButton(style: EstiloBoton.principal)` (correcto).
- `liga/crear_liga_screen.dart:818` — [Nav] padding `24 + padding.bottom` (asistente, menor).

## Eventos / fiestas / marcador (detalle, encuentro, partido, marcador, anticipada, reservas)

- `eventos/detalle_screen.dart:469-502` — [Nav] `BarraPivot` correcto; `538` — comentario «barra de 68» desactualizado (hoy es 72).
- `eventos/detalle_screen.dart:504-531` — [Botón] FABs `extended` rectangulares.
- `eventos/encuentro.dart:411/1775`, `partido.dart:667`, `partido_juego.dart:300` — [Skeleton] `Center(CircularProgressIndicator)`.
- `eventos/crear_social_screen.dart:840` — [Skeleton] `Center(CircularProgressIndicator)`.
- `marcador/marcador_screen.dart:74/1422` — [Skeleton] `Center(CircularProgressIndicator)`.
- `marcador/marcador_screen.dart:493/1188/1448` — [Botón] `styleFrom(minimumSize: Size.fromHeight(52))` suelto.
- `reservas/reserva_screen.dart:1281` — [Botón] duplica `EstiloBoton.principal`.
- `reservas/reserva_screen.dart:1207` — [Fade] `duration: 520 ms` suelto.

## Amigo secreto / Regalo robado (social_widgets.dart, social_juego_screen.dart)

- `eventos/social/social_juego_screen.dart:172-186` — [Nav] `BarraPivot` correcto; título con `w700`.
- `eventos/social/social_juego_screen.dart:188` — [Skeleton] `Center(CircularProgressIndicator)` (Regalo robado carga con rueda).
- `eventos/social/social_widgets.dart:641/650` — [Botón] `TextButton` «Cambiar» (OK, enlace en tarjeta).

## Transversales (core)

- `core/tema.dart:593` — [Botón] **FAB con radio 20 (rectangular)**; la regla actual pide pill (radio 100 %). Afecta a todos los `FloatingActionButton.extended`.
- `core/tema.dart:512/524` — [Botón] `filledButtonTheme`/`outlinedButtonTheme` en 48 (StadiumBorder), correcto para pantallas normales; `EstiloBoton` (56) para asistentes/entrada, pero se duplica inline en varias pantallas.
- `core/tema.dart` — [Botón] `FilledButton.tonal` hereda `secondaryContainer` (`p.suave`, nivel informativa) en vez de `PivotExpresivo.secundaria`: rompe la jerarquía de 3 niveles.
- `core/vidrio.dart:128` — [Nav] `altoBarra` = `padding.top + BarraPivot.alto` (72), correcto.
- `core/flotante.dart` — [Nav] `BarraPivot` correcto; `Tooltip`/`IconoFlotante`/`AccionRedonda` implementados.
- `eventos/widgets_comunes.dart:261` — [Fade] `Color(0x00000000)/Color(0xFF000000)` sueltos en un `ShaderMask` de fade (fuera de `tema.dart`; menor).
- `core/intro.dart:75` — [Fade] `Color(0x00000000)` suelto (statusBarColor; menor).
- `core/tour.dart:310` — [Card] `BorderRadius.circular(3)` con número (puntos del tour; menor).
- `pivots/formas_pago_screen.dart:320` — [Campo] `InputDecoration(border: InputBorder.none, isDense: true)`: campo que no sigue el patrón del tema.
- `pivots/formas_pago_screen.dart:540/545` — [Campo] `InputDecoration(isDense: true)` suelto.

---

## Top de inconsistencias (corregir primero)

1. `core/tema.dart:593` — FAB rectangular (radio 20) en toda la app; debe ser pill (radio 100 %).
2. `coach/coach_screen.dart:2097` — «Nueva nota» abre `abrirHoja` con `TextField` + dictado: la única hoja con teclado clara; pasar a `abrirFormulario`.
3. `core/tema.dart` — `FilledButton.tonal/tonalIcon` usa `p.suave` (informativa) en vez de `secundaria`: inconsistencia de color en ~20 pantallas.
4. Botones «crear» con `OutlinedButton.icon styleFrom(48)` en vez de `BotonCrear` (`tesoreria_screen.dart:642`, `pago_coaches_screen.dart:607`, `cobros_programados_screen.dart:119`).
5. `EstiloBoton.principal` duplicado inline (`crear_tarea_screen.dart:840`, `tesoreria_screen.dart:1370/3439`, `reserva_screen.dart:1281`, `avisos_obligatorios.dart:342/348`).
6. Altos de botón 52 sueltos (`tarea_screen.dart:240`, `gestionar_reserva.dart:261…`, `marcador_screen.dart:493/1188/1448`, `deuda_screen.dart:125`).
7. `ajustes/ajustes_screen.dart:303` — Mi perfil con padding superior `8 + padding.top` (contenido detrás de la pill del buscador).
8. `coach/entrenamiento_screen.dart:477` — Progreso con padding superior `8 + padding.top`.
9. Skeletons ausentes en pantallas de carga completas: `registrar_pago_screen.dart:380/430`, `persona_screen.dart:1166/1304`, `coach_screen.dart:2864/2883`, `marcador_screen.dart:74/1422`.
10. Skeletons ausentes en pantallas de carga completas: `encuentro.dart:411/1775`, `partido.dart:667`, `partido_juego.dart:300`, `cursos_screen.dart:663`, `crear_social_screen.dart:840`.
11. Skeletons ausentes en fiestas/amigo secreto: `social_vista.dart:158/1236`, `social_evento.dart:884`, `social_juego_screen.dart:188`, `formas_pago_screen.dart:427`.
12. Diálogos con `TextField` que deberían ser `abrirFormulario`: `bandeja_screen.dart:488`, `tesoreria_screen.dart:1041`, `editores_liga.dart:174`, `categorias_screen.dart:2103`, `inventario_screen.dart:695/740/787`, `habilidades_screen.dart:583`.
13. Títulos con peso inconsistente (`w700` vs `w800`): `directorio_screen.dart:36`, `coach_screen.dart:60`, `componentes.dart:193`, `social_juego_screen.dart:173`.
14. Duraciones de animación literales en vez de `Movimiento` (`desglose_screen.dart:149`, `timeline_screen.dart:657`, `calendario_panel.dart:104`, `equipo_screen.dart:298`, `reserva_screen.dart:1207`, `pago_coaches_screen.dart:569`).
15. Aire de abajo manual (`N + padding.bottom`) en lugar de `aireAbajo` en varias subsecciones (`tarea_screen.dart:144`, `tareas_archivadas_screen.dart:209`, `directorio_screen.dart:734`, `persona_screen.dart:164`, `equipo_screen.dart:734`).
16. `eventos/video_screen.dart:62` — último `AppBar` suelto (alto 56, título sin pill) fuera de `BarraPivot`.
17. `pivots/formas_pago_screen.dart:320/540/545` — `InputDecoration` con `border: none` / `isDense` fuera del patrón.
18. Comentarios desactualizados de medidas («barra de 68» en `detalle_screen.dart:538`, «pills de 52» histórico) que inducen a error.
19. `equipo/equipo_screen.dart:1687/1783` — paddings superiores manuales (`32 + padding.top`, `4 + padding.top`) en la vista Liga.
20. FABs `extended` que duplican acción «crear» también como tarjeta/botón (revisar `inventario_screen.dart:488/1068`, `anticipada_screen.dart:241`, `encuentro.dart:433-443`) para consistencia de cuándo aparecen.
