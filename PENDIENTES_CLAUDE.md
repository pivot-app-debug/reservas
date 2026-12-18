# Pendientes para Claude (recopilado el 18-12-2026)

Lista de lo que queda dirigido a Claude, juntada de `REPARTO_BETA.md` (bloques «Pendiente para Claude»), `PARA_CLAUDE.md`, `auditoria/permisos_roles.md` (R11), `auditoria/reglas_textos.md` y `QA_RESULTADOS.md`. El estado está revisado contra el código de `main` del 18-12; lo que dice «ya hecho» no hay que repetirlo.

## 1. Testeo por tipo de usuario (decisión de Víctor, 17-12)

- Víctor quiere probar la app antes de Play Store con: usuario normal (no Pivot), personal técnico, personal de liga y persona sin actividad; además Pivot completo, Pivot con un solo área, Pivot solo de fiestas y una cuenta archivada.
- Quiere **terminar Progreso antes** (el tipo de usuario cambia lo que se ve en Progreso).
- Criterio: lo que puede editar un Pivot no lo puede editar quien no lo es; lo que edita o ve el equipo técnico no lo ve quien no lo es; Personal de liga es solo consulta (como jugadorx) y tiene estadísticas de asistencia; estas restricciones deben aplicar **más a partidos y resultados que a entrenamientos**.
- Referencia: `auditoria/permisos_roles.md` secciones 4 y 5 (orden recomendado y checklist para el teléfono) y R11.
- Ya hecho por Claude (17-12): permisos por rol en el servidor (R1 a R7), R5 opción B (Personal de liga se anota a entrenar y toma tareas, sin cuota, puntos ni partidos), R6 (privacidad) y R7.
- Nota de Claude para DeepSeek (pendiente del lado de la app): donde un botón de Pivot se muestre con `esAdmin` y el servidor ahora pida área, pasarlo a `tieneArea`; y la propuesta pendiente de equipo técnico debe aparecer como pedido pendiente para los Pivots.

## 2. Progreso (pendiente)

Rediseño de Progreso (quedó del bloque de Claude/Pro), y en particular:

- Definir (R11) si «asistencia» para personal de liga y jugadorxs se mide por entrenamientos, por partidos (postulación/roster/jugó) o por ambos, y si los resultados de partido se muestran como estadísticas de equipo o por persona.
- Dato para el rediseño: `getEstadisticasPersona` llama a `log_asistencias` (origen Admin/Externa) y **no distingue** asistencia a entrenamiento de asistencia a partido; los resultados viven en `partidos`, `partido_personas`, `partido_jams` y `partido_faltas` y hoy una jugadorx no los ve; un partido suma asistencia (el roster queda «Asistiré» al anunciarse y el cron lo deja «A tiempo» si nadie toma lista).
- Puntuales del triaje del 15-12 (estado al 18-12):
  - «Furia legal es nueva en el equipo»: el texto ya no está en el código; revisar que quede bien.
  - «Yo y La liga» dentro de una card: el selector ya existe (`coach/estadisticas_bloque.dart`, `coach_screen.dart`); falta ver si quedó dentro de una card.
  - Historial por rol: ya aparece en el código («Ver historial por rol»).
  - FAB de nueva evaluación: no lo encontré; hoy el FAB de esa zona es «Nueva prueba».
  - Pills de roles: no las encontré como tales.
  - Que Evaluar guarde sin volver a sugerir: no lo pude verificar.
- Lo que Claude ya hizo alrededor de Progreso (17 y 18-12): interruptores por liga (Progreso oculto en ligas nuevas y prendido en Quindes; Partidos y Reglamento fuera), «solo lo que la liga usa» (en liga sin puntos, Progreso no muestra puntos ni racha) y las estadísticas de Equipo técnico pasaron a Progreso (Estadísticas: «Como jugador» / «Equipo técnico», con filtros de mes y año); se quitaron de Liga.

## 3. Otros pendientes que no aparecen hechos en `main` (18-12)

