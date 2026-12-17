# Auditoría de permisos y roles (solo lectura)

Fecha: 17-12-2026. Agente: a4-audit-permisos. Alcance: `app/lib/` y el servidor (`supabase/functions/api/index.ts`, `social.ts`, `coach_estadisticas.ts`). No se modificó código ni tests.

Nota: otros agentes están editando el working tree al mismo tiempo. Los números de línea son los que había al momento de esta auditoría y pueden moverse.

En este checkout no existen `partidos_screen.dart`, `resultados_screen.dart`, `partido_screen.dart` ni la carpeta `stats/`. La carpeta `social/` sí existe en `app/lib/eventos/social/`. Los equivalentes revisados son `partido.dart`, `partido_juego.dart`, `encuentro.dart`, `detalle_screen.dart`, `equipo/estadisticas.dart`, `coach/estadisticas_*.dart` y `eventos/social/`.

---

## Resumen

Hay cinco cosas que hoy se llaman "rol" o "tipo de persona", pero no son cinco roles excluyentes:

1. **Pivot** (tabla `admins` + `adminToken`), con áreas configurables.
2. **Personal técnico** (`coaches.estado = 'aprobado'`, en la app `esCoach`).
3. **Personal de liga** (`equipo.personal_liga = true`). No es un rol de administración ni un modo de solo lectura: es una marca de una persona que no juega.
4. **Persona normal** (sesión de `sessions`).
5. **Sin actividad**: no es un rol. Es un grupo calculado con 30 días sin asistencia real; la cuenta sigue teniendo los mismos permisos que una persona normal.

El problema principal es que **la app esconde botones por rol, pero el servidor no siempre lo exige**. En particular:

- La edición de eventos y asistencias que hace la app (`asistencias`, `venues`, `log_asistencias`) pasa por `escrituraDirecta`, que solo pide un `adminToken` válido, **sin mirar el área ni bloquear al Pivot que solo es de fiestas**.
- Partidos, encuentros, marcador y caja **no están asociados a ninguna área** y el servidor deja que cualquier Pivot los use. Además, un coach puede gestionar partidos de cualquier equipo, no solo los suyos.
- Un coach puede usar `adminCoaches` para sumar gente al equipo técnico y para cambiar equipos, incluidos los propios (puede terminar viendo todos los equipos).
- Las acciones **Personal de liga**, **fondos de viaje**, **deudas**, **comprobantes** y **reactivar evento** no están en el mapa de áreas: cualquier Pivot puede llamarlas aunque no tenga el área de equipo o finanzas.
- Un usuario normal puede consultar por API las estadísticas de cualquier persona, aunque la interfaz le esconda "La liga"; y `getEquipo` le entrega puntos y asistencia de todas las personas.
- **Personal de liga no es de consulta**: puede marcar asistencia, autodeclarar estado, tomar tareas y todo lo demás. Lo único que no puede es estar en partidos y no paga cuota ni suma puntos (salvo que la liga active puntos para personal).

Recomendación general: **sí vale la pena probar por tipo de usuario antes de Play Store**, pero conviene cerrar primero los huecos de servidor que permiten editar o ver más de lo que corresponde. Si no, la prueba en el teléfono puede dar "verde" mientras la API sigue permitiendo lo mismo.

---

## 1. Cómo se decide cada rol y qué marca deja

