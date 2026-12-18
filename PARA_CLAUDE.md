# PARA CLAUDE: qué leer y qué queda pendiente (Pivot, 17 de diciembre de 2026)

Este documento es el índice de traspaso de la ronda de DeepSeek (15 al 17 de diciembre). Lo que dice "Hecho" ya está en `main`, con tests y desplegado. Lo que dice "Pendiente" es para Claude, por pedido de Víctor o porque requiere una decisión.

## Qué leer, en este orden

1. `AGENTS.md`: cómo se trabaja en Pivot (reglas de textos, diseño, servidor, commit, verificación).
2. `DISENO.md`: el mapa de las piezas de diseño (barras, fijas, blur, filtros, tarjetas, etc.). Se actualizó el 17-12 la fila de "Secciones fijas".
3. `PARA_CLAUDE.md` (este archivo).
4. `auditoria/permisos_roles.md`: auditoría de permisos por tipo de usuario. Matriz por rol, huecos de servidor (R1 a R11), recomendación y checklist para el teléfono.
5. `auditoria/reglas_textos.md`: auditoría tarjeta por tarjeta de Reglas de la liga y Reglas de equipo. Tiene una nota al inicio de qué textos se aplicaron el 17-12 y qué quedó pendiente porque depende de la lógica.
6. Las auditorías previas del 17-12 (hechas por Pro) y su estado: `auditoria/estilos.md`, `auditoria/vacios_y_textos.md`, `auditoria/interacciones.md`, `auditoria/reglas_textos_y_qa.md`.
7. `REPARTO_BETA.md`: registro por rondas. Leer "REGISTRO CONSOLIDADO 16-17 dic (para Claude)" (aproximadamente línea 593) y las partes 15 a 20 (16 y 17 de diciembre). Ahí está cada pedido textual de Víctor con lo que se hizo y dónde.
8. `MANIFEST.md` y `CHANGELOG.md`: cómo es la app hoy y los cambios recientes.

## Decisiones que Víctor dejó para Claude (17-12)

Víctor leyó las auditorías, dio el visto bueno a lo hecho y respondió las preguntas así:

1. **Textos de Reglas**: "Sí, aplicalo". Se aplicaron todas las correcciones que son solo texto (ver `auditoria/reglas_textos.md`, nota al inicio). Falta decidir los que dependen de cambiar lógica (más abajo).
2. **Personal de liga "solo consulta"**: "Dejame ver esto con claude, anotalo para claude". Hoy Personal de liga puede marcar asistencia, autodeclarar estado y tomar tareas; lo único que no puede es estar en partidos, pagar cuota ni sumar puntos. R5 de `auditoria/permisos_roles.md`.
3. **Cerrar los huecos altos de permisos antes del testeo por rol**: "lo hacemos con claude, anotaselo". Ver R1 a R4 en `auditoria/permisos_roles.md`: `escrituraDirecta` no valida área (eventos, locales y asistencias), partidos/encuentros/marcador/caja sin área ni alcance de equipo, un coach puede ampliar su propio alcance y sumar coaches sin aprobación, y áreas incompletas (reglas de dinero bajo `equipo`, acciones sin área).
4. **Privacidad alineada en el servidor**: "anotalo para claude también". La interfaz dice que una persona normal no ve puntos ni asistencia de otras; el servidor sí los devuelve. R6 de `auditoria/permisos_roles.md`.
5. **Nombre del tema "Descuentos"**: "Anotalo para claude". Hoy el tema tiene una sola tarjeta (Clase gratis de bienvenida). Opciones: dejarlo así, llamarlo "Clases gratis", o meter la tarjeta en "Cuotas y pagos" y quitar el tema. Por ahora se dejó "Descuentos".
6. **Testeo por tipo de usuario antes de Play Store**: Víctor quiere hacerlo (usuario normal, personal técnico, personal de liga, sin actividad) y quiere terminar Progreso antes, porque el tipo de usuario afecta lo que se ve en Progreso. Idea suya: todo lo que puede editar un Pivot no lo puede editar alguien que no lo es; lo que puede editar/ver personal técnico, que no lo vea/edite quien no lo es; Personal de liga solo consulta, como jugadorx, con estadísticas de asistencia; y que esas restricciones apliquen más a partidos y resultados que a entrenamientos. Ver `auditoria/permisos_roles.md` secciones 4 y 5 (orden recomendado y checklist) y R11 (tema para el rediseño de Progreso).
7. **Textos de Reglas que dependen de la lógica** (no se cambiaron el 17-12; el texto se alineó a lo que hoy hace el código):
   - Modo automático del corte: el cálculo lo aplica en cada recálculo y no el día N.
   - Racha en ausencias: no se congela en el cálculo; se quitó la promesa falsa del texto.
   - Mínimo de personas en 0: el cron de dos horas todavía avisa si nadie confirmó (usa `Math.max(1, ...)`).
   - "Equipamiento propio": el caso propio no lee el permiso de uso vigente (banner y permiso eximen, el caso no).
   - `miCasoEquipo` cuenta todos los eventos y el mes en curso; no aplica lo que el equipo cuenta como clase ni los meses cerrados.
   - "Parte de las reglas" dice "Requisitos y equipamiento" mientras la sección dice "Equipamiento y cursos".
   - "Quitar la clase gratis de bienvenida" sigue en la tarjeta "Clases sueltas".
   - `textoPeriodosSinCobro` quedó sin uso en `periodos_sin_cobro_screen.dart` (la tarjeta ahora arma sus líneas en `reglas_liga_screen.dart`).
   - Ya resuelto: la búsqueda desde `equipo_screen.dart` ahora también mira `palabras`.