- **Partidos**: botón «Comenzar partido», navegación de la pantalla en vivo y roles de NSO. (La postulación y el roster ya están.) Partidos y Reglamento quedan fuera de la beta.
- **Sanciones proporcionales**: que la sanción mida lo que se entrenó de verdad (sin temporadas de descanso ni clases canceladas), como regla de la liga activada por defecto. Víctor la marcó prioritaria antes de la beta; propuesta en Pro.
- **Reglas**: forma de explicar el medio pago por llegar tarde.
- **Cambiar el nombre de la liga usando el del primer equipo**, como se hace con el logo.
- **Recuento de invitados en eventos terminados** (requiere servidor).
- **Fondos de viaje**: ver lo recibido; reparto aunque el equipo no cobre.
- **Notificaciones solo para cuentas activas**; ligas abandonadas (decidir si se avisa o no).
- **Roles por tipo** (jugadorx, personal técnico, oficiales), solicitud para cambiar de tipo, solo los roles de la sección en cada ficha y **rol de capitán con ícono**. (Hoy solo hay «Capitán» como ejemplo en el editor de roles.)
- **Modo rápido**: no mostrar las hojas de configurar perfil ni reglas los primeros días.
- **Registro rápido**: revisar que la página cumpla la definición del 15-12 (una vez por persona, solo por clase, con equipamiento, nombre y teléfono obligatorios, y que la clase elegida quede reservada). Pendiente anotado por Claude el 18-12.
- **Textos legales antes de Play Store**: política de privacidad, términos, consentimiento para datos de salud y emergencia al registrarse, y borrar la cuenta. (La eliminación de cuenta y el borrado de la liga ya están.)
- **Multimoneda** (Costa Rica: USD + colones), después de la beta.
- **Varias ligas y Mi perfil**: entrar a una liga existente por la página vieja; el PIN ya se retiró el 18-12 y «olvidé mi contraseña» ya está.
- **Reglas con acoplamiento a texto exacto** (QA de diseño) y textos que dependen de la lógica (no se cambiaron el 17-12):
  - modo automático del corte: el cálculo lo aplica en cada recálculo y no el día N;
  - racha en ausencias: no se congela en el cálculo (se quitó la promesa del texto);
  - permiso de uso en «Equipamiento propio»: el caso propio no lee el permiso vigente;
  - `miCasoEquipo` cuenta todos los eventos y el mes en curso; no aplica lo que el equipo cuenta como clase ni los meses cerrados.
- **QA**: QA-070 («Volver a armar» con marcador jugado), QA-100 (lectura pública de asistencias) y QA-126 (token de Pivot al eliminar la cuenta) ya están; el resto de QA-042 a QA-135 está en `QA_RESULTADOS.md`.
- **Varios**: «Empezar prueba»/«en vivo» ya se renombró; lo que quede de `auditoria/reglas_textos_y_qa.md` (lo que no se aplicó por regla).

## 4. Ya hecho por Claude (no repetir)

- Permisos por rol R1 a R7 (incluye Personal de liga opción B y privacidad), sin tema «Descuentos» (la clase gratis pasó a Cuotas y pagos).
- Crear liga v2 (sin reglas asumidas, modo rápido y paso a paso, «¡Listo!»), Reglas en pirámide, borrar la liga, registro rápido para cualquier liga.
- Pagos dobles, «Olvidé mi contraseña», código por correo sin liga, personal de liga sin roles de jugadorx, mínimo de personas en 0 sin aviso.
- Servidor sin Quindes por defecto; interruptores de Progreso, Partidos y Reglamento; «solo lo que la liga usa»; estadísticas de Equipo técnico en Progreso.
- Eliminar cuenta (QA-126), lecturas públicas (QA-100), «Volver a armar» (QA-070), avisos del reglamento sin WFTDA, Femme Fatale, tareas con estado `no_terminada` (para tener en cuenta al listar asignaciones: cuenta 0 puntos).
- Lo de «avisos antes de guardar cambios de reglas que afectan puntos/cobros», «avisos de subir/bajar de equipo», pagos dobles y el resto de `PARA_CLAUDE.md` 6 y 7 ya se resolvió o se cambió de texto el 17-12.

## Documentos de referencia

- `PARA_CLAUDE.md` (índice general y decisiones de Víctor del 17-12).
- `REPARTO_BETA.md`: bloques de Claude de 17 y 18-12 y el triaje del 15-12.
- `auditoria/permisos_roles.md` (R1 a R11 y checklist de prueba por rol).
- `auditoria/reglas_textos.md` (qué texto se aplicó y qué quedó pendiente por lógica).
- `QA_RESULTADOS.md` (QA abierto de bloques anteriores).
- `MANIFEST.md` y `CHANGELOG.md` · lo más nuevo arriba.