| Rol o marca | Cómo se identifica | Qué hace hoy |
|---|---|---|
| **Pivot** | Fila en `admins` por correo, más un `adminToken` (`admin_sessions`). Servidor: `_validarAdminToken` (`supabase/functions/api/index.ts:315`) y `_esAdmin` (`:373-379`). App: `_esAdmin` y `adminToken` en `Sesion` (`app/lib/sesion/sesion.dart:42-52`). | `Sesion.esAdmin` es verdadero para cualquier Pivot con al menos un área; **no mira el área**. `tieneArea(a)` sí mira `areasPivot` (`sesion.dart:61`). |
| **Áreas de Pivot** | `admins.areas`. `null` = todas. Lista: `finanzas`, `asistencia`, `equipo`, `salud`, `inventario`, `tareas`, `liga`, `sociales` (`index.ts:338`). `_areasDe` (`:359-366`). | En el servidor una acción está restringida a un área solo si figura en `AREA_DE_ACCION` y llega `adminToken` válido (`:339-356`, `:17651-17658`). Si la acción no está en ese mapa, la compuerta de área no corre. |
| **Pivot solo de fiestas** | `areas = ['sociales']`. `_soloSociales` (`:369-371`). App: `soloSociales` y `esAdmin` (`sesion.dart:44-55`). | En la app se comporta casi como una persona normal, pero con "Crear una fiesta". El servidor lo bloquea solo para herramientas cuyo nombre empieza con `admin`, está en `ACCIONES_SOLO_PIVOTS` o está en `AREA_DE_ACCION` (`:17660-17668`). Varias acciones de partidos, eventos directos y marcador quedan afuera. |
| **Personal técnico** | `coaches.estado = 'aprobado'`. `_coachDe` (`:7642-7648`). App: `esCoach` (`sesion.dart:84-111`). | Ven `Progreso` como Coach, toman asistencia de sus equipos, evalúan, ponen notas, arman planes y ven la ficha deportiva de sus equipos. Los roles `Coach`/`Bench` en `equipo.roles` son etiquetas: la aprobación que da acceso es la de `coaches`. |
| **Personal de liga** | `equipo.personal_liga = true`. Si se marca, el servidor pone `exenta_cuota = true`, `tier_modo = 'fijo'` y lo saca de los cambios de equipo (`index.ts:7830-7838`). | **No es un modo de consulta.** No tiene `adminToken` ni es coach; usa la app como una persona normal. No se le cobra cuota, no suma puntos (por defecto), no cambia de equipo y no aparece en postulaciones de partidos (`_personasPartido`, `:6607-6612`). Sí puede marcar asistencia en eventos, autodeclarar estado, tomar tareas, mandar mensajes y editar su ficha. |
| **Persona normal** | Sesión en `sessions`, validada por `_validarToken` (`:295-301`). | Ve el calendario, se anota y responde; ve Liga, Reglas, Tareas, Inventario y su Progreso; edita solo su ficha y sus respuestas. |
| **Sin actividad** | No está en el servidor. Se calcula en la app: 30 días sin asistencia real, salvo viaje, lesión o estado con motivo (`app/lib/equipo/equipo_modelos.dart:96-104`). | Permisos idénticos a una persona normal. Aparece en el grupo "Sin actividad" y en "Equipo" se muestra aparte, pero puede seguir usando la app. Una cuenta **archivada** (`eliminado_en`) sí queda fuera del login. |
| **`estado_miembro`** | `estado_miembro` en `equipo`: Activx, Ausente, Lesionadx, Enfermedad, Situación personal, Otro (`index.ts:11860-11861`). | No es un permiso. "Inactivx" en el asistente de ausencias se guarda como estado `Ausente` (`app/lib/eventos/anticipada.dart:44`). Sirve para reglas de cuota, congelamiento y avisos. |
| **`exenta_cuota`** | Marca de pago en `equipo`. | Solo afecta pagos. No da permisos. Se ve solo en la vista admin de `getEquipo` (`index.ts:14208-14217`). |

### Dónde valida el servidor de verdad

- `ACCIONES_SOLO_PIVOTS`: pide sesión de Pivot para una lista corta de acciones (`index.ts:324-332`, `:17648-17650`). No pide área.
- `AREA_DE_ACCION`: pide una de las áreas solo si la acción está en el mapa y el pedido trae `adminToken` (`:339-356`, `:17651-17658`).
- Herramienta de Pivot: bloquea al Pivot solo de fiestas si la acción empieza con `admin`, está en `ACCIONES_SOLO_PIVOTS` o tiene área (`:17660-17668`). **No cubre** acciones como `partidoJuego`, `marcador`, `cajaEncuentro`, `invitacionesTorneo` ni `escrituraDirecta`.
- Muchas acciones repiten `_validarAdminToken` adentro, pero no comprueban el área ni si el evento pertenece al equipo del coach.

**Lo que sí está bien**: las herramientas de administración de personas, equipos, reglas, finanzas e inventario exigen `adminToken` (y las que están en el mapa, su área). Las herramientas de coach exigen un coach aprobado (`_coachDe`), y las evaluaciones, notas, ficha deportiva y asistencia de coach validan que la persona sea de sus equipos (`_puedeVer`, `:7657-7660`; `getFichaDeportiva`, `:8321-8329`). Una persona normal no puede llamar a las acciones `admin*` ni a `coach*`. Los huecos son los que se listan abajo: acciones que no pasan por esas compuertas o que no tienen el alcance correcto.

---

## 2. Matriz por rol y área

Leyenda: **V** = ver; **E** = editar, crear, gestionar o confirmar. "—" = no le corresponde. La matriz muestra lo que pasa hoy, no lo que debería pasar.