## Pendientes de Claude que ya venían (de antes del 17-12)

Están en `REPARTO_BETA.md` ("PENDIENTE PARA CLAUDE", aproximadamente líneas 608 a 621):

- Bloque liga punta de la pirámide: congruencia liga/equipo, reglas de equipo, wizard crear equipo/liga (opción B), llegar tarde, fondos de viaje, asamblea, liga con un solo Pivot, equipamiento en Mi perfil según la liga, opciones de la ficha según la liga.
- WFTDA/CRG en el servidor (títulos de push) y créditos del reglamento en `assets/reglamento.json`.
- Varias ligas y Mi perfil / definición de cuentas (contraseña y PIN por ficha, eliminar cuenta solo la ficha, entrar a liga existente por la página vieja).
- Pagos dobles (aviso al registrar pago manual si hay pendiente del mismo mes/clase).
- Femme Fatale (necesita datos de Quindes).
- Al cambiar una regla que afecta puntos/recompensas/cobros: avisar antes de guardar qué se afecta y por qué, con ejemplo; y avisar que se reajustarán funciones.
- Avisos de subir/bajar de equipo (push y Novedades), con qué hacer para no bajar o para subir.
- Enviar comentarios dinámico (en Error pedir dónde estaba y qué hacía; en Idea y Otro pedir detalle).
- Novedades > Te recomendamos: una pill con el tema en cada card.
- Multimoneda, inscripción rápida (ocultar en beta), crear liga v2 opción B, Progreso rediseñado.
- Aplicar los textos por regla de `auditoria/reglas_textos_y_qa.md` (lo que queda de allí).
- QA de diseño: tipos nuevos de notificaciones por defecto, Pivot sin áreas, Reglas con acoplamiento a texto exacto.

## Lo hecho el 15, 16 y 17 de diciembre (para no rehacer)

Detalle por ronda en `REPARTO_BETA.md`, partes 1 a 20. Resumen:

**15-12**: país y región, salud y seguros, avisos al equipo; ficha de persona, estados e inventario; Reglas con filtros y textos (racha con interruptor); tareas archivadas con buscador; fiestas y crear evento (colores, tablas animadas, avance y temporada).

**16-12**: Reglas sin FAB, recompensas y meses sin cobro como cards, filtro de estado; navs superiores estandarizadas (72, pill de 58); Progreso con bugs QA; documento como ID y salud en la ficha; ciudades del mundo; buscadores y estados vacíos estandarizados; Novedades, salud y comunidad; Liga con país inmediato, nombre y Ligas en Pivot; Mi perfil con documento y Avisar que estarás fuera; Tomar asistencia con barra nueva, buscador y toque inmediato; toasts en pill; filtros unificados; salud sin sistemas por defecto; amigo secreto completo; precarga de Mi perfil; botón de Google unificado; Que llevar con tabs como Progreso, Falta solo lo que falta y card de todo cubierto; invitadxs +1 con asistencia editable y restricciones alimentarias; Finanzas con home, transferir por cuenta, cierre mejorado y formas con pie del fijo; Liga sin Panel de Pivot; Tareas y Contenidos con cierre animado; Que llevar con libres y números; ligas en Pivot con contacto, WhatsApp y liga pública; varios cierres de Calendario y Mi perfil.

