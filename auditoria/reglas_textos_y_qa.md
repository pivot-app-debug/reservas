# Auditoría: textos que dependen de las reglas + QA (solo lectura)

Fecha: 17-12-2026. Agente: au4-reglas-qa. Alcance: `app/lib` (Flutter). No se modificó ningún archivo.

Esto es un listado **para que Claude implemente la lógica**; no se implementa nada acá.

Leyenda de estado:
- **[hecho]** — el texto ya se adapta/u oculta según la regla (para que sepa qué no rehacer).
- **[adaptar]** — falta cambiar el texto según lo que la liga/equipo usa.
- **[ocultar]** — falta ocultar/mostrar la sección entera según la regla.

---

## TAREA A — Textos que dependen de las reglas

### A.1 Pagos / cobro de cuota (regla: la liga o el equipo cobra o no)

| Archivo:línea | Texto / condición | Estado |
|---|---|---|
| `pivots/reglas_liga_screen.dart:425` | Card «Clase gratis de bienvenida» (`id: cupon`, solo `_gestiona`). Habla de «clase gratis para probar» / «si cancela…». Solo aplica si la liga cobra por clase. | [ocultar si no cobra por clase] |
| `pivots/reglas_liga_screen.dart:418` | Card «Meses sin cobro» (`id: sinCobro`, se muestra siempre). Habla de cuota y clases que no se cobran. | [ocultar si no cobra] |
| `pivots/reglas_liga_screen.dart:394-401` | Card «Si alguien debe» (`id: deuda`). La opción `no` dice «solo se aplican las clases de gracia de cada equipo»; todo el bloque presupone cobro/deuda. | [adaptar si no cobra] |
| `pivots/reglas_liga_screen.dart:887` | «Quitar la recompensa por pagar a tiempo» (en `_quitables`). | [hecho: condicionado a recompensa activa] |
| `pivots/categorias_screen.dart:1650` | BannerAyuda «¿Cómo se paga en $_nombre?» + sección `PAGOS`. `textoCobroEquipo` ya adapta el texto, pero la sección entera (banner + fila «Cobros» línea 1678) se muestra aunque el equipo esté en `sin_cobro`. | [adaptar/ocultar sección si sin_cobro] |
| `pivots/categorias_screen.dart:1671-1675` | «Premio por pagar a tiempo…» dentro del banner PAGOS. | [hecho: `porMes && recompensa`] |
| `pivots/categorias_screen.dart:1707-1718` | Fila «Pago al equipo técnico» (área finanzas). Ya distingue `sin_cobro` (monto por entrenamiento) vs «% de lo que paga». | [hecho parcial] |
| `equipo/persona_screen.dart:970-986` | Filas «Registrar pago» y «No paga un mes». | [hecho: `!p.exentaCuota && !sinCobro`] |
| `equipo/persona_screen.dart:684-689` | Diálogo pasar/quitar «Personal de liga»: «a pagar cuota» condicionado por `pagaCuota`. | [hecho] |
| `ajustes/ajustes_screen.dart:321` | Fila de Mi perfil «Tienes la cuota pendiente» / «Recibos, reservas y cuota». | [hecho: `PagosScreen.tieneAlgo`] |
| `ajustes/pagos_screen.dart:334-341` | Estado «Debes la cuota» / «No pagas cuota mensual» / «Pagas por clase». | [hecho] |
| `equipo/registrar_pago_screen.dart:50-54` | El tipo (mensual/clase) según el modo de cobro. | [hecho] |
| `equipo/equipo_screen.dart:783` | Subtítulo fijo de la fila Reglas: «Cuota, puntos, equipos y premios». Menciona cuota/puntos/premios aunque la liga no los use. | [adaptar] |
| `equipo/equipo_screen.dart:1014` | «Quien acompaña a la liga sin jugar ni pagar cuota aparecerá aquí.» | [adaptar si no cobra] |
| `eventos/anticipada_screen.dart:846` | «Necesitas tu cuota al día o una clase reservada» (limita «Asistiré»). | [adaptar/ocultar si no cobra] |
| `core/config_liga.dart:90-94` | `recompensaPago` por defecto `{'activa': true, 'puntos': 1, …}`: asume que hay premio por pagar a tiempo. Ligado a «crear liga sin reglas asumidas». | [dato a revisar con crear liga] |
| `liga/crear_liga_screen.dart:1486-1490` | Wizard recompensas: «Al hacer el pago mensual hasta el día…» / «Solo si hay pago mensual». | [hecho: condicionado a `cobra`] |

### A.2 Puntos (regla: la liga usa o no puntos por asistencia)