| Rol | Partidos y resultados | Entrenamientos y asistencia | Personas y equipos | Reglas | Tareas | Finanzas | Inventario | Eventos y sociales | Ajustes y Pivots | Progreso y estadísticas |
|---|---|---|---|---|---|---|---|---|---|---|
| **Pivot** (con todas las áreas) | **V:** todo el partido, roster y modo partido. **E:** datos del partido, roster, anunciar, cerrar/abrir; estrategia, jams, faltas y cierre; encuentros, caja y marcador. | **V:** todo. **E:** crear, editar, cancelar, reactivar y borrar eventos; tomar y rectificar asistencia; temporadas de descanso; sugeridos. | **V:** todo, incluida ficha de emergencia (si tiene área salud). **E:** ficha, estado, categoría, equipo técnico, personal de liga, archivar/restaurar, cupones. | **V:** todo. **E:** reglas, recompensas, cambios de equipo, equipos y categorías. | **V:** todo. **E:** crear, editar, validar, archivar, recurrentes y asignaciones. | **V:** todo. **E:** tesorería, pagos, cuotas, exenciones, planes, pago a coaches. | **V:** todo. **E:** listas, stock, préstamos y reglas de préstamo. | **V:** todo. **E:** eventos, temporadas, avisos; crear sociales solo con área `sociales`; aprobar sociales. | **V:** todo. **E:** según área: liga para logo/config/comunidad/Pivots; salud para fichas de emergencia y lesiones; etc. | **V:** todo y de todas las personas. |
| **Personal técnico** (coach aprobadx) | **V:** en Coach, sus equipos; en el evento, lo básico. **E:** roster, anunciar, estrategia, jams, faltas y cierre de sus equipos (esperado) y de **cualquier partido** (hueco); marcador de cualquier partido (hueco). | **V:** plan, notas, evaluaciones y ficha deportiva de sus equipos. **E:** asistencia de sus jugadorxs; planes, notas, evaluación, pruebas y feedback; `Habilidades` (catálogo global, por decisión actual). No crea, edita ni cancela eventos. | **V:** sus jugadorxs, la lista de todo el equipo y la lista de Pivots. **E:** ficha técnica de sus equipos; sumar gente y cambiar equipos en el equipo técnico (`adminCoaches`); no edita la ficha personal de otra persona. | **V:** sí. **E:** no. | **V:** sí. **E:** puede tomar y proponer tareas, no gestionarlas. | **V:** solo lo propio (`getMiPagoCoach`). **E:** no. | **V:** sí. **E:** pide préstamos; no edita listas ni stock. | **V:** sí. **E:** toma asistencia; no crea ni edita sociales (salvo que también sea Pivot con área). | **E:** no. | **V:** su ficha; en Progreso, "La liga" ve a todas las personas no marcadas como personal de liga (jugadorxs y equipo técnico), no solo las de sus equipos. |
| **Personal de liga** | **V:** sí. **E:** no; tampoco se postula (queda fuera de `_personasPartido`). | **V:** sí. **E:** responde "Asistiré"/"No asistiré" como jugadorx; no toma asistencia. | **V:** el directorio; **E:** solo su ficha. | **V:** sí. **E:** no. | **V:** sí. **E:** puede tomar/proponer tareas; no las gestiona. | **V:** cuentas públicas y lo propio. **E:** no. | **V:** sí. **E:** pide préstamos; no edita. | **V:** sí. **E:** participa; no crea ni edita. | **V:** la lista de Pivots; **E:** no. | **V:** su asistencia; en Progreso puede ver "La liga" (todas las personas). No puntos si sigue la regla por defecto. |
| **Persona normal** | **V:** sí; se postula y ve el roster cuando se anuncia. **E:** no. | **V:** sí. **E:** responde su asistencia; no toma asistencia. | **V:** el directorio; **E:** solo su ficha. | **V:** sí. **E:** no. | **V:** sí. **E:** puede tomar/proponer tareas; no las gestiona. | **V:** cuentas públicas y lo propio. **E:** no. | **V:** sí. **E:** pide préstamos; no edita. | **V:** sí. **E:** participa; no crea ni edita. | **V:** la lista de Pivots; **E:** no. | **V:** solo "Yo" en la interfaz. Por API puede consultar a otras personas (hueco). |
| **Sin actividad** (30+ días sin asistencia real) | Igual que normal: **V**, se postula si el filtro derivado no lo excluye; no **E**. | Igual que normal. | Igual que normal. | Igual que normal. | Igual que normal. | Igual que normal. | Igual que normal. | Igual que normal. | Igual que normal. | Igual que normal; aparece en el grupo "Sin actividad". |

### Notas de la matriz que importan para el testeo

- **Un Pivot con áreas limitadas no es un Pivot completo, aunque la interfaz se lo muestre.** `Sesion.esAdmin` no mira áreas (`sesion.dart:51`); por eso "Crear un evento", "Tomar asistencia", "Crear un equipo" y las funciones de la ficha aparecen para cualquier Pivot (`timeline_screen.dart:1849`, `:2185`; `detalle_screen.dart:104`, `:593`; `equipo_screen.dart:157`, `:335`; `persona_screen.dart:1361`). Algunas acciones fallan en el servidor por área, pero otras no (ver riesgos).
- **Personal de liga no es de consulta.** No existe un modo de solo lectura para `personal_liga`. Las acciones de escritura de la persona no lo miran; por ejemplo `marcarAsistenciaUsuario` (`index.ts:5520-5539`) y `autodeclararEstado` (`:12100-12147`). Si el objetivo es "solo consulta", hoy falta implementarlo.
- **"Sin actividad" no se puede probar como rol.** Cualquier cuenta con 30 días sin asistencia real cae en ese grupo; la cuenta sigue pudiendo hacer todo lo de una persona normal. Si se quiere que "sin actividad" no pueda postularse ni recibir avisos, eso no está implementado.

