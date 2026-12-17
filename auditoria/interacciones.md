# Auditoría de interacciones — Pivot

Inventario de pantallas y patrones para el QA de interacciones. Solo lectura de código; referencias `archivo:línea`. Generado 2026-12-17.

---

## 1. Filtros

`BotonFiltros` y `HojaFiltros` viven en `core/filtros.dart`. Hay **8 botones de filtro** en la app; **7 abren bottom sheet** (`abrirHoja` → `HojaFiltros`) y **1 muestra los filtros inline**.

| Botón | Pantalla | Qué hace | Hoja |
|---|---|---|---|
| `tareas_screen.dart:266` | Tareas | `_abrirFiltros()` → `abrirHoja` en `:528` | ✅ bottom sheet |
| `tesoreria_screen.dart:1613` | Finanzas › Ver movimientos | `_abrirFiltros()` → `abrirHoja` en `:1490` | ✅ bottom sheet |
| `equipo_screen.dart:524` | Liga | `_abrirFiltros()` → `abrirHoja` en `:981` | ✅ bottom sheet |
| `categorias_screen.dart:964` | Historial de cambios | `_abrirFiltrosHistorial()` → `abrirHoja` en `:919` | ✅ bottom sheet |
| `reglas_liga_screen.dart:1321` | Reglas | `_abrirFiltrosReglas()` → `abrirHoja` en `:1451` | ✅ bottom sheet |
| `timeline_screen.dart:1167` | Calendario (pestaña Calendario) | `_abrirFiltros()` → `abrirHoja` en `:1283` | ✅ bottom sheet |
| `timeline_screen.dart:1144` | Calendario (pestaña Tareas) | delega en `_kTareasPestana…abrirFiltros()` → `abrirHoja` de Tareas | ✅ bottom sheet |
| `tareas_archivadas_screen.dart:180` | Tareas archivadas | toggle `_filtrosAbiertos` → panel `Plegable` debajo del buscador (`:219-222`, `_panelFiltros` `:277`) | ❌ **inline** |

**No abren bottom sheet:**
- `tareas_archivadas_screen.dart:180` — los filtros se despliegan "abajo"/inline bajo el buscador (patrón distinto al resto; decidido así el 2026-12-15 pero inconsistente con las otras 7 pantallas).
- `coach_screen.dart:1233-1248` — "Sugeridas para evaluar" usa una fila horizontal de `ChipFiltro` (nivel/equipo/vienen) inline. No es un `BotonFiltros`; es un carrusel de chips (patrón legítimo de `DISENO.md`, no cuenta como filtro a unificar).

---

## 2. Teclados que tapan botones

Formularios con `TextField` y un botón de confirmar **al final del scroll**, que **no** usan `BarraAbajo` ni `viewInsets`. El teclado tapa el botón.

- **`finanzas/planes_screen.dart:437`** — `ListView` con `TextField` de nombre (`:347`) y precio (`:375`); «Guardar» al final del scroll. Sin `bottomNavigationBar` ni `viewInsets`.
- **`pivots/recompensas_screen.dart:448`** — `ListView` con `TextField` «Saldo a favor / Monto» (`:433`); «Guardar» al final. Sin `bottomNavigationBar` ni `viewInsets`.
- **`ajustes/pedir_plan_screen.dart:103`** — `ListView` con `TextField` de monto (`:74`) y nota (`:96`); «Enviar pedido» al final. Sin `bottomNavigationBar` ni `viewInsets`.
- **`ajustes/comentarios.dart:96`** — `ListView` con `TextField` (`:86`); «Enviar por WhatsApp» (`:96`) y «Enviar por correo» (`:103`) al final. Sin `bottomNavigationBar` ni `viewInsets`.

Correctos (ya usan `BarraAbajo` o `viewInsets`, no tocar): `crear_tarea_screen.dart:838`, `gestionar_reserva.dart:516`, `registrar_pago_screen.dart:355`, `tesoreria_screen.dart:1361` y `:3435`, `habilidades_screen.dart:1460` y `:1629`, `datos_screens.dart:406`, `identidad_screen.dart:434`, `armar_plan_screen.dart:281`, `prueba_en_vivo.dart:233`, `pago_coaches_screen.dart:87` y `:199`, `cobros_programados_screen.dart:77`, `encuentro.dart` (varios `viewInsets`), `social_widgets.dart:431`, `pistas_screen.dart:176`, y todo lo que usa `abrirFormulario`/`Asistente` (`componentes.dart:504`, `asistente.dart:116`).