| Archivo:línea | Texto / condición | Estado |
|---|---|---|
| `pivots/reglas_liga_screen.dart:482-487` | Card «Puntos de otras personas» (`id: privacidad`, se muestra siempre). Habla de «puntos». | [ocultar si no usa puntos] |
| `pivots/reglas_liga_screen.dart:434-444` | Card «Racha de asistencia» («suma punto extra»). Racha ya es desactivable. | [hecho parcial: desactivable] |
| `pivots/reglas_liga_screen.dart:489-505` | Card «Personal de liga» («suma puntos por asistencia»). | [hecho: `periodoActivo(personalPuntos)`] |
| `pivots/categorias_screen.dart:1836-1841` | BannerAyuda «¿Cómo se ganan puntos y premios en $_nombre?» (sección PUNTOS Y CLASES, siempre). | [adaptar: «no se usan puntos» si no hay] |
| `pivots/categorias_screen.dart:1861-1879` | Fila «Puntos por asistencia» (`editarPuntosEquipo`), siempre en PUNTOS Y CLASES. | [adaptar si no usa puntos] |
| `pivots/categorias_screen.dart:1882-1891` | Fila «Qué cuenta como clase», siempre en PUNTOS Y CLASES. | [adaptar: no aplica sin puntos] |
| `pivots/categorias_screen.dart:1540-1556` | `_tuCasoMes` y casos («te faltan X puntos», etc.). | [adaptar] |
| `equipo/equipo_screen.dart:783` | «Cuota, puntos, equipos y premios» (mismo de A.1). | [adaptar] |
| `equipo/persona_screen.dart:688` | Diálogo Personal de liga: «no suma puntos». | [adaptar si no usa puntos] |
| `equipo/persona_screen.dart:993` | Subtítulo «Asistencias externas»: «Suman puntos de asistencia». El ternario solo distingue `personalLiga`. | [adaptar si no usa puntos] |
| `equipo/persona_screen.dart:1118` | «Se le restan los puntos de asistencia de ese mes.» (borrar externa). | [adaptar] |
| `core/aviso_cambio_equipo.dart:29,46` | Aviso de cambio de equipo: «X de Y puntos», «Tus asistencias y puntos ya ganados no cambian.» | [adaptar si no usa puntos] |
| `tareas/tareas_screen.dart:367-375` y `tareas/crear_tarea_screen.dart:224-225` | Tareas: «suman puntos a quien las hace», «Los puntos se suman al aprobarla». Las tareas siempre dan puntos aunque la liga no use puntos por asistencia. | [decidir con Victor si los puntos de tareas son independientes] |
| `equipo/estadisticas.dart:552` | Estado vacío de estadísticas: «Si en tu equipo se ganan puntos o hay eventos…». | [hecho: ya lo contempla] |

### A.3 Recompensas

| Archivo:línea | Texto / condición | Estado |
|---|---|---|
| `pivots/recompensas_screen.dart:206-208` | «Pagar a tiempo: quien paga la cuota hasta el día límite recibe lo que elijas.» | [contexto recompensas] |
| `pivots/recompensas_screen.dart:358-359` | «Quien paga la cuota del mes hasta el día $dia recibe…». | [adaptar si no cobra] |
| `pivots/reglas_liga_screen.dart:122,141-144` | Título «Recompensas» y `_hayRecompensas` que detecta la frase del servidor. | [hecho] |
| `pivots/categorias_screen.dart:1743-1761` | Fila «Recompensa por pagar a tiempo» (`porMes`). | [hecho] |
| `liga/crear_liga_screen.dart:1533` | «Las recompensas se pueden cambiar o sumar después en Ajustes de la liga, en Recompensas.» | [contexto] |

### A.4 Equipamiento / préstamo (regla: la liga presta o no equipamiento)

| Archivo:línea | Texto / condición | Estado |
|---|---|---|
| `ajustes/ajustes_screen.dart:362-368` | Fila de Mi perfil «Equipamiento» / «Solicita equipamiento de emergencia»; se oculta si la liga no presta (`_filaEmergencia`). | [hecho] |
| `ajustes/ajustes_screen.dart:204-226` | No abre un asistente vacío si no hay listas de equipamiento. | [hecho] |
| `equipo/equipo_screen.dart:175` + `equipo_screen.dart:1577` | Sección Inventario (buscador) según `InventarioScreen.visiblePara`. | [hecho] |
| `equipo/inventario_screen.dart:40-62` | `_textoPagoEquipamiento`: adapta «no se cobra aparte» según si cobra por clase, por mes o nada. | [hecho] |
| `equipo/inventario_screen.dart:179-186` | «Se presta / No se presta / Solo en casos excepcionales» según `repo.reglaPrestamo`. | [hecho] |
| `equipo/inventario_screen.dart:192-202` | Card «Cómo pedir equipamiento» (no-Pivot): incluye el paso de pago solo si cobra. | [hecho] |
| `equipo/inventario_screen.dart:1442-1445` | **Card «Reglas de préstamo»** (`ReglasPrestamoScreen`): título «Cómo funcionan las reglas», texto «Sin reglas, el equipamiento se presta solo en casos excepcionales» y paso de pago solo si `_textoPagoEquipamiento` devuelve algo. | [hecho: ya adaptada a cobro] |
| `equipo/inventario_screen.dart:215-216` | Atajo «Pedir equipamiento» solo si `reglaPrestamo != 'no'` y tiene equipo propio. | [hecho] |
| `pivots/categorias_screen.dart:1820-1828` | Fila «Préstamo de equipamiento» (reglas de equipo): se ve si `_hayPrestamo` o gestiona. | [hecho/adaptar] |
| `pivots/categorias_screen.dart:1768-1779` | BannerAyuda «¿Qué equipamiento necesita $_nombre?» (equipamiento propio / curso / préstamo). | [contexto] |
| `equipo/datos_screens.dart:355` | «Tu liga todavía no presta equipamiento para entrenar.» | [hecho] |
| `reservas/reserva_screen.dart:451` | «Tu liga no presta equipamiento para entrenar.» | [hecho] |