---

## 3. Huecos reales, por prioridad

### R1. Alto. Cualquier Pivot puede editar eventos, locales y asistencias por `escrituraDirecta` (aunque no sea de su área)

**Evidencia**

- La app escribe eventos con `_api.restPatch`/`restPost` (`app/lib/eventos/eventos_repo.dart:528-597`, `:756-778`, `:797-870`). Esas llamadas no van a una acción `admin...`; van a `escrituraDirecta` (`app/lib/core/api.dart:192-211`).
- El servidor permite `asistencias`, `venues` y `log_asistencias` a quien tenga cualquier `adminToken` válido (`index.ts:4028`, `:4052-4088`). No consulta `_areasDe`, no consulta `AREA_DE_ACCION` (esa acción no está en el mapa) y no aplica el bloqueo de "solo sociales" (la acción no empieza con `admin`, no está en `ACCIONES_SOLO_PIVOTS` ni tiene área).
- `adminReactivarEvento` tampoco está en el mapa de áreas (`index.ts:2857-2871`); la app lo ofrece a cualquier Pivot (`detalle_screen.dart`, menú de administración).
- `adminGuardarTemporadaDescanso` (que borra eventos de un rango) está bajo el área `equipo` (`index.ts:347-349`), no bajo `asistencia`.

**Riesgo concreto**

Un Pivot con solo área `finanzas` o `tareas` puede, desde la interfaz o con una llamada directa, crear o editar locales y eventos, cambiar asistencias y borrar marcas de `log_asistencias`. Un Pivot solo de fiestas puede hacer lo mismo por API aunque la app le esconda los botones. Esto rompe la regla "lo que puede editar un Pivot de asistencia no lo puede editar quien no es de esa área" y también la separación de un Pivot solo de fiestas.

**Arreglo mínimo sugerido**: que `escrituraDirecta` valide el área por tabla (`asistencias`/`venues`/`log_asistencias` = `asistencia`) y que `adminReactivarEvento` figure en esa área. No hace falta tocar la app para cerrar el hueco de servidor.

### R2. Alto. Partidos, encuentros, marcador y caja no tienen área ni alcance de equipo

**Evidencia**

- `_gestorPartido` acepta cualquier `adminToken` o cualquier coach aprobado (`index.ts:6595-6605`). No mira el área del Pivot ni `coach.equipos` contra `partidos.equipo`.
- `adminPartido` y `partidoJuego` usan solo `_gestorPartido` (`index.ts:6693-6694`, `:6788-6790`). No aparecen en `AREA_DE_ACCION` ni en `ACCIONES_SOLO_PIVOTS` (`:324-356`).
- `getPartido` devuelve `puedeGestionar: true` para ese gestor (`:6659`) y una lista de todas las personas que se postularon (`:6664`). La app dibuja toda la gestión según `d.puedeGestionar` (`app/lib/eventos/partido.dart:278`, `:338-375`).
- El botón "Modo partido" envía `adminToken: s.adminToken` y la sesión (`app/lib/eventos/partido_juego.dart:239-245`). Para un Pivot solo de fiestas esa acción pasa el control de `_soloSociales` porque no empieza con `admin`.
- `adminEncuentro` solo pide `adminToken` (`index.ts:7031-7033`), no área. Incluye crear tareas (`:7164-7170`) y cerrar caja con movimientos de dinero (`:7217-7240`). `cajaEncuentro` permite a cualquier Pivot registrar ventas (`:7335-7357`). `marcador` permite anotar a cualquier Pivot y a cualquier coach aprobado (`:7364-7380`, `:7414-7435`).
- La app muestra las opciones de encuentro y marcador según `puedeGestionar`/`puedeAnotar` que devuelve el servidor (`app/lib/eventos/encuentro.dart:469`, `:566`, `:615-635`).

**Riesgo concreto**

- Un coach de Quindes puede abrir un partido de Mirlxs, ver las postulaciones, armar el roster, anunciar y escribir la estrategia y los jams. No hay comprobación de que `puedeGestionar` sea de su equipo.
- Un Pivot con solo área `tareas` puede administrar encuentros, cerrar la caja (dinero) y crear tareas por `adminEncuentro`, sin tener `finanzas` ni `tareas`.
- Un Pivot solo de fiestas puede entrar al modo partido (gana `puedeGestionar` por `getPartido`) y anotar en el marcador; la app se lo muestra porque confía en `puedeGestionar`, no en `esAdmin`.
- Un coach de cualquier equipo puede anotar en el marcador de cualquier partido.