---

## 3. Ruedas vs huesos (`Esqueleto`)

`CircularProgressIndicator` en pantalla/lista en lugar de `Esqueleto` (los de 16-22 px dentro de botones/filas no cuentan).

Pantalla completa (deberían ser `Esqueleto`):
- `cursos/cursos_screen.dart:663`
- `marcador/marcador_screen.dart:74` y `:1422`
- `reglamento/reglamento_screen.dart:190`
- `equipo/inventario_asistentes.dart:857`
- `equipo/cosas_para_llevar.dart:137`
- `equipo/persona_screen.dart:1304`
- `eventos/encuentro.dart:411` y `:1775`
- `eventos/partido.dart:667`
- `eventos/partido_juego.dart:300`
- `coach/coach_screen.dart:2864` y `:2883`
- `eventos/social/crear_social_screen.dart:840`
- `eventos/social/social_juego_screen.dart:188`

Carga inline de una lista/selector (rueda en lugar de esqueleto de filas):
- `equipo/persona_screen.dart:1166` (asistencias externas)
- `equipo/registrar_pago_screen.dart:380` (meses) y `:430` (clases)
- `eventos/social/social_vista.dart:158` y `:1236`

Overlay/modal (rueda, no es lista; menos crítico):
- `eventos/social/social_evento.dart:884` (diálogo de carga al entrar a editar)
- `pivots/formas_pago_screen.dart:427` (overlay mientras sube)

---

## 4. Transiciones / cortes

La app está bastante disciplinada: `AnimatedSwitcher`/`AnimatedSize`/`Movimiento` se usan en más de 1000 sitios, incluidos los cambios de pestaña (`timeline_screen.dart:1125`, `equipo_screen.dart:396`/`:540`), el calendario que se abre/cierra (`timeline_screen.dart:195` `_calCtrl`) y las secciones fijas (`coach_screen.dart:582` `ContenidoDesplegable`). Cortes puntuales que quedan:

- **`eventos/detalle_screen.dart:616-622`** — `_tuAsistencia` se intercambia con `SizedBox.shrink()` (y viceversa) dentro de un `ValueListenableBuilder` cuando cambia `partidosConPostulacion`, **sin** `AnimatedSwitcher`. Monta/desmonta de golpe.
- **`coach/coach_screen.dart:2170-2172`** y **`:2286-2287`** — grupos/niveles de logros que desaparecen de la lista con `const SizedBox.shrink()` sin animación cuando se reconstruye la lista (patrón `else if … SizedBox.shrink()` que aparece/desaparece según datos).
- Mismo patrón de `? const SizedBox.shrink()` sin animación al cambiar de estado (revisar al unificar): `eventos/social/social_evento.dart:532`, `eventos/social/social_piezas.dart:470`, `equipo/funciones_tecnicas.dart:31`.

---

## 5. Cacheo

La capa de red (`core/api.dart`) guarda lecturas **solo como respaldo sin conexión** (`_lecturasGuardadas`, `:65-71`, vida 14 días): `socialGet`, `getCoach`, `getFichaDeportiva`, `getPlanEvento`, `getHabilidades`, `getCursos`, `getTiers`, `coachPruebas`, `reglasLiga`, `getReglasLiga`, etc. **No** cachea en memoria para evitar repetir pedidos al reabrir una sección.

**Se pide al servidor cada vez que se abre (podría cachearse):**
- **`liga/directorio_screen.dart:97-99`** — «Ligas en Pivot»: `getDirectorioLigas` en cada `initState`. No está en `_lecturasGuardadas`.
- **`ajustes/mis_ligas.dart:43-45`** — «Mis ligas»: `sesion.misLigas()` (POST `misLigas`, `sesion.dart:624`) en cada apertura. No se cachea.
- **`liga/directorio_screen.dart:366`** — logos de las ligas con `NetworkImage` (solo caché en memoria de Flutter, **sin** disco).
- **`eventos/encuentro.dart:1003`** — logos de ligas invitadas con `NetworkImage` (sin disco).
- **`equipo/inventario_screen.dart:603,732,904,968`** — fotos de inventario con `Image.network` (sin disco).
- **`pivots/formas_pago_screen.dart:36`** — logos de medios de pago con `Image.network` (sin disco).
- **`eventos/social/social_piezas.dart:147,215`** — portada de fiesta con `Image.network` (sin disco).
- **`cursos/cursos_screen.dart:1068`** — foto del curso con `NetworkImage` (sin disco).