### A.5 Viajes / fondos de viaje

| Archivo:línea | Texto / condición | Estado |
|---|---|---|
| `equipo/persona_screen.dart:887-897` | «Recibe fondos de viaje» en la ficha: solo si el equipo `califica_fondos_viaje` o personal con `personalFondos`. | [hecho] |
| `pivots/reglas_liga_screen.dart:495-503` | «Personal de liga … fondos de viaje» (`periodoActivo`). | [hecho] |
| `finanzas/tesoreria_screen.dart:2688-2701` | Card «¿Cómo funcionan los fondos de viaje?» (FondosViajeScreen, Finanzas). | [contexto Pivots finanzas] |
| `pivots/categorias_screen.dart:1904-1908` | Paso «Fondos de viaje» del banner de toda la liga: solo si `califica_fondos_viaje`. | [hecho] |
| `pivots/categorias_screen.dart:1918-1924` | Fila «Fondos de viaje» (DE TODA LA LIGA, área finanzas). | [contexto] |
| — | Pendiente de Claude: interruptor de liga/equipo para repartir fondos y que «recibe fondos de viaje» solo aparezca si está activado (ver `REPARTO_BETA.md`). | [pendiente] |

### A.6 Ausencias / estados

| Archivo:línea | Texto / condición | Estado |
|---|---|---|
| `eventos/anticipada.dart:42-56` | `MotivoAusencia.todos`: textos de ausencia ya neutros («Tu equipo no cambia durante el viaje», etc.). | [hecho] |
| `eventos/anticipada_screen.dart:846` | «Necesitas tu cuota al día o una clase reservada» (límite de «Asistiré»). | [adaptar si no cobra] |
| `pivots/cobro_equipo_screen.dart:681-686` | `estadosEditables`: «Lesionadx siempre deja de pagar la cuota mientras dure.». | [adaptar si no cobra] |
| `pivots/cobro_equipo_screen.dart:763` | Paso del banner Estados: «Lesionadx siempre deja de pagar la cuota mientras dure.». | [adaptar si no cobra] |
| `equipo/persona_screen.dart:654-656` | BannerAyuda de estados en la ficha: ya distingue si hay o no reglas de subir/bajar. | [hecho] |
| `equipo/persona_screen.dart:840` | «Equipo congelado: no sube ni baja mientras dure…». | [adaptar si no hay subir/bajar] |

### A.7 Subir / bajar de equipo

| Archivo:línea | Texto / condición | Estado |
|---|---|---|
| `equipo/persona_screen.dart:307-323` | `_ligaConReglasDeEquipo`: detecta si algún equipo pide clases/puntos/curso/equipamiento. | [hecho] |
| `equipo/persona_screen.dart:477-493` | Selector «Automático» / «Fijo en X» / «En X»: ya condicionado a `conReglas`. | [hecho] |
| `equipo/persona_screen.dart:615` y `:732` | `tiers.isEmpty \|\| _ligaConReglasDeEquipo(...)`: asume «con reglas» si los equipos aún no cargaron (ver QA-12). | [hecho, con caso borde] |
| `pivots/categorias_screen.dart:1580-1606` | BannerAyuda «Cómo se sube o baja de $_nombre» (solo si no es equipo piso). | [contexto] |
| `pivots/categorias_screen.dart:2709` | Wizard de crear equipo: «Lo que pide el equipo para permanecer en él o para subir…». | [contexto: entra en la opción B de crear liga] |
| `core/aviso_cambio_equipo.dart:29,46` | Aviso de cambio de equipo (menciona puntos). | [adaptar si no usa puntos] |
| `pivots/reglas_liga_screen.dart:1580-1720` | Tarjeta «Cuándo se aplican los cambios de equipo». | [contexto] |