**Arreglo mínimo sugerido**: `_gestorPartido` debe devolver el coach solo si el partido pertenece a sus equipos; las acciones de partidos/encuentro/marcador/caja deben tener área (por ejemplo `equipo` o `asistencia` según decida Victor) y bloquear al Pivot solo de fiestas. Cuidar también `getPartido` para que no devuelva `personas` ni `puedeGestionar` a quien no corresponde.

### R3. Alto. Un coach puede ampliar su propio alcance y sumar coaches sin aprobación de un Pivot

**Evidencia**

- `adminCoaches` deja que un coach use `listar`, `nombrar` y `equipos` (`index.ts:8190`). `nombrar` aprueba a la persona en `coaches` (`:8194-8203`) y `equipos` actualiza sus equipos sin filtrar por quién pide (`:8204-8205`).
- La app muestra "Agregar" a cualquier coach (`app/lib/coach/equipo_tecnico.dart:74-82`) y "Cambiar equipos" en la ficha de cualquier coach no pendiente (`:324-329`), incluida la propia (`:200`).
- `adminCoaches` no está en `AREA_DE_ACCION` (sí está en `equipo`, pero la compuerta de área solo corre con `adminToken`; un coach no lo tiene). La acción no requiere que el coach sea Pivot.

**Riesgo concreto**

Un coach puede cambiarse sus equipos a "todos" (`equipos = []`) y desde ese momento ver a todo el equipo, tomar asistencia a cualquiera, ver fichas, notas y evaluaciones de personas que no entrena. También puede sumar a otra persona al equipo técnico sin que un Pivot la apruebe. Un comentario del código (`equipo_tecnico.dart:24-25`) dice que aprobar pedidos y quitar son solo de Pivots; el camino "nombrar" evita esa aprobación.

**Arreglo mínimo sugerido**: que solo un Pivot pueda cambiar `equipos` ajenos (o al menos a sí mismo) y `nombrar`; si se quiere conservar "sumar gente" para coaches, que quede en estado pendiente y que el Pivot lo apruebe.

### R4. Medio-alto. Áreas incompletas o mal asignadas

Las áreas se definen en un solo mapa (`index.ts:339-356`). Acciones que deberían estar y no están:

| Acción o grupo | Área actual | Consecuencia |
|---|---|---|
| `adminReglasLiga` | `equipo` (`:347-349`) | Un Pivot con solo `finanzas` no puede cambiar cuotas, vencimientos, recargos, períodos sin cobro ni reparto de viaje, porque todo eso se guarda por `adminReglasLiga` (`:1555-1804`, p. ej. `cobroEquipos` en `:1650`, `periodosSinCobro` en `:1594`). En cambio, un Pivot con `equipo` y sin `finanzas` sí puede cambiar reglas de dinero. La app usa `adminReglasLiga` para todos esos cambios (`app/lib/core/config_liga.dart:208-210`). |
| `adminPersonalLiga` | ninguna | Cualquier Pivot puede marcar o desmarcar Personal de liga, lo que saca a la persona de su equipo, le quita la cuota y los puntos. No está en el mapa pese a que la interfaz lo muestra en la ficha. |
| `adminFondosViajePersona` | ninguna | Cualquier Pivot puede marcar que una persona no recibe fondos de viaje. |
| `adminDeudaReserva`, `adminPedirComprobante` | ninguna | Cualquier Pivot puede pasar reservas a deuda o pedir comprobantes, sin área de finanzas. |
| `adminReactivarEvento` | ninguna | Cualquier Pivot puede reactivar un evento cancelado, aunque no tenga `asistencia`. |
| `adminEncuentro` | ninguna | Cualquier Pivot (excepto solo sociales) puede administrar encuentros, incluida la caja y tareas. |
| `adminGetReservas` | solo en `ACCIONES_SOLO_PIVOTS` | Cualquier Pivot recibe todas las reservas con montos y datos de pago (`index.ts:17379-17406`), aunque no tenga `finanzas`. |
| `getInventario` con `adminToken` | ninguna | La vista admin se activa con cualquier `adminToken` válido (`:4194`), no con el área `inventario`. |
| `registrarUsoInventario` | ninguna | Cualquier sesión puede descontar stock; la interfaz solo muestra el botón "Se usó" a Pivots de inventario (`app/lib/equipo/inventario_screen.dart:1061-1070`), pero el servidor no lo exige (`:4494-4514`). |
| `socialGuardarConfig`, `socialAprobar`, `socialRechazar` | ninguna (crear sí exige `sociales`) | Crear una fiesta exige el área `sociales` (`social.ts:1244-1245`), pero editar y aprobar solo exige ser Pivot (`social.ts:1346-1347`, `:1531-1541`). Un Pivot de otra área puede cambiar o aprobar una fiesta si conoce el evento. En la app la vista de organización de una fiesta se habilita con `esAdmin` (`app/lib/eventos/social/social_evento.dart:59`). |