**17-12 (mañana)**: auditoría de Pro (estilos, vacíos, interacciones, textos por reglas y QA) y correcciones: píldoras de navegación animadas, volver al inicio de la sección, FAB en pill, botones tonales, teclados que no tapan botones, estados vacíos con `TarjetaCrear`, huesos en vez de ruedas, cacheo de directorio y logos, buscadores sin ayuda, textos a cards, "Registrar" deshabilitado sin importe, registro de ajustes, etc. (partes 12 a 15).

**17-12 (mediodía, parte 16 a 18)**:
- Píldoras de Progreso, Liga y Que llevar animadas como Calendario (causa: `TabsFlotantes` envolvía distinto la pill elegida; se arregló). Amigo secreto: el ojo oculta solo avatar y nombre.
- Se quitó "Pedir entrar" de la hoja de una liga ajena.
- Calendario: filtro y lupa animados como Liga. Tareas: sin jaloneo entre Archivadas y Recurrentes y scroll que acomoda la sección abierta.
- Ventanas: blur y velo a pantalla completa (incluye barras del sistema) y transición suave; fecha, hora y menús con vidrio por el mismo camino.
- Finanzas: contenido con fade bajo la barra (`aireArriba` en vez de `SafeArea` arriba) y guardar fijo sobre el teclado en cuenta, saldos, conciliar, viajes, cobros del banco, pago de coaches y planes; los editores de cobros y pago de coaches pasan a pantalla completa.
- Tareas: Personas fijas con buscador y guardar fijo; hoja de recurrente con título en una línea y "1 de 1 cupo, se asigna automáticamente".
- Tareas archivadas editables (título, notas, área, puntos y personas) con compensación de puntos ya acreditados y aviso en la confirmación; acción nueva `adminPersonasArchivada`.
- "Pivots de la liga" pasa a "Pivots"; card "Qué llevar" de la fiesta con estilo de Amigo secreto; Tomar asistencia con fundido y scroll arreglado (faltaba `aireAbajo`).
- Gringa la Vikinga: explicación del "Debe" del 21 de noviembre (respuesta a Víctor, detalle en REPARTO parte 18).

**17-12 (tarde, parte 19)**:
- Más sobre la liga: el logo va en lugar del ícono a la izquierda en la fila Logo (`FilaAjuste.leading`).
- Historial de cambios en reglas legible: título y frase para todas las claves, sin guiones bajos ni paréntesis; las desconocidas se humanizan.
- Reglas: secciones por tema con título visible y filtro (Cuotas y pagos, Descuentos, Puntos y recompensas, Asistencia, Viajes y ausencias, Equipos y cambios de equipo, Equipo técnico y personal, Cuentas y privacidad); se quitó la sección/filtro Liga; Recompensas se integra a Puntos y recompensas. Tarjetas con texto largo con "Ver más"/"Ver menos" (`core/texto_expandible.dart`) en liga y equipo. Vista de equipo titulada "Reglas de <equipo>", filtros que se limpian al cambiar de vista, búsqueda que abre la regla.
- Servidor: el texto de riesgo de bajar de equipo ahora dice claro que están en riesgo y tienen tiempo para ponerse al día.
- Reglas de un equipo: orden Requisitos del equipo, Cobros y pagos, Puntos y asistencia, Equipamiento y cursos, De toda la liga; cada sección responde a su filtro; al cambiar de equipo se reinicia estado y se descartan respuestas viejas; `TextoExpandible` en tarjetas y detalle.
- Personal de liga vacío: sin "Copiar enlace"; "Crear un enlace nuevo" debajo de "Invitar a tu liga"; "Ver más" para textos largos.
- Tareas: nav superior con fade (`EspacioFijo` con encabezados fijos se desvanece).
- Se escribieron las auditorías `auditoria/reglas_textos.md` y `auditoria/permisos_roles.md`.