**Ya con caché / precarga (correcto):**
- `eventos/widgets_comunes.dart:36` — `AvatarPersona` usa `CachedNetworkImage` (disco).
- `pivots/categorias_screen.dart:249` — `CachedNetworkImage`.
- `equipo/equipo_repo.dart:214-228` — `precargarImagenes()` precarga fotos de personas y logos de equipos con `CachedNetworkImageProvider` al iniciar sesión (patrón a copiar en directorio/encuentro/inventario).
- `equipo/equipo_screen.dart:81` `precargarLiga` (áreas, atajos, imágenes); más `precargar` en `ajustes_screen.dart:247-258`, `PlanEnEvento.precargar`, `HabilidadesEnLinea.precargar`, `NotificacionesScreen.precargar`, `PagosScreen.precargar`, etc.
- **Ciudades y países ya son locales**: `core/ciudades.dart` y `core/paises_datos.dart` (datos embebidos, sin pedido al servidor). No hace falta cachearlos.

---

## Top de correcciones

1. **Teclado tapa «Guardar»/«Enviar»** en 4 pantallas: `planes_screen.dart:437`, `recompensas_screen.dart:448`, `pedir_plan_screen.dart:103`, `comentarios.dart:96`. Pasar el botón a `BarraAbajo` (con `viewInsets`) como en `crear_tarea_screen.dart:838`.
2. **Cachear el directorio**: `getDirectorioLigas` (`directorio_screen.dart:97`) y `misLigas` (`sesion.dart:624`) se piden cada apertura; agregarlos a `_lecturasGuardadas` o cachearlos en memoria.
3. **Logos sin disco**: usar `CachedNetworkImage`/`CachedNetworkImageProvider` en `directorio_screen.dart:366`, `encuentro.dart:1003`, `inventario_screen.dart:603`, `formas_pago_screen.dart:36`, `social_piezas.dart:147`, `cursos_screen.dart:1068` (copiar `precargarImagenes` de `equipo_repo.dart:214`).
4. **Ruedas → `Esqueleto`** en pantallas completas: `cursos_screen.dart:663`, `marcador_screen.dart:74`/`:1422`, `reglamento_screen.dart:190`, `partido.dart:667`, `partido_juego.dart:300`, `encuentro.dart:411`/`:1775`, `coach_screen.dart:2864`/`:2883`, `crear_social_screen.dart:840`, `social_juego_screen.dart:188`, `inventario_asistentes.dart:857`, `cosas_para_llevar.dart:137`.
5. **Ruedas → esqueleto de filas** en cargas inline: `persona_screen.dart:1166`, `registrar_pago_screen.dart:380`/`:430`, `social_vista.dart:158`/`:1236`.
6. **Unificar filtros de Tareas archivadas**: `tareas_archivadas_screen.dart:180` abre inline; llevarlo a `HojaFiltros`/`abrirHoja` como las otras 7 pantallas (o documentar la excepción como regla).
7. **Corte al alternar «Tu asistencia»**: `detalle_screen.dart:616-622` — envolver el swap en `AnimatedSwitcher`.
8. **Logros que desaparecen de golpe**: `coach_screen.dart:2170-2172` y `:2286-2287` — animar la aparición/desaparición con `AnimatedSize`/`AnimatedSwitcher`.
9. **Revisar `? const SizedBox.shrink()` sin animación** en cambios de estado: `social_evento.dart:532`, `social_piezas.dart:470`, `funciones_tecnicas.dart:31`.
10. **Modal de carga** `social_evento.dart:884` (rueda en diálogo al entrar a editar) — evaluar un esqueleto o el loader de Pivot.
11. **Comprobantes/imágenes** con `Image.network` en `bandeja_screen.dart:1292`/`:1303` y `tesoreria_screen.dart:2450` — sin caché de disco (opcional, son vistas puntuales).
12. **Verificación con test de scroll** para los 4 formularios del punto 1 (patrón `navegacion_global_test.dart`), antes de marcarlos corregidos.