**Riesgo concreto**: los "Pivots por área" no son confiables en dinero, personal de liga y encuentros. La función de `adminReglasLiga` es demasiado grande para un solo área: mezcla reglas deportivas, de asistencia y de dinero. Conviene decidir si se separa o si el área `equipo` pasa a llamarse "reglas y equipos" y se asume que también maneja dinero.

### R5. Medio. Personal de liga no es de consulta

**Evidencia**

- `personal_liga` solo se usa para cuota, puntos, cambio de equipo, no postularse a partidos y agruparse en estadísticas. No hay ninguna comprobación de `personal_liga` que impida escrituras propias.
- `marcarAsistenciaUsuario` (`index.ts:5520-5539`) y `autodeclararEstado` (`:12100-12147`) no lo miran.
- La app le muestra la respuesta de asistencia y las acciones normales; lo único que hace distinto en Progreso es esconderle puntos y racha en el resumen (`app/lib/coach/estadisticas_bloque.dart:240`) y no mostrarle "Mi equipo" (`app/lib/equipo/estadisticas.dart:701-703`).
- No se postula a partidos porque `_personasPartido` lo filtra (`index.ts:6607-6612`), pero sí puede marcar asistencia a un entrenamiento y entrar a tareas.

**Riesgo concreto**: si la idea de Victor es que el personal de liga sea "solo consulta", hoy no lo es. No es un problema de seguridad, sino de expectativa: en el teléfono la persona de liga va a poder hacer casi lo mismo que una jugadorx. Si en cambio se busca que acompañe y pueda anotarse a entrenar, conviene documentarlo así y no llamarlo "solo consulta".

### R6. Medio. La restricción de "La liga" y el ocultamiento de puntos no están en el servidor

**Evidencia**

- En la app, "Yo / La liga" solo se ofrece a Pivot, coach o personal de liga (`app/lib/coach/estadisticas_bloque.dart:24`). Un coach ve "La liga" con todas las personas no marcadas como personal de liga; no se recorta por sus equipos (`:34-41`).
- Pero `getEstadisticasPersona` acepta a cualquier sesión y devuelve los datos de cualquier `nombreUsuario` (`index.ts:14411-14423`). Solo oculta puntos si `rankingVisible` es falso y no es la propia persona (`:14422`); la asistencia se devuelve igual.
- `getEquipo` entrega a cualquier sesión los puntos y la asistencia de todas las personas (`index.ts:14195-14257`), sin aplicar `rankingVisible`.
- La app pide `getEstadisticasPersona` con `adminToken` solo para Pivot (`app/lib/equipo/estadisticas.dart:219-223`), pero un usuario normal puede llamar la acción a mano con el nombre de otra persona.

**Riesgo concreto**: la interfaz promete que una persona normal no ve "La liga", pero por API puede ver la asistencia y, según la regla de ranking, los puntos de cualquiera. Si la privacidad de puntos es una promesa de la liga, hoy no se cumple del lado del servidor. Si ver la ficha ajena es intencional, conviene decirlo; hoy el usuario no ve esa información en la interfaz, pero sí puede obtenerla.

### R7. Medio. La interfaz usa `esAdmin` en lugar de `tieneArea` en casi todas las herramientas de Pivot

**Evidencia**

- `Sesion.esAdmin` no mira áreas (`sesion.dart:51`), pero `tieneArea` sí (`:61`).
- La interfaz usa `esAdmin` para: crear/editar eventos y tomar asistencia (`timeline_screen.dart:1849`, `:2185`; `detalle_screen.dart:104`, `:593`), ficha de persona y controles de administración (`persona_screen.dart:1361`), botón de crear equipo (`equipo_screen.dart:335`), y varias más.
- `TareasRepo` sí usa `tieneArea('tareas')` (`app/lib/tareas/tareas_repo.dart:27`) y `InventarioRepo` usa `tieneArea('inventario')` (`app/lib/equipo/inventario_modelos.dart:210`). Es inconsistente.

**Riesgo concreto**: un Pivot de solo finanzas ve "Editar evento", "Tomar asistencia", "Crear equipo", "Personal de liga", "Nombrar Pivot", etc. Unas veces el servidor lo rechaza con un mensaje de permiso; otras veces le deja hacerlo (R1, R4). Para el testeo, esto hace que "lo que se ve" no coincida con "lo que se puede".

### R8. Medio-bajo. El equipo técnico puede editar el catálogo global de habilidades, pruebas y niveles

**Evidencia**