**17-12 (noche, parte 20, esta ronda)**:
- **Invitar en Liga**: un solo FAB (como el "+" de Calendario) que al tocarlo ofrece "Invitar a <equipo o grupo que se está mirando>" (solo Pivots) y "Crear un equipo". Cuando lo que se mira no se puede invitar (Pivots, Sin actividad), el FAB dice "Crear un equipo" y abre directo. Se quitaron los pills de Invitar que hubo en la hoja del selector y en la vista del equipo. Equipos: `EquipoRepo.cargarCodigosInvitacion()` pide `getTiers` (admin) y arma `enlaceInvitacionEquipo`; se comparte con `SharePlus` como la tarjeta existente. Personal de liga: `PersonalLigaScreen.enlaceDeInvitacion(sesion)` reutiliza el código o pide `adminPersonalLiga enlace`. Equipo técnico no tiene enlace: abre `EquipoTecnicoScreen` (se suma a alguien de la liga); la fila para pedir ser coach está en Mi perfil. `MenuAcciones` (core) ahora acorta textos largos con puntos suspensivos. Test `invitar_liga_test.dart`.
- **Nav inferior**: al abrir la app o la primera visita a una pestaña, la pestaña entra con fundido en vez de aparecer de golpe (`CapaPestana` ahora es stateful, `inicio_shell.dart`); las visitadas siguen animando como antes. Test `pestana_fundido_test.dart`.
- **Progreso › Contenidos y Tareas**: encabezados fijos con `MascaraFija` `fundido: 0` (el contenido ya no asoma por debajo del encabezado fijo, p. ej. "Habilidades básicas"); al abrir una sección la vista se acomoda con `AcomodoScroll` (`core/desplegable.dart`) aunque la lista crezca; al cambiar de sección el contenido que sale ya no empuja al que entra (`SliverCaja`/`_SliverSuperpuesto`). Tests `coach_contenidos_test.dart` y `secciones_fijas_test.dart` actualizados.
- **Reglas: textos aplicados** (opción A de Víctor): tarjetas del servidor (`cuota`, `clases`, `puntos`, `equipos`, `premios`, `ausencias`) y locales (`sinCobro`, `cupon`, `racha`, `tolerancia`, `rectificaciones`, `minimo`, `privacidad`) alineadas a la lógica actual, sin cambiar comportamiento; Reglas de equipo (subir/bajar, pago de coaches, recompensa, equipamiento con préstamo/permiso, "De toda la liga" corregida, búsqueda con `texto` visible y `palabras` separadas, unidades y coma decimal); títulos "POR EQUIPO" (antes "EN CADA EQUIPO"); el tema "Descuentos" se dejó con su nombre (pendiente de decisión, ver arriba). Pendientes por lógica: ver la lista en el punto 7 de arriba.
- **Hoja de filtros de Reglas compacta**: el grupo Sección quedó en dos filas de chips que se deslizan juntas de derecha a izquierda dentro de un scroll horizontal con `BordesDifuminados`; la hoja ya no es enorme.
- **Otros**: la búsqueda de reglas de equipo desde Liga ahora también mira `palabras`; el texto del vacío de Equipo técnico dice "lo pide desde Mi perfil" (antes decía Progreso).
- **Verificación**: 343 tests verdes, `flutter analyze --no-pub` sin errores ni warnings, `deno check supabase/functions/api/index.ts` con 32 errores (base 33), release Android y web desplegadas.

## Auditorías: por qué se hicieron, qué encontraron y qué se hizo

1. **Auditoría de Pro (17-12, mañana)**: Víctor pidió revisar todo antes de lanzar (estilos, estados vacíos, interacciones, textos que dependen de reglas y QA). Se pasaron ~70 observaciones por sección y ~70 estados vacíos; se corrigió lo mecánico y seguro (partes 12 a 15). Lo que queda está en `auditoria/reglas_textos_y_qa.md` y en los pendientes de Claude.
2. **Auditoría de textos de Reglas (17-12, tarde)**: pedido de Víctor al revisar Reglas ("revisá todos los textos de reglas de liga y equipo… andá card por card"). Se auditaron 17 tarjetas de liga y 13 de equipo. Hallazgo principal: 6 de 6 tarjetas del servidor decían cosas que no coincidían con la lógica (cuota: no mencionaba días de gracia y contaba comprobantes como pagados; puntos: no miraba `tardeCuenta`; premios: escondía la recompensa sin fecha fija; ausencias: prometía que la racha se conserva; equipos: nombre del equipo inicial faltante y corte que prometía cosas distintas; mínimo: decía una hora y son dos). Se aplicó lo que es solo texto (opción A de Víctor) y se dejó anotado lo que requiere decisión de lógica.
3. **Auditoría de permisos por tipo de usuario (17-12, tarde)**: pedido de Víctor al planear el testeo por rol antes de Play Store. Hallazgos: `escrituraDirecta` no valida área (eventos, locales, asistencias); partidos, encuentros, marcador y caja sin área ni alcance de equipo; un coach puede cambiar sus propios equipos y sumar coaches sin aprobación; áreas incompletas; Personal de liga no es de consulta; la interfaz oculta puntos/asistencia de otros pero el servidor los devuelve; `esAdmin` se usa en la interfaz en lugar de `tieneArea`; equipo técnico puede editar catálogo global de habilidades; "sin actividad" no es un rol. Recomendación: cerrar R1–R3 antes de testear, decidir R4–R6 y dejar R11 (estadísticas de partidos) para el rediseño de Progreso.