---

## TAREA B — QA (bugs obvios, sin corregir)

### Finanzas
1. `equipo/registrar_pago_screen.dart:54` — `late var _tipo = _conMensual ? 'mensual' : (_conClase ? 'clase' : 'mensual')`: si el equipo estuviera en `sin_cobro` (ni mensual ni clase), cae a «mensual» y mostraría la lista de meses; hoy no se abre en ese caso, pero el default esconde el caso. 
2. `equipo/registrar_pago_screen.dart:315` — medios de pago fijos `['Efectivo', 'De Una', 'Transferencia']`: ignora `ConfigLiga.mediosActivos` (las formas de pago que la liga configuró) y «De Una» aparece siempre aunque la liga no lo use.
3. `finanzas/tesoreria_screen.dart:2109` y `:3481` — el tipo `'prestamo'` está definido dos veces con subtítulos distintos («Sale de una cuenta y queda debiéndola.» vs «Le prestamos plata del equipo»). Texto duplicado/inconsistente.

### Reglas
4. `pivots/reglas_liga_screen.dart:142-144` — `_hayRecompensas` compara contra la cadena exacta `'La liga no tiene recompensas por ahora.'`; si el servidor cambia el texto, la pill/estado «Recompensas» se rompe (acoplamiento frágil).
5. `pivots/reglas_liga_screen.dart:116` — `_tipoRegla` mete `'tecnico'` y `'cuentas'` dentro del filtro «Equipos»; son temas distintos y el filtro queda confuso.
6. `pivots/reglas_liga_screen.dart:306` — subtítulo del resumen de Pivots «Quiénes vienen y qué equipamiento llevar»: «equipamiento llevar» se puede confundir con la regla de préstamo de equipamiento (acá es «qué llevar al evento»).

### Qué llevar
7. `eventos/social/que_lleva_calculo.dart:166-168` — `_normal()` recorta una «e» final a cualquier palabra de más de 4 letras («leche»→«lech», «café»→«caf»), lo que puede romper el reconocimiento de rendimientos (`rendimientoDe`).
8. `eventos/social/que_lleva_calculo.dart:45-48` — `cuotaSeccionLibre` divide 1/n entre las secciones **con meta** cuando las hay; si hay pocas secciones con meta y muchas libres, anotarse en varias libres puede sumar más del 100 % (el `.clamp(0,1)` solo se aplica al final en `parteDeUsuario`/`miParte`).

### Notificaciones
9. `ajustes/notificaciones_screen.dart:337` — los avisos sin entrada en `_prefs` cuentan como activos; cualquier tipo nuevo del servidor queda **encendido por defecto** sin que la persona lo elija.
10. `ajustes/notificaciones_screen.dart:201` — `mias = s.areasPivot.isEmpty ? areasPivot.keys.toList() : s.areasPivot`: un Pivot **sin áreas asignadas** ve los avisos de todas las áreas, en vez de ninguno.

### Ficha de persona
11. `equipo/persona_screen.dart:615` y `:732` — `tiers.isEmpty || _ligaConReglasDeEquipo(...)`: si los equipos todavía no cargaron (`isEmpty`), se asume que hay reglas y se muestra «Automático · ahora en X» un instante (default invertido mientras carga).
12. `equipo/persona_screen.dart:993` — «Asistencias externas» dice «Suman puntos de asistencia» aunque la liga no use puntos (el ternario solo distingue `personalLiga`).
13. `equipo/persona_screen.dart:688` — el diálogo de Personal de liga dice «no suma puntos» aunque la liga no use puntos.
14. `equipo/persona_screen.dart:258` — prefijo telefónico por defecto `'593'` (Ecuador) si la persona no tiene prefijo, sin mirar el país de la liga (`ConfigLiga.pais`).

### TODO / FIXME
No hay `TODO`/`FIXME` reales: «TODO EL REGLAMENTO» (`reglamento_screen.dart:367`) es un título y «TODOS los colores…» (`core/tema.dart:9`) es un comentario.

---

## Resumen para Claude

- Textos de **pagos/cobro**: 17 · **puntos**: 14 · **recompensas**: 5 · **equipamiento/préstamo**: 12 · **viajes/fondos**: 6 · **ausencias**: 6 · **subir/bajar**: 7.
- Hallazgos de **QA**: 14.
- Ejemplos: (1) `equipo/equipo_screen.dart:783` «Cuota, puntos, equipos y premios» fijo aunque la liga no cobre ni use puntos; (2) `pivots/reglas_liga_screen.dart:418/425` las cards «Meses sin cobro» y «Clase gratis de bienvenida» se muestran sin importar si la liga cobra; (3) `equipo/persona_screen.dart:615/732` asume «Automático» mientras los equipos no cargaron (QA-11).