- `coachGuardar` deja que cualquier coach aprobado haga `habilidad`, `guardarNivel`, `quitarNivel`, `renombrarSubgrupo`, `quitarSubgrupo`, `rolHabilidad` y ordenar niveles/habilidades (`index.ts:8367-8579`, p. ej. `:8471-8498`, `:8519-8563`). El único control de persona para esas acciones es que sea coach aprobado; no se limita a los equipos del coach.
- `coachPruebas` permite crear/editar/borrar pruebas globales (`:8696-8738`).
- En la app, `Habilidades` se considera gestionable por coach o Pivot (`app/lib/coach/coach_screen.dart:1032`).
- `getCoach` devuelve todos los planes próximos sin filtrar por equipos del coach (`index.ts:8251-8253`).

**Riesgo concreto**: un coach puede cambiar el catálogo que usa toda la liga y ver planes de otros equipos. Puede ser intencional (Victor lo pidió en su momento), pero choca con la idea general de "lo que edita un Pivot no lo edita alguien que no es Pivot". Conviene decidir si se mantiene o se separa.

### R9. Bajo-medio. Personas inactivas y el filtro que no existe

**Evidencia**

- "Inactivx" en la interfaz es un cálculo de 30 días sin asistencia real (`app/lib/equipo/equipo_modelos.dart:96-104`), no un `estado_miembro`.
- `_personasPartido` filtra `estado_miembro !== 'Inactivx'` (`index.ts:6611`), pero `Inactivx` no está entre los estados válidos (`ESTADOS_MIEMBRO`, `:11861`). El asistente "Inactivx" guarda `Ausente` (`app/lib/eventos/anticipada.dart:44`).
- No hay una comprobación de inactividad derivada para postularse a partidos ni para las notificaciones de partidos.

**Riesgo concreto**: una persona sin actividad (o que se declaró "Inactivx" y quedó como `Ausente`) sigue apareciendo como candidata a partidos y puede postularse; si Victor espera que "sin actividad" no participe, hoy no pasa. El "Sin actividad" de la interfaz aplica solo a la agrupación.

### R10. Bajo. Acciones abiertas sin sesión y datos que conviene revisar

No son roles, pero conviene saberlo antes de publicar:

- `debug` responde sin sesión y devuelve filas de `asistencias`, el total y si están definidas las claves (`index.ts:17869-17873`).
- `getEncuentro` no valida sesión: devuelve encuentro, equipos con contacto, oficiales, partidos y tareas por id (`:6979-7028`). El id del encuentro es un UUID, pero se puede consultar por `idEvento`; revisar si conviene cerrarlo.
- `getEventosFiltrados` no valida sesión (`:5405-5425`).
- `adminGetReservas` no valida área (`:17379-17406`), como se indicó en R4.

No bloquea Play Store por sí solo, pero `debug` y la lectura de encuentros sin sesión son candidatos a cerrar antes de publicar.

### R11. Para el rediseño de Progreso, no para permisos

- Las estadísticas de `getEstadisticasPersona` se basan en `log_asistencias` con origen `Admin` o `Externa` (`index.ts:14424-14433`). Son, sobre todo, asistencia a eventos. No devuelven goles, jams, faltas ni resultados de partidos por persona.
- Un partido puede sumar asistencia: se marca al roster como "Asistiré" al anunciarlo (`:6753-6756`) y, al día siguiente, el cron lo deja "A tiempo" si nadie tomó lista (`:6909-6920`). Eso cuenta como asistencia, pero no es una estadística de resultado.
- Los resultados del partido viven en `partidos`, `partido_personas`, `partido_jams` y `partido_faltas`; el modo partido (`partidoJuego`) exige ser gestor (`:6788-6790`). Hoy una jugadorx no ve esas estadísticas de resultado.
- `getEstadisticasPersona` no distingue "asistencia a entrenamiento" de "asistencia a partido"; el tipo de evento se usa para "clases" según `tiposCuentan`, que por defecto cuenta todo (`REGLAS_LIGA_BASE`, `:1325-1327`).

**Para el rediseño**: definir si "asistencia" para personal de liga y jugadorxs se mide por entrenamientos, por partidos (postulación/roster/jugó) o por ambos, y si los resultados de partido se muestran como estadísticas de equipo o por persona. Hoy no existen stats de resultados por persona en Progreso. Esto es trabajo de rediseño, no un cambio de permisos.

---

## 4. Opinión: ¿vale la pena el testeo por tipo de usuario antes de Play Store?

Sí. La app cambia mucho según quien entra, y Play Store no va a probar esos flujos. Si se libera sin probar, el riesgo no es que la app se cierre, sino que una persona de liga o un coach vea o edite algo que no debería, o que un Pivot limitado no pueda hacer su trabajo.

Orden recomendado:

1. **Antes de probar en el teléfono**: cerrar R1, R2 y R3 en el servidor. Son accesos que no requieren trucos raros: la propia interfaz de un coach o de un Pivot con áreas permite editar de más. Si se prueba con estos huecos abiertos, la prueba dirá "no se puede" solo porque el botón no está, no porque el servidor lo impida.
2. **Decidir R4**: separar `adminReglasLiga` por áreas o aceptar que el área `equipo` maneja reglas de dinero; agregar las acciones faltantes al mapa de áreas; decidir si `registrarUsoInventario` es de Pivots.
3. **Decidir R5**: ¿Personal de liga es solo consulta o puede anotarse a entrenar? Hoy es lo segundo. Si es "solo consulta", es un cambio de permisos y de interfaz, no un detalle.
4. **Decidir R6**: ¿una persona normal puede ver asistencia/puntos de otras? La interfaz dice que no; el servidor dice que sí. Hay que alinear.
5. **Dejar R11 para el rediseño de Progreso**.

Para la prueba en el teléfono, conviene usar cuentas reales de prueba, no solo cambiar el rol de la misma cuenta. Puntos mínimos:

- **Pivot completo**: crear un evento, editarlo, cancelarlo, reactivarlo, tomar asistencia, marcar una preferencia, crear un partido, armar roster, entrar al modo partido, abrir un encuentro y cerrar la caja, crear una fiesta, cambiar una regla, registrar un pago.
- **Pivot con un solo área (por ejemplo `finanzas`)**: confirmar que ve las herramientas de Pivot pero que no puede editar eventos, asistencia, partidos, encuentros, reglas de equipo ni personal de liga. Lo que falle, anotar si falla con mensaje de permiso o si lo deja hacer.
- **Pivot solo de fiestas**: confirmar que no ve herramientas de Pivot; probar (si se puede desde la web) una llamada directa de evento/partido/marcador, porque la app no las ofrece.
- **Personal técnico**: entrar con un coach de Quindes; abrir un partido de Mirlxs; intentar cambiar sus propios equipos a "todos"; intentar sumar un coach; intentar editar una habilidad; ver "La liga" y confirmar qué personas aparecen.
- **Personal de liga**: entrar; intentar marcar "Asistiré" a un entrenamiento, autodeclarar estado, tomar una tarea, postularse a un partido, abrir "La liga"; confirmar que no ve herramientas de Pivot.
- **Persona normal**: intentar editar un evento, tomar asistencia, editar una persona, gestionar un partido, ver habilidades, editar reglas, tocar "Se usó" en inventario; confirmar que no ve "La liga". Si se puede, consultar la API para ver si devuelve estadísticas de otra persona.
- **Sin actividad**: entrar con una cuenta con 30 días sin asistencia; confirmar que se ve el grupo "Sin actividad" y que sigue pudiendo responder, tareas y postulaciones; confirmar si eso es lo esperado.
- **Cuenta archivada**: confirmar que no puede entrar y que un Pivot la puede restaurar.

---

## 5. Lista corta para el teléfono por rol

- [ ] **Pivot completo**: eventos, asistencia, personas, reglas, finanzas, inventario, partido, encuentro, marcador, fiesta, Pivots.
- [ ] **Pivot con área limitada**: que no pueda tocar las áreas que no tiene; anotar si falla con mensaje claro o si lo deja hacer.
- [ ] **Pivot solo de fiestas**: no ve herramientas de Pivot; confirmar que no puede editar eventos/partidos/marcador por API (si se prueba).
- [ ] **Coach**: no ve personas fuera de sus equipos en Coach; confirmar que no puede cambiar sus propios equipos ni sumar un coach sin Pivot; confirmar si puede editar habilidades y si ver "La liga" de todos es deseado.
- [ ] **Personal de liga**: no paga cuota, no suma puntos, no se postula a partidos, no ve herramientas de Pivot; confirmar si puede marcar asistencia y autodeclarar estado.
- [ ] **Persona normal**: no ve ni edita herramientas de Pivot; no ve "La liga"; confirmar que no puede tocar inventario ni estadísticas ajenas por API.
- [ ] **Sin actividad**: aparece en su grupo; permisos iguales a normal; confirmar que no recibe invitaciones/partidos si no debería.
- [ ] **Archivada**: no entra; el Pivot la puede restaurar.

---

## Archivos revisados

- `app/lib/sesion/sesion.dart`
- `app/lib/eventos/eventos_repo.dart`, `timeline_screen.dart`, `detalle_screen.dart`, `partido.dart`, `partido_juego.dart`, `encuentro.dart`, `anticipada.dart`
- `app/lib/equipo/equipo_repo.dart`, `equipo_screen.dart`, `equipo_modelos.dart`, `persona_screen.dart`, `estadisticas.dart`, `estadisticas_bloque.dart`, `inventario_modelos.dart`, `inventario_screen.dart`, `buscador_equipo.dart`
- `app/lib/coach/coach_screen.dart`, `equipo_tecnico.dart`, `entrenamiento_screen.dart`, `estadisticas_coach.dart`
- `app/lib/core/api.dart`, `config_liga.dart`
- `app/lib/tareas/tareas_repo.dart`
- `supabase/functions/api/index.ts`, `social.ts`, `coach_estadisticas.ts`
