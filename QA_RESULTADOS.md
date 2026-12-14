# Resultados del QA de Pivot 1.0

Lo escribe DeepSeek siguiendo `QA_V1.md` (sección 6). Claude anota debajo de cada bug en qué versión quedó arreglado.

## Bloques

- Bloque 0, revisiones automáticas (10/12, b05b069): flutter analyze sin errores ni warnings; flutter test 86 de 86; voseo sin casos; 2 colores sueltos transparentes (core/intro.dart, eventos/widgets_comunes.dart), aceptables.
- Bloque 1, crear cuenta, crear liga y entrar (10/12, 3b49770b): 8 hallazgos, uno Bloquea (paso Entrenamientos), dos Graves de sesión e invitación y uno de premios. Entrar con usuario y contraseña funciona; la cuenta de Google con liga ya no puede crear otra.
- Bloque 9, notificaciones (10/12, 3b49770b): 8 hallazgos. Dos avisos no se envían nunca y varios abren la pantalla equivocada o ninguna.
- Bloque 10, sin conexión (10/12, 3b49770b): 8 hallazgos, uno Bloquea (un cambio rechazado se borra sin avisar). La cola se guarda al cerrar la app y se reintenta bien cuando el problema es de red.
- Bloque 2, calendario (11/12, 302a58b5): las seis cuentas entran con su rol; fiesta, tarea, curso y préstamo de Inventario creados por QA Pivot y visibles para las personas. Asistiré y No asistiré con QA Mes y QA Clase, y QA Pivot los ve y los cambia. Mes de $20 mostrado y cobrado igual, saldo a favor de $2 aplicado ($18), comprobante subido y clase de gracia: la primera pasa y la segunda pide pagar. Asistencia anticipada (origenAuto) deja una sola marca y no pisa una respuesta. Temporada de descanso quita y devuelve los eventos. Permisos cruzados y ficha de emergencia bien. Quedan 2 Bloquea en reservar clase y 2 Graves al cancelar y reactivar.
- Bloque 3, actividad (11/12, 3f398b13): las seis cuentas entran y ven lo suyo. Novedades muestra a cada rol solo su bandeja (`getMiBandeja`), los próximos eventos, sus tareas, los cursos nuevos y Pagos solo si tiene algo; los Pivots ven la bandeja filtrada por área. Tareas: tomar, no repetir, soltar, enviar a revisión, devolver con nota, aprobar, archivar, borrar archivadas, recurrentes (crear con persona fija, pausar, reanudar, editar esta y las siguientes, terminar) y el límite de 3 tareas activas funcionan; el Baúl está vacío y el rescate de una tarea que no venció se rechaza bien. Cursos: un curso de $3 y uno gratis, inscripción, cupo, comprobante, aprobación del pago y cierre de inscripciones. Pagos: estado de la cuota de QA Mes, suscripción mensual pendiente y recibos. Quedan 10 hallazgos: uno Bloquea (las listas de tareas archivadas y por validar se leen sin sesión ni área), cuatro Graves (soltar una tarea ajena desde el detalle, inscribirse a un curso para otras personas, las herramientas de Pivot de Tareas para un Pivot sin esa área y los puntos al quitar una aprobación) y cinco Menores o de texto. Sin probar: rescatar del Baúl (no hay tareas vencidas en la liga y el cron que las pasa a expiradas corre a las 6:00), la evaluación por temas y los materiales (Cursos no tiene materiales: solo temas por clase y evaluación).

- Bloque 4, fiestas y eventos sociales (12/12, d853ba5e): invitados por equipo, personas y toda la liga; sorpresa; amigo secreto completo; regalo robado, playlist, +1, preguntas y permisos de encargadxs, sin problemas. Tres hallazgos (QA-042 a QA-044).
- Bloque 6, Liga (12/12, d853ba5e): emergencia y salud solo con Pivots y su área; dirección, documento y salud no salen en lecturas públicas; Inventario no deja tocar lo ajeno; devolución y stock bien. Cinco hallazgos (QA-045 a QA-049).
- Bloque 7, Finanzas (12/12, d853ba5e): cada monto registrado coincidió con la base y lo anulado quedó anulado con motivo; QA Mes y QA Clase no pueden llamar a ninguna acción de Finanzas. Dos hallazgos (QA-050 y QA-051).

Sesión de API confirmada el 10/12: QA Pivot entra con usuario y contraseña y devuelve token y permisos de Pivot.

## Bugs

QA-001 · Bloquea · Liga › Personal de liga · Pivot y cuenta nueva · b05b069
Pasos: 1. Registrarse con el enlace de Personal de liga, o 2. desde la ficha de alguien, pasarlo a Personal de liga.
Esperado: queda como Personal de liga.  Pasó: el servidor guarda tier_modo = fijo y la base solo acepta auto, quinde o mirlxs, así que se rechaza.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-002 · Texto o diseño · Varias pantallas (rutas y avisos) · Todos los roles · e8ba6bf
Pasos: buscar en el código los textos visibles que usan flecha ›.
Esperado: sin flechas ni comillas angulares (AGENTS.md, sección 5).  Pasó: 25 textos visibles usan ›. No hay comillas angulares en textos visibles.
Lista: `pivots/buscador_liga.dart` 30, 32, 33, 34, 38, 42, 46, 50, 58, 94, 99, 105, 154, 167, 171, 199 (rutas del buscador); `pivots/categorias_screen.dart` 1307, 1313, 1315; `push/avisos_obligatorios.dart` 131, 145, 149, 151; `sesion/sesion.dart` 310; `eventos/social/social_widgets.dart` 1557.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-003 · Bloquea · Crear liga › Resumen (lápiz de Entrenamientos) · Pivot que crea la liga · 3b49770b · crear_liga_screen.dart:1580
Pasos: 1. Llegar al Resumen. 2. Tocar el lápiz de «Entrenamientos». 3. Tocar «Siguiente» o «Atrás».
Esperado: abre el paso de Entrenamientos.  Pasó: ese paso ya no está en la lista de pasos, así que el índice da -1: «Siguiente» salta a «Tu cuenta» y «Atrás» cierra el asistente perdiendo lo cargado.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-004 · Grave · Inicio de sesión › Entrar con usuario y contraseña · Cuenta que ya creó contraseña · 3b49770b · login_screen.dart:339
Pasos: escribir usuario y PIN en el campo «Contraseña o PIN».
Esperado: acepta contraseña o PIN, como dice la etiqueta.  Pasó: manda siempre el texto como contraseña; el servidor, si hay contraseña guardada, no mira el PIN y cuenta el intento, y a los 5 bloquea 15 minutos.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-005 · Grave · Enlace de invitación · Persona nueva con enlace vencido o roto · 3b49770b · categorias_screen.dart:1927
Pasos: abrir un enlace con un código de equipo que no existe y completar la inscripción.
Esperado: avisa que el enlace no sirve.  Pasó: el servidor ignora el código inválido y crea la cuenta igual, sin equipo y sin aviso. Además el código de equipo no caduca ni se puede regenerar.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-006 · Grave · Crear liga › Premios · Pivot que crea la liga · 3b49770b · crear_liga_screen.dart:1420
Pasos: 1. En Asistencia elegir «No usamos puntos». 2. En Premios activar un premio.
Esperado: sin puntos, los premios no ofrecen ni guardan puntos.  Pasó: todo premio nace con «1 punto extra» y se guarda junto a «sin puntos»; el Resumen se contradice. Igual con «Mensualidad gratis» si después se elige que no hay pago mensual.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-007 · Menor · Crear liga › Clases sueltas y Formas de pago · Pivot que crea la liga · 3b49770b · crear_liga_screen.dart:1267
Pasos: elegir «No hay pago mensual» y después «No, solo con el pago mensual».
Esperado: las preguntas de plata se adaptan.  Pasó: la pregunta y su opción no miran esa respuesta; con todo en no igual aparece «Formas de pago» sin mes ni clase.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-008 · Menor · Inicio y Crear liga › botón de Google en la web · Visitante · 3b49770b · login_screen.dart:161
Pasos: tocar «Continuar con Google» y cancelar, o provocar un error en Crear liga.
Esperado: el botón de Google queda fijo.  Pasó: se arma de nuevo en cada rebuild y hasta que Google lo mide se dibuja de 1x1, así que parpadea. El ancho está bien: todos los botones usan el mismo alto.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-009 · Texto o diseño · Crear liga › Configuración · Pivot que crea la liga · 3b49770b · crear_liga_screen.dart:1133
Pasos: leer la tarjeta «Paso a paso».
Esperado: el número y la lista coinciden con lo que se pregunta.  Pasó: dice «9 preguntas cortas» y quedan 8, y promete «Horarios de entrenamiento», que ya no se pregunta.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-010 · Texto o diseño · Crear liga › Bienvenida después de crear · Pivot recién creado · 3b49770b · crear_liga_screen.dart:1832
Pasos: crear la liga y leer la tarjeta «Invita a tu gente».
Esperado: dice dónde está el enlace de verdad.  Pasó: promete «Gestionar» en cada equipo y un código QR; en Equipos no hay «Gestionar» y el QR no existe en la app.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-011 · Grave · Notificaciones › pocas personas y pedido de equipo técnico · Pivots · 3b49770b · index.ts:2563
Pasos: el cron detecta pocas personas y marca el evento, o alguien pide sumarse al equipo técnico.
Esperado: llega el aviso.  Pasó: el tipo enviado no existe en el catálogo, el servidor lo rechaza y, como el evento ya quedó marcado, no se reintenta: el aviso se pierde.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-012 · Grave · Notificaciones › al tocar el aviso · Todos · 3b49770b · index.ts:14579
Pasos: tocar un aviso de cumpleaños, aniversario, descanso, saludo de fin de año o curso nuevo.
Esperado: abre la pantalla del aviso.  Pasó: el payload solo lleva la liga, así que Android arma un detalle de evento vacío («No encontramos este evento») y la web abre la raíz.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-013 · Grave · Notificaciones › evento nuevo · Todos · 3b49770b · eventos_repo.dart:834
Pasos: un Pivot crea un entrenamiento o evento.
Esperado: el aviso trae Asistiré y No asistiré y abre ese evento.  Pasó: se manda sin idEvento, así que sale sin botones y al tocarlo cae en el problema anterior.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-014 · Grave · Notificaciones › respuesta a solicitudes · Persona · 3b49770b · index.ts:12161
Pasos: aprobar un cambio de estado, rechazar una lesión, aprobar un cambio de equipo o quedar en el equipo técnico.
Esperado: abre Equipo, donde ve su estado.  Pasó: el tipo apunta a Actividad en Pagos.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-015 · Menor · Notificaciones › aviso con la web abierta · Todos · 3b49770b · push.dart:98
Pasos: con Pivot abierto en el navegador llega un aviso.
Esperado: al tocarlo va a la pantalla del aviso.  Pasó: se cierra y no abre nada.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-016 · Menor · Notificaciones › cambio de asistencia · Persona y Pivots · 3b49770b · index.ts:15357
Pasos: alguien pasa de Asistiré a No asistiré.
Esperado: un aviso por cambio.  Pasó: sale uno para Pivots y otro para el equipo con el mismo título y texto; un Pivot del equipo recibe dos iguales.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-017 · Texto o diseño · Notificaciones › textos del servidor · Todos · 3b49770b · index.ts:15536
Pasos: leer los avisos de evento editado, curso nuevo y equipamiento prestado.
Esperado: sin flechas.  Pasó: cinco textos usan flecha (15536, 15541, 15546, 12670 y 4284).
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-018 · Texto o diseño · Ajustes › Notificaciones › Pivots · 3b49770b · index.ts:14255
Pasos: abrir el catálogo de notificaciones.
Esperado: «Pivots», nunca «admin».  Pasó: «Cuando admins aprueban…» y «Avisos para admins».
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-019 · Bloquea · Sin conexión › Calendario y Tomar asistencia · Persona y Pivot · 3b49770b · cola_offline.dart:101
Pasos: 1. Sin señal, marcar Asistiré. 2. Vuelve la conexión y el servidor lo rechaza (evento cancelado, cuota pendiente, sesión vencida).
Esperado: avisa que no se pudo subir y queda a la vista.  Pasó: se borra de la cola y solo se guarda en una lista de rechazos que ninguna pantalla lee; el banner desaparece como si se hubiera subido.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-020 · Grave · Sin conexión › cambiar de cuenta en el mismo teléfono · Dos personas · 3b49770b · cola_offline.dart:24
Pasos: 1. A deja un Asistiré en cola. 2. A cierra sesión. 3. B entra y vuelve la conexión.
Esperado: la cola se vacía o se ata a la cuenta.  Pasó: la cola es una sola para todo el teléfono y se sube con el token de B, así que la asistencia queda a nombre de B.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-021 · Grave · Sin conexión › cualquier pantalla con cola · Cualquier rol · 3b49770b · cola_offline.dart:42
Pasos: el servidor responde 502/503 con HTML o algo que no es el JSON esperado.
Esperado: se toma como falta de red y se reintenta.  Pasó: se descarta el cambio en vez de reintentarlo.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-022 · Grave · Sin conexión › Tomar asistencia · Pivot y Coach · 3b49770b · eventos_repo.dart:372
Pasos: 1. Sin señal, marcar 10 asistencias. 2. Cerrar y abrir la app sin señal. 3. Volver a Tomar asistencia.
Esperado: la lista muestra las 10 marcas guardadas.  Pasó: la pantalla arma los marcados solo con los asistentes del servidor y la cola solo reaplica los RSVP, así que se ve en cero aunque el banner diga «10 cambios guardados».
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-023 · Grave · Sin conexión › Fiesta › Qué llevar · Persona · 3b49770b · cola_offline.dart:100
Pasos: sin señal, anotar un aporte y que la respuesta se pierda por timeout o al cerrar la app.
Esperado: una sola anotación aunque haya reintentos.  Pasó: cada reintento inserta una fila nueva y el total de la sección sube al doble.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-024 · Menor · Sin conexión › Progreso y fiestas · Cualquier rol · 3b49770b · api.dart:76
Pasos: abrir Progreso con conexión y después sin conexión.
Esperado: avisa que son datos guardados.  Pasó: muestra la copia sin avisar y la copia no caduca nunca.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-025 · Menor · Sin conexión › Fiesta › No asistiré · Persona · 3b49770b · detalle_screen.dart:958
Pasos: sin señal, elegir No asistiré en una fiesta y responder por el amigo secreto y la comida.
Esperado: se guarda todo o se avisa qué parte no se pudo.  Pasó: el RSVP se encola, pero la parte de amigo secreto y comida no está entre las acciones encolables: falla y muestra el error crudo.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-026 · Menor · Sin conexión › Fiesta › Qué llevar · Persona · 3b49770b · cola_offline.dart:68
Pasos: sin señal, anotar dos veces el mismo aporte.
Esperado: se suben los dos.  Pasó: el segundo borra al primero en la cola y solo se manda el último.
Arreglado en la versión 1.0.467 (2026-12-11, Claude).

QA-027 · Bloquea · Calendario › Reservar clase · Persona (QA Clase) · 302a58b5
Pasos: 1. Con QA Pivot, crear un curso y un Social o fiesta en «Cancha de prueba», el lugar de los entrenamientos (adminCursos y socialCrear, como lo hace la app). 2. Entrar con QA Clase y abrir Reservar, o llamar getFechasDisponibles. 3. Revisar getEventosRango y getInventario.
Esperado: el lugar de los entrenamientos sigue ofreciendo clases y su próxima clase aparece en Inventario.  Pasó: getFechasDisponibles devuelve [] para QA Clase y para QA Mes; los entrenamientos de ese lugar salen con requiereReserva: false y getInventario ya no muestra la próxima clase. Causa: `_mapaRequiereReservaPorLugar` (index.ts:441) guarda un solo valor por `lugar` y el curso y el Social insertan su venue con requiere_reserva: false (index.ts:12746 y social.ts:1088), así que pisan el del entrenamiento y `_proximosEntrenamientos` filtra todo ese lugar.
Arreglado en el servidor el 2026-12-11 noche (Claude); ver MANIFEST «Arreglos del QA de DeepSeek, bloque 2».

QA-028 · Bloquea · Calendario › Suscripción a clase · Persona (QA Clase y QA Mes) · 302a58b5
Pasos: 1. Con QA Clase (Equipo Clase, $5 por clase) llamar guardarReserva con fecha=EV-4bd12a31-fc4c-4825-b72e-2990ae4328bd-20261214, monto=5.00, talla y protecciones «No» y medio «Banco de prueba», como manda la app. 2. Repetir con QA Mes y el id del entrenamiento del 16/12.
Esperado: una reserva de clase de $5 atada a ese evento.  Pasó: con QA Clase responde «En tu equipo se paga por clase: no hay cuota mensual.»; con QA Mes guarda una reserva mensual de $20 con mes_texto = «EV-4bd12a31-fc4c-4825-b72e-2990ae4328bd-20261216» y validez_hasta vacío. Causa: guardarReserva decide esMensual con `!fecha.startsWith('ev_')` (index.ts:9290) y los ids de evento empiezan con «EV-»; el mismo criterio usa _reservaActiva (index.ts:9555) para cancelar o reagendar, así que una clase tampoco se podría cancelar por su evento.
Arreglado en el servidor el 2026-12-11 noche (Claude); ver MANIFEST «Arreglos del QA de DeepSeek, bloque 2».

QA-029 · Grave · Calendario › Cancelar evento con motivo · Pivot (QA Pivot) · 302a58b5
Pasos: 1. Cancelar el entrenamiento del 23/12 con motivo «clima» (adminCancelarEvento, como el diálogo de la app). 2. Abrir el evento y leer getEventosRango. 3. Consultar la fila en asistencias.
Esperado: el evento queda cancelado y el motivo se ve en la tarjeta («Se canceló: …»).  Pasó: el servidor responde exito y el evento queda «Evento Cancelado», pero motivoCancelacion llega null y en la base no existe la columna asistencias.motivo_cancelacion (error 42703), así que el respaldo del servidor descarta el motivo. La migración 20261209140000_cancelar_evento_motivo.sql está en el repo pero no está aplicada en el proyecto.
Arreglado en el servidor el 2026-12-11 noche (Claude); ver MANIFEST «Arreglos del QA de DeepSeek, bloque 2».

QA-030 · Grave · Calendario › Reactivar evento · Pivot (QA Pivot) · 302a58b5
Pasos: 1. Cancelar un entrenamiento. 2. Elegir «Reactivar evento» en el evento, o llamar adminReactivarEvento por GET y por POST. 3. Volver a leer el evento.
Esperado: vuelve a «Próximo» y la gente puede responder.  Pasó: responde {exito: true} pero la fila sigue con estado «Evento Cancelado» y es_excepcion = true; el evento sigue cancelado en el calendario y repetir la acción no cambia nada.
Arreglado en el servidor el 2026-12-11 noche (Claude); ver MANIFEST «Arreglos del QA de DeepSeek, bloque 2».

QA-031 · Menor · Calendario › Asistiré en evento cancelado · Persona (QA Clase) · 302a58b5
Pasos: 1. Cancelar el entrenamiento del 23/12. 2. Con QA Clase llamar marcarAsistenciaUsuario con estado «Asistiré» para ese evento (como lo manda la cola sin conexión). 3. Revisar log_asistencias.
Esperado: el servidor rechaza una respuesta en un evento cancelado.  Pasó: responde {exito: true} y deja una fila «Asistiré» en log_asistencias del evento cancelado. La pantalla esconde los botones, pero la cola sin conexión puede reenviar una respuesta marcada antes de la cancelación.
Arreglado en el servidor el 2026-12-11 noche (Claude); ver MANIFEST «Arreglos del QA de DeepSeek, bloque 2».

QA-032 · Grave · Tareas › Detalle de una tarea · Pivot (QA Pivot) · 3f398b13
Pasos: 1. Con QA Mes, tomar una tarea libre (tomarTarea). 2. Con QA Pivot, abrir esa tarea: como no es suya y otra persona la tiene, el detalle ofrece «Soltar tarea». 3. Tocar «Soltar tarea» y confirmar. 4. Volver a leer la tarea con getTareasApp.
Esperado: la tarea vuelve a quedar libre (o el botón no aparece para un Pivot que no la tiene).  Pasó: el servidor responde exito y la pantalla dice «Tarea soltada», pero la asignación de QA Mes sigue igual y los cupos no cambian. Causa: `soltarTarea` (index.ts:3221) borra solo la asignación de quien llama y, si no hay ninguna, igual devuelve exito; el botón se ofrece en la rama de Pivot de `tarea_screen.dart:276-339`, que no comprueba si la tarea es suya.
Arreglado el 2026-12-11 noche (Claude): soltarTarea responde error si quien llama no tiene la tarea tomada.

QA-033 · Grave · Cursos › Inscribirse · Persona (QA Clase) · 3f398b13
Pasos: 1. Con QA Pivot, crear un curso para «personas: QA Coach» con 2 cupos. 2. Con QA Clase, que no está en la lista, llamar inscribirseCurso con ese cursoId, como lo hace el botón «Suscríbete a este curso». 3. Revisar la inscripción y el cupo.
Esperado: el servidor rechaza la inscripción porque el curso no es para QA Clase.  Pasó: responde exito y la inscribe; queda confirmada y ocupa uno de los 2 cupos, así que después QA Personal ya no pudo inscribirse («El curso ya no tiene cupo»). Causa: getCursos sí filtra por `para` (index.ts:12652), pero `inscribirseCurso` (index.ts:12670) solo mira que el curso esté abierto y que haya cupo.
Arreglado el 2026-12-11 noche (Claude): inscribirseCurso aplica el mismo filtro de para quién es el curso que getCursos. La inscripción de prueba de QA Clase quedó como estaba (liga de prueba).

QA-034 · Bloquea · Tareas › Archivadas, por validar y mis tareas (servidor) · Persona (QA Mes) · 3f398b13
Pasos: 1. Con QA Mes (cuenta sin permisos de Pivot), llamar getTareasArchivadas. 2. Llamar getTareasPendientesValidacion. 3. Llamar getMisTareas con el nombre de otra persona (QA Coach), con sesión y después sin token.
Esperado: las tres son de Pivots o de la propia persona: sin área o sin sesión, rechazar.  Pasó: getTareasArchivadas (index.ts:3422) y getTareasPendientesValidacion (index.ts:4674) no leen ni validan token ni área: QA Mes recibió títulos, notas, puntos y quién hizo cada tarea archivada de la liga, y lo mismo sin token (solo con `nombre` para resolver la liga). getMisTareas (index.ts:3170) devuelve las tareas de otra persona y también sin token. Además, por código, una petición sin ningún identificador cae en la liga por defecto (index.ts:154), así que con la clave pública estas lecturas quedan abiertas. El router (index.ts:17037, 17081 y 17100) no las incluye entre las acciones de Pivots.
Arreglado el 2026-12-11 noche (Claude): getTareasArchivadas, getTareasPendientesValidacion y adminGetTareasRecurrentes piden sesión de Pivot con el área de tareas; getMisTareas usa la persona del token.

QA-035 · Grave · Tareas › pantalla Tareas y detalle · Pivot sin el área de tareas (QA Finanzas) · 3f398b13
Pasos: 1. Entrar con QA Finanzas (Pivot solo de Finanzas). 2. Abrir Tareas: aparecen «Crear tarea», Recurrentes y Archivadas. 3. Completar el asistente de crear tarea, o usar «Finalizar tarea» o «Archivar» en una tarea.
Esperado: si las herramientas de Pivot de Tareas no son de su área, no se muestran (el servidor ya las bloquea).  Pasó: se ven todas y el asistente se puede llenar completo; al final el servidor responde «No tienes permiso para esta área. Otro Pivot te la puede dar en Ajustes de la liga, en Pivots y permisos.». Causa: `TareasRepo.esAdmin` (tareas_repo.dart:23) mira solo sesion.esAdmin y adminToken, sin `tieneArea('tareas')`, y con eso se arman «Crear tarea» (tareas_screen.dart:197 y 302), Recurrentes y Archivadas (329-337) y el menú y los botones del detalle (tarea_screen.dart:144 y 276). Recurrentes y Archivadas, además, cargan su lista porque sus acciones no validan área.
Arreglado el 2026-12-11 noche (Claude): TareasRepo.esAdmin usa sesion.tieneArea('tareas').

QA-036 · Grave · Tareas › puntos por tarea · Pivot y persona (QA Coach) · 3f398b13
Pasos: 1. Crear una tarea de 4 puntos que venció hace 6 días, asignada a QA Coach. 2. QA Coach la envía a revisión y QA Pivot la aprueba: suman 2 puntos, por el descuento por atraso (`_puntosTareaCreditados`, index.ts:3314). 3. En la tarea, «Quitar aprobación». 4. Volver a aprobarla y mirar los puntos del mes de QA Coach.
Esperado: al quitar la aprobación se restan los 2 puntos que se dieron y, al reaprobar, el total vuelve a 6.  Pasó: se restan los 4 originales y, como `_restarPuntosTarea` no baja de 0, se comen 2 puntos de otra tarea: 4 → 6 → 2 → 4. Causa: `adminDesvalidarTarea` (index.ts:3388-3404) resta `tareas.puntos` en vez de lo acreditado; lo mismo hace `adminEliminarTareaArchivada` (index.ts:3437) al borrar una archivada con puntos aprobados.
Arreglado el 2026-12-11 noche (Claude): quitar la aprobación y borrar una tarea (archivada o no) restan lo acreditado (_puntosTareaCreditados), no los puntos originales. Rige desde hoy.

QA-037 · Menor · Pagos y Novedades › Tus pedidos · Persona (QA Personal, QA Clase, QA Coach) · 3f398b13
Pasos: 1. Con QA Personal, inscribirse en un curso de $3 y aprobar el pago con QA Pivot. 2. Abrir Pagos, el historial y el detalle del recibo, y Novedades › Tus pedidos. 3. Con QA Clase, inscribirse en un curso gratis y mirar la tarjeta de estado de Pagos.
Esperado: el pago del curso se ve como el curso y no cambia lo que se dice de la cuota.  Pasó: la reserva se guarda con `tipo: 'curso'` y `mes_texto` = nombre del curso, pero el historial de Pagos (pagos_screen.dart:404) y «Tus pedidos» (getMiBandeja, index.ts:13928) la muestran como «Clase», sin el nombre del curso, y el Concepto del recibo también dice «Clase». Además `porClase` (pagos_screen.dart:293) cuenta la inscripción al curso como clase, así que a QA Clase, que no pagó ninguna clase, Pagos le dice «Pagas por clase». El comprobante de ese pago solo se puede subir desde Novedades › Tus pedidos: en Pagos la inscripción no aparece entre las reservas activas.
Falta (2026-12-11, Claude): no alcanzó esta tanda; es solo cómo se muestra (no cambia cobros).

QA-038 · Texto o diseño · Tareas › Detalle de una tarea · Todos · 3f398b13
Pasos: leer el aviso de una tarea devuelta y la confirmación de «Enviar a revisión».
Esperado: «Pivots», nunca «Admins» (AGENTS.md, glosario).  Pasó: tarea_screen.dart:151 dice «Admins pidieron cambios: …» y tarea_screen.dart:256 «Admins la revisan y, al aprobarla, suma tus puntos.».
Arreglado el 2026-12-11 noche (Claude): «Los Pivots pidieron cambios» y «Un Pivot la revisa».

QA-039 · Texto o diseño · Novedades › recomendación «Curso a medio armar» · Pivot (QA Pivot) · 3f398b13
Pasos: 1. Con QA Pivot, empezar un curso y dejarlo a medio armar (queda el borrador). 2. Abrir Novedades. 3. Leer la tarjeta «Curso a medio armar».
Esperado: sin comillas angulares (AGENTS.md, sección 5).  Pasó: el servidor manda «NOMBRE DEL CURSO»: toca para seguir armándolo, con comillas angulares (index.ts:14006), y la tarjeta lo muestra tal cual. Es el único texto visible con « » que encontré en las pantallas de este bloque; los demás están en comentarios.
Arreglado el 2026-12-11 noche (Claude): sin comillas angulares.

QA-040 · Texto o diseño · Tareas › Asignar personas · Pivot · 3f398b13
Pasos: 1. Abrir una tarea con cupos. 2. Menú de la tarea › «Asignar personas». 3. Tocar el buscador de la hoja de abajo.
Esperado: nada que se escriba con teclado en una hoja de abajo (DISENO.md, «Formulario con teclado: nunca en una hoja de abajo»).  Pasó: «Asignar personas» abre una hoja de abajo (crear_tarea_screen.dart:838) con un buscador que levanta el teclado encima de la hoja (CampoBusqueda en la línea 800).
Arreglado el 2026-12-11 noche (Claude): Asignar personas es pantalla completa con el botón fijo.

QA-041 · Menor · Pagos › Mis pagos y reservas · Cualquier rol · 3f398b13
Pasos: abrir Pagos sin conexión, o cuando falla getMiCuotaMeses o getReservasPersona.
Esperado: avisa que no se pudo cargar y deja reintentar.  Pasó: `recargarCuota` borra la cuota y `_cargarCuota` se traga el error (eventos_repo.dart:199-209), así que la cuota queda null y pagos_screen.dart:73-76 muestra el esqueleto para siempre, sin mensaje ni botón.
Falta (2026-12-11, Claude): no alcanzó esta tanda.

## Preguntas

Pregunta 1 (bloque 2): ¿Una cuota en revisión (comprobante subido, sin aprobar) debe habilitar todas las clases del mes? Hoy QA Mes pudo marcar Asistiré el 12/12 (la clase de gracia) y después también el 14 y el 16/12 con diciembre en «en_revision», sin que la clase de gracia limite nada. A) Que cuente como pagada hasta que un Pivot la rechace (lo de hoy). B) Que solo cuente la clase de gracia hasta que se apruebe el pago. C) Que deje marcar pero avise a los Pivots. Recomiendo B: es dinero y una cuota sin aprobar todavía no está pagada.

## Comprobación de los arreglos (12/12, DeepSeek)

Todos con el commit d853ba5e, por la API y en la liga de prueba.

- QA-027: Comprobado (12/12, DeepSeek). Con curso y fiesta en «Cancha de prueba», getFechasDisponibles devuelve 6 clases, los entrenamientos siguen con reserva y getInventario muestra la próxima clase.
- QA-028: Comprobado (12/12, DeepSeek). QA Clase guarda una reserva de clase de  atada al EV-…; la mensual en equipo por clase se rechaza.
- QA-029: Comprobado (12/12, DeepSeek). Cancelar con motivo «clima» deja el evento cancelado y getEventosRango devuelve motivoCancelacion: clima.
- QA-030: Comprobado (12/12, DeepSeek). Reactivar por GET y POST deja el evento en «Próximo» y QA Clase puede marcar Asistiré.
- QA-031: Comprobado (12/12, DeepSeek). Asistiré manual en cancelado se rechaza; con origenAuto responde omitido sin dejar marca.
- QA-032: Comprobado (12/12, DeepSeek). Soltar una tarea ajena da error y no toca la asignación.
- QA-033: Comprobado (12/12, DeepSeek). Inscribirse a un curso que no es para ti da error y el cupo sigue libre.
- QA-034: Comprobado (12/12, DeepSeek). Sin sesión y con QA Finanzas dan error; getMisTareas devuelve solo las de la cuenta del token.
- QA-036: Comprobado (12/12, DeepSeek). Puntos 8, 10, 8, 10: resta lo acreditado, no lo original.

## Bugs nuevos del 12/12

Arreglados el 12/12 (Claude), antes de la beta: QA-043 (guardarReserva solo para la propia persona o un Pivot), QA-045 (getEquipo pide sesión) y QA-048 (getDatosPersona pide sesión de la propia persona o de un Pivot). El resto queda para la próxima tanda.

QA-042 · Grave · Fiestas › Qué lleva · QA Mes y QA Pivot · d853ba5e
Pasos: 1. Crear una sección con «hasta 1». 2. Anotar dos personas.
Esperado: la segunda se rechaza.  Pasó: quedó con 2 anotaciones y la sección cerrada. Causa: la app guarda modo: total y el servidor solo limita con cupo_tipo (supabase/functions/api/social.ts:1750 contra _limiteSeccion en 974-984; app/lib/eventos/social/social_widgets.dart:1397-1401).

QA-043 · Grave · Calendario › Reservar · Persona · d853ba5e
Pasos: con la sesión de QA Clase, llamar guardarReserva con el nombre de QA Mes.
Esperado: error de sesión.  Pasó: creó la reserva en la cuenta de QA Mes. Causa: supabase/functions/api/index.ts:9333-9335 no compara nombre con _validarToken, a diferencia de marcarAsistenciaUsuario (5208-5213).

QA-044 · Menor · Fiestas · Persona no invitada · d853ba5e
Pasos: abrir una fiesta publicada a la que no te invitaron.
Esperado: decir que no estás invitadx.  Pasó: «Este evento todavía no está publicado». Causa: social.ts:510-511 comparte el texto con la vista oculta.

QA-045 · Bloquea · Liga · cualquiera sin sesión · d853ba5e
Pasos: getEquipo sin token y sin identificador.
Esperado: error.  Pasó: devuelve todo el roster de la liga por defecto (Quindes) con teléfono y correo reales.

QA-046 · Grave · Liga › Personal de liga y Equipo técnico · Pivots · d853ba5e
Pasos: abrir Personal de liga y Equipo técnico.
Esperado: agrupados como oficiales y cuerpo técnico.  Pasó: llegan con rol: Mirlxs y aparecen dentro de un equipo Mirlxs que no existe en la liga.

QA-047 · Grave · Liga › Personal de liga · QA Finanzas · d853ba5e
Pasos: con un Pivot solo de Finanzas, leer y cambiar Personal de liga y regenerar el enlace.
Esperado: solo su área.  Pasó: puede eximir o cobrar cuota a alguien con ese enlace.

QA-048 · Menor · Liga › Datos de una persona · cualquiera sin sesión · d853ba5e
Pasos: getDatosPersona sin token.
Esperado: error.  Pasó: devuelve el correo de cualquier persona.

QA-049 · Menor · Mi perfil › Mi cuota · Personal de liga · d853ba5e
Pasos: abrir Mi cuota con una cuenta de Personal de liga.
Esperado: exenta.  Pasó: getMiCuotaMeses dice que debe 7 meses.

QA-050 · Grave · Finanzas › Cierre anual · Pivot · d853ba5e
Pasos: abrir el cierre de 2025.
Esperado: saldos al 31/12.  Pasó: usa los saldos de hoy y lista  creados en 2026; queda con candado y no se corrige.

QA-051 · Menor · Finanzas › Cuotas del mes · Pivot · d853ba5e
Pasos: mirar Cuotas del mes con un curso vendido.
Esperado: cursos aparte.  Pasó: los lista como «clases» sin fecha ni tipo y suma  a totalClases.

## Comprobación 12/12/2026 (segunda, DeepSeek)

Commit `33ee61d9`. Todas las respuestas son HTTP 200 con el error en el cuerpo.

- **QA-043: Comprobado.** `?action=guardarReserva&nombre=QA Mes&fecha=2027-01&token=<sesión de QA Clase>` devuelve exactamente `{"exito":false,"mensaje":"Sesión inválida. Vuelve a iniciar sesión."}`. Igual sin token. No se creó ninguna reserva en la cuenta de QA Mes. Arreglo en `index.ts:9381-9384`.
- **QA-045: Comprobado.** `?action=getEquipo` sin `token`, sin `adminToken` y sin identificador devuelve exactamente `{"exito":false,"error":"Sesión inválida.","personas":[]}`. Ya no cae en la liga por defecto. Arreglo en `index.ts:13185-13187`.
- **QA-048: Comprobado.** Tres llamadas con la misma respuesta exacta `{"exito":false,"error":"Sesión inválida."}`: sin sesión con `nombre=QA Clase`, con el token de QA Mes pidiendo QA Clase y con el token de QA Mes pidiendo QA Coach. Control: QA Mes pidiendo QA Mes sí responde con sus propios datos. Arreglo en `index.ts:935-937`.

## Detalle de los hallazgos abiertos

**QA-047 · Grave · Liga › Personal de liga · QA Finanzas · 33ee61d9**
Pasos: 1. Entrar con QA Finanzas, que es Pivot con `misAreas: ["finanzas"]`. 2. Pedir `adminPersonalLiga&accion=enlace` con su `adminToken`. 3. Abrir el enlace de inscripción con ese código. 4. Pedir `accion=nuevoEnlace` y `accion=cambiar` sobre cualquier persona.
Esperado: solo el Pivot del área correspondiente.  Pasó: `adminPersonalLiga&accion=enlace` responde `{"exito":true,"codigo":"81f2429911"}` con la sesión de QA Finanzas. La misma sesión con `adminSetCategoria` sí recibe «No tienes permiso para esta área».
Datos que quedan mal: `config_app.codigo_personal_liga` (al rotar, el enlace ya compartido deja de servir) y `equipo.personal_liga`, `exenta_cuota` y `tier_modo` de cualquier persona.
Causa: `index.ts:7363-7365` valida solo `_validarAdminToken` y `adminPersonalLiga` no está en `AREA_DE_ACCION` (`index.ts:333-350`); la app tampoco filtra (`equipo_screen.dart:154`, `:646-650`, `:950-957`; `categorias_screen.dart:3967`, `:3983-3989`, `:4026`).

**QA-050 · Grave · Finanzas › Cierre anual · QA Pivot · 33ee61d9**
Pasos: 1. Pedir `adminTesoreria&accion=cierre&datos={"anio":2025}`. 2. Mirar el paso de Saldos y el de Equipo técnico. 3. Comparar con la fecha de los movimientos.
Esperado: saldos y deuda del equipo técnico al 31/12/2025, y solo movimientos de 2025.  Pasó: el cierre de 2025 trae `aFavor: [{"saldo":2,"nombre":"QA Mes"}]`, que es un movimiento del 11/12/2026, y el cierre de 2024 también lo lista. Los totales de ingresos, egresos y saldo final sí se calculan por año.
Causa: `index.ts:10782` llama a `saldos`, que usa `_saldoPersonas()` (`index.ts:10355-10361`) sin filtro de fecha; `index.ts:10783` llama a `adminPagoCoaches({anio})`, cuya deuda sale de `_saldoDisponible(u)` (`index.ts:7664`, vía `9916-9921`), también sin fecha; `_saldosCuentas` suma el `saldo_inicial` sin mirar `fecha_inicial` (`index.ts:9889-9897`). El resumen se guarda tal cual (`index.ts:10809`) y `_anioCerrado` bloquea el año (`index.ts:9844-9847`), así que no se corrige.

**QA-051 · Menor · Finanzas › Cuotas del mes · QA Pivot · 33ee61d9**
Pasos: 1. Vender un curso a QA Personal. 2. Pedir `adminTesoreria&accion=cuotasMes&datos={"mes":"2026-12"}` y mirar «Pagos de clases».
Esperado: cursos aparte de las clases sueltas, con fecha y tipo.  Pasó: `clases` trae 5 filas y 4 son cursos, todas con `clase` y `tipoEvento` vacíos; `totalClases: 3`.
Causa: la consulta trae las reservas con `.neq('tipo','mensual')` (`index.ts:10680-10683`) y una reserva de curso es `tipo: 'curso'`; la fecha y el tipo se buscan en `asistencias` por `id_evento` (`10690-10692`, `10715`), que no existe para un curso. `totalClases` suma todas las filas no pendientes (`10719`).

**QA-052 · Menor · Finanzas › Cierre anual · QA Pivot · 33ee61d9**
Pasos: conciliar una cuenta y pedir el cierre de 2024.
Esperado: la cuenta figura sin conciliar en 2024.  Pasó: dice `conciliada: true` por una conciliación de 2026. Causa: `index.ts:10796` compara solo `>= '2024-12-01'`, sin tope superior.

**QA-053 · Menor · Finanzas › Cierre anual › Equipo técnico · QA Pivot · 33ee61d9**
Pasos: pagarle a un coach en 2026 una deuda de 2025 y abrir el cierre de 2025.
Esperado: la deuda al 31/12/2025.  Pasó: la deuda de hoy, así que esa deuda no pasa al año nuevo. Comprobado en el código, la liga no tiene coaches con deuda. Causa: `index.ts:10783` y `_saldoDisponible` (`7664`, `9916-9921`).

**QA-054 · Menor · Finanzas › Cierre anual · QA Finanzas · 33ee61d9**
Pasos: pedir `adminTesoreria&accion=cerrarAnio&datos={"anio":2025}` en diciembre.
Esperado: solo se cierra en enero, o que `disponible: false` lo impida.  Pasó: cerró 2025 el 12/12/2026 y bloqueó el año entero. Causa: `index.ts:10807` calcula `disponible` solo para la lectura y `10808` únicamente comprueba el área antes de insertar.

## Registrar un pago (cambios del 12/12)

**QA-060 · Alta · Equipo › Registrar un pago (equipo que cobra por mes y por clase) · QA Pivot · 33ee61d9**
Pasos: 1. Poner Equipo Clase con cobro por mes y por clase. 2. En la ficha de QA Clase, usar «Registrar una clase» para la clase del 16/12 por 5. 3. Volver a la mensualidad.
Esperado: la clase salda solo esa clase y diciembre sigue disponible.  Pasó: el pago quedó con mes 12 de 2026 (el mes en curso, no el de la clase), `adminMesesCuota` lo devolvió pagado, `getMiCuotaMeses` marcó diciembre al día y los 5 se sumaron a cuotas y otra vez a `totalClases`. La pantalla dejó de ofrecer diciembre. Causa: `registrar_pago_screen.dart:202-212` usa el mes de hoy y `index.ts:16425-16432` y `10656-10703` cuentan cualquier pago como cuota del mes.

**QA-061 · Menor · Equipo › Registrar un pago · QA Pivot · 33ee61d9**
Pasos: abrir Registrar un pago de QA Mes, que tiene diciembre en revisión, y registrar la mensualidad.
Esperado: el mes en revisión se muestra con su estado y avisa de la suscripción pendiente.  Pasó: aparece sin etiqueta, viene elegido, el alta se registra sin aviso y la suscripción sigue pendiente. Causa: `registrar_pago_screen.dart:116-132` y `345`.

**QA-062 · Menor · Equipo › Registrar un pago · QA Pivot · 33ee61d9**
Pasos: elegir tres meses, registrar uno de ellos desde otra sesión y guardar los tres.
Esperado: se registran los otros dos y la pantalla queda lista para reintentar el que falló.  Pasó: se registraron 2 de 3 y el aviso nombró el mes, pero después la pantalla quedó sin ningún mes elegido y el botón en «Registrar $0.00». Causa: `registrar_pago_screen.dart:224-231` y `184-187`.

**QA-063 · Menor · Equipo › Registrar un pago · QA Pivot · 33ee61d9**
Pasos: elegir junio de 2026 y junio de 2027 por separado.
Esperado: el botón dice el año cuando hay dos meses con el mismo nombre.  Pasó: dice «Registrar $20.00 de junio» en los dos. Causa: `registrar_pago_screen.dart:186` usa `Fechas.mes`, que no lleva año.

Sin hallazgos en: varios meses de una vez, montos y saldos contra la base (20 de cuota y 5 a favor con 25), y que los pagos anteriores no cambien.

## Barrido de seguridad de lecturas

71 acciones probadas de las 296, con 277 llamadas en cuatro formas: sin sesión, con token de QA Mes pidiendo datos de QA Clase o QA Coach, con el `adminToken` de QA Finanzas (solo área finanzas) y con token de QA Coach.

**QA-080 · Bloquea · getEventosRango › Calendario · sin sesión · 33ee61d**
Pasos: `?action=getEventosRango&desde=2026-12-01&hasta=2026-12-31` sin token.  Esperado: rechazar sin sesión.  Pasó: 200 con el calendario de la liga por defecto y las asistencias con nombre, nombre derby y foto de personas reales. Se detuvo la prueba al confirmarlo y no se copiaron datos. Causa: `index.ts:4932` y `5001-5003`.

**QA-081 · Bloquea · getNombres › Equipo · sin sesión · 33ee61d**
Pasos: `?action=getNombres` sin token.  Esperado: exigir sesión.  Pasó: 200 con los nombres del roster de la liga por defecto. Se detuvo la prueba. Causa: `index.ts:2101` y el case en `17073`.

**QA-082 · Grave · getEventosFiltrados › Calendario · sin sesión · 33ee61d**
Pasos: la misma llamada sin sesión y con token de QA Mes.  Esperado: rechazar sin sesión.  Pasó: 298 eventos sin sesión contra 172 con sesión: el calendario completo de la liga por defecto. Causa: `index.ts:5109`.

**QA-083 · Grave · getFichaDeportiva › Ficha · Pivot sin el área (QA Finanzas) · 33ee61d**
Pasos: `getFichaDeportiva&username=QA Clase` con el `adminToken` de Finanzas.  Esperado: solo la propia, su coach o un Pivot con área de equipo.  Pasó: ficha completa de otra persona (habilidades, nivel, notas, pruebas, feedback). Causa: `index.ts:7846` y la falta de área en `AREA_DE_ACCION`.

**QA-084 · Grave · adminGetUsuarios › Pivots y permisos · QA Finanzas · 33ee61d**
Pasos: `adminGetUsuarios` con el `adminToken` de Finanzas.  Esperado: exigir área de liga.  Pasó: 7 personas con nombre, nombre derby y correo. Causa: `index.ts:318-326` sin área en `333-350`.

**QA-085 · Grave · adminGetCandidatosAdmin · QA Finanzas · 33ee61d**
Pasos: la misma forma.  Pasó: 5 personas con nombre y correo listas para nombrar Pivots. Causa: `index.ts:13147`.

**QA-086 · Grave · adminGetAdmins · QA Finanzas · 33ee61d**
Pasos: la misma forma.  Pasó: el correo real del Pivot principal, visible para cualquier Pivot de cualquier liga. Causa: `index.ts:13053`.

**QA-087 · Grave · adminPersonalLiga · QA Finanzas · 33ee61d**
Pasos: `accion=x` con Finanzas responde «Acción inválida.», o sea que la sesión pasó el control. No se ejecutaron `nuevoEnlace` ni `cambiar` para no escribir. Causa: `index.ts:7363-7374`. Es el mismo caso que QA-047, con el detalle de la escritura.

**QA-088 · Grave · adminGetQueLlevar · QA Finanzas · 33ee61d**
Pasos: la misma forma.  Pasó: en QA devuelve vacío, pero el select trae `telefono` y `pronombres` de las reservas confirmadas. Causa: `index.ts:14434-14445`.

**QA-089 · Menor · adminGetTareasActivas · QA Finanzas · 33ee61d**
Pasos: la misma forma.  Pasó: 3 tareas con el nombre de quién las tomó. Causa: `index.ts:3463`.

**QA-090 · Menor · adminHistorialAjustes · QA Finanzas · 33ee61d**
Pasos: la misma forma.  Pasó: 11 ajustes con el correo de quién los hizo. Causa: `index.ts:1738`.

**QA-091 · Menor · resolverNombre › Login · sin sesión · 33ee61d**
Pasos: `resolverNombre&identificador=<correo>`.  Pasó: dice si la cuenta existe y su usuario, útil para probar correos. Causa: `index.ts:899`.

**QA-092 · Menor · getTareasDisponibles › Tareas · sin sesión · 33ee61d**
Pasos: la llamada sin sesión.  Pasó: responde 200 con listas vacías en la liga por defecto; con sesión devuelve nombres. Causa: `index.ts:3200`.

**QA-093 · Menor · getEquipo › Equipo · miembro con sesión · 33ee61d**
Pasos: `getEquipo` con token de QA Mes.  Pasó: el roster con `telefono` y `email` de cada persona. Causa: `index.ts:13586`.

Lo que sí rechaza: salud y emergencia con Finanzas, las áreas de datos, cursos, cambios de equipo y préstamos; las acciones de dinero con token de miembro; el perfil ajeno y la ficha deportiva ajena con token de miembro.

## Bloque 11: partidos, torneos y triangulares

**QA-070 · Bloquea · Eventos › Encuentro › Partidos · QA Pivot · 33ee61d**
Pasos: 1. Armar un triangular y jugar dos jams (9 a 3). 2. Volver a Partidos: el cruce sigue «Pendiente». 3. Tocar «Volver a armar».
Esperado: el partido figura «En juego» y no se puede rearmar.  Pasó: rearmó, borró los tres cruces y creó otros tres; el marcador y sus 16 eventos quedaron huérfanos. Causa: `index.ts:6967` cambia `marcador_partidos.estado`, pero la guarda de `armarPartidos` mira `encuentro_partidos.estado` (`6638`) y borra en `6642`.

**QA-071 · Grave · Partidos › Armar roster · QA Pivot · 33ee61d**
Pasos: mandar en el roster a alguien de otro equipo que no se postuló.
Esperado: el servidor lo rechaza.  Pasó: entró como Blocker y quedó con Asistiré. Causa: `index.ts:6270` no compara con `_personasPartido()` (`6151`).

**QA-072 · Grave · Partidos › Anunciar roster · QA Pivot · 33ee61d**
Pasos: sacar a alguien del roster y anunciar cambios.
Esperado: deja de estar Asistiré.  Pasó: siguió con Asistiré. Causa: `index.ts:6300` agrega asistencias y `6291-6310` no limpia las de quien sale.

**QA-073 · Grave · Partidos › Modo partido (En vivo) · QA Pivot · 33ee61d**
Pasos: guardar un jam con alguien de otro equipo y con personal de liga.
Esperado: solo el roster.  Pasó: el jam, la falta y la línea se guardaron. Causa: `index.ts:6348`, `6365` y `6374` no validan.

**QA-074 · Grave · Encuentro › Marcador · QA Pivot · 33ee61d**
Pasos: abrir el marcador de un cruce con roster anunciado.
Esperado: abre con los dorsales y nombres del roster.  Pasó: abre con los dos rosters vacíos y hay que escribirlos a mano. Causa: `index.ts:6921` solo precarga si existe `id_evento_partido`, que `armarPartidos` no setea (`6643`).

**QA-075 · Grave · Torneos › Encuentro (Triangular) · QA Pivot · 33ee61d**
Pasos: armar un triangular con 2 equipos y después con 4.
Esperado: avisar que faltan 3, y con 4 jugar todos contra todos o avisar.  Pasó: con 2 armó 1 partido sin avisar; con 4 armó 3 cruces y dejó un equipo afuera. Causa: `index.ts:6486` usa los 3 primeros y `6640` solo falla si no hay cruces.

**QA-076 · Menor · Eventos › Encuentro y Partido · QA Finanzas · 33ee61d**
Pasos: con un Pivot solo de Finanzas, guardar datos del partido y del encuentro.
Esperado: exigir el área de asistencia.  Pasó: las dos respondieron `exito: true`. Causa: `index.ts:6236` y `6574`, sin área en `AREA_DE_ACCION`.

**QA-077 · Menor · Marcador › Statsbook · QA Pivot · 33ee61d**
Pasos: armar el statsbook con dorsales 12, 7, 3 y 88, 22, 5.
Esperado: orden numérico (3, 7, 12 y 5, 22, 88).  Pasó: orden alfabético (12, 3, 7 y 22, 5, 88). Causa: `marcador/statsbook.dart:68` compara el dorsal como texto.

## Comprobación 12/12/2026 (tercera, DeepSeek)

- **QA-080: Comprobado.** `?action=getEventosRango&desde=2026-12-01&hasta=2026-12-31` sin `token` ni `adminToken` responde 200 con `{"exito":false,"error":"Sesión inválida.","eventos":[]}`. Con token inválido, lo mismo. Con sesión sigue funcionando: QA Mes trae los 25 eventos del mes, QA Pivot los 25 y las asistencias del 12/12, y QA Clase marca Asistiré en el 14/12 (se ve desde QA Pivot) y lo deshace.
- **QA-081: Comprobado.** `?action=getNombres` sin `token` responde 200 con `[]`; con token inválido, `[]`; con sesión válida devuelve los 7 nombres de la liga de prueba.

**QA-100 · Bloquea · Base de datos › lectura REST pública · sin sesión (clave pública) · f150c3b**
Pasos: 1. `GET rest/v1/log_asistencias` con `apikey` y `Authorization: Bearer <anon>`. 2. Lo mismo con `?select=*` y con `?select=id&limit=1`. 3. `GET rest/v1/asistencias?select=id_evento&limit=0` con `Prefer: count=exact`.
Esperado: 401/403 o 200 con `[]`.  Pasó: 200 con **9946 filas** en `log_asistencias` (9927 de la liga real y 19 de la de prueba), 200 con 1 fila en `limit=1` y 484 filas en `asistencias` (311 reales). `reglas_asistencia`, `temporadas_descanso` y `venues` también responden. Se cortó la prueba y no se copió ningún dato.
Causa: `supabase/migrations/20261113050000_cerrar_acceso_publico.sql:41` deja la política `anon_lee_log_asistencias using (true)`; la migración que la quita (`20261213060000_log_asistencias_sin_lectura_anon.sql`, commit `f150c3b`) no está aplicada o quedó otra política para `anon`. `equipo`, `sessions`, `pagos`, `reservas`, `config_app` y `admins` sí responden 401, así que el problema son las políticas de esas cinco tablas.

## Bloque 5: Progreso (sin Reglamento)

**QA-110 · Grave · Progreso › Evaluar › ficha propia · Coach (QA Coach) · d8cbfdd**
Pasos: `coachGuardar` con `username=QA Coach`, `accion=evaluar` y una habilidad propia.
Esperado: el servidor rechaza la autoevaluación.  Pasó: `{"exito":true}` y la ficha propia queda con la habilidad en proceso. Causa: `index.ts:7889` valida con `_puedeVer`, que incluye a la propia persona (`7182-7185`); la UI solo oculta la edición.

**QA-111 · Grave · Progreso › ficha de una persona › Evaluar habilidades · Coach · d8cbfdd**
Pasos: con QA Coach, abrir la ficha de QA Mes (rol Blocker) desde Evaluar y marcar una habilidad de Coach.
Esperado: primero solo las de Blocker, las otras detrás de «Ver todas».  Pasó: lista las dos y deja evaluar la de Coach. Causa: `coach_screen.dart:2136` arma todas las habilidades y `2087` deja el onTap; el filtro por rol solo existe en `HabilidadesEvaluarScreen` (`2762-2769`).

**QA-112 · Grave · Progreso › Tu feedback › Historial de feedback · Persona · d8cbfdd**
Pasos: guardar dos feedback del tema Frenos (nota 6 el 12/12 y 9 el 14/12) y abrir el historial.
Esperado: las dos entradas con fecha y autor.  Pasó: solo la última. Causa: `coach_screen.dart:3149` pasa los temas a `_TarjetaTema`, que usa `items.last` (`3272`) y pinta solo ese (`3295-3307`).

**QA-113 · Grave · Progreso › Estadísticas › Mi equipo (Año) · Persona · d8cbfdd**
Pasos: persona con fecha de ingreso en octubre, abrir Estadísticas › Año.
Esperado: decir que entró en octubre o que no hay historial.  Pasó: «12 de 12 Meses en el equipo» y «Estuvo en Equipo Mes de enero a diciembre». Causa: `estadisticas.dart:249-281` rellena los meses con el equipo actual cuando no hay cambios, `1197-1199` escribe el texto y `96` da historial por bueno con la lista vacía.

**QA-114 · Grave · Progreso › Estadísticas › Resumen y clases · Persona nueva · d8cbfdd**
Pasos: crear una persona nueva sin asistencias y abrir Estadísticas.
Esperado: «—» o «Sin clases».  Pasó: la cuenta nueva ve 2 clases (las de otra persona) y «0/2 clases». Causa: `index.ts:13810-13815` no filtra `log_asistencias` por `nombre_usuario`; `13854-13861` arma los eventos con todos los que tienen algún log, y `13609` usa ese tamaño para todas las personas.

**QA-115 · Grave · Progreso › Contenidos · abrir una sección de la bandeja de abajo · Coach · d8cbfdd**
Pasos: con Habilidades abierta, tocar Cursos en la bandeja de abajo.
Esperado: la sección se acomoda y queda fija bajo las pills.  Pasó: abre en su posición natural y se fija solo si se scrollea a mano. Causa: `coach_screen.dart:340-357` sale si la clave es nula, y las secciones de la bandeja de abajo (`640-658`) no tienen `GlobalKey`.

**QA-116 · Grave · Progreso › Contenidos y cambio de liga · Pivot · d8cbfdd**
Pasos: abrir Contenidos en una liga, cambiar de liga y volver a abrirlo.
Esperado: solo las habilidades, niveles y pruebas de la liga nueva.  Pasó (por código): las listas están en variables estáticas sin clave de liga ni de sesión. Causa: `habilidades_screen.dart:117-121` y `130`; `coach_screen.dart:3459-3479`; `niveles_coach.dart:17-25`. `Sesion.cambiarLiga` no las limpia (`sesion.dart:516-520`). Es la causa más probable de lo mezclado que vio Victor.

**QA-117 · Texto o diseño · Progreso › La liga y comparación de meses · Coach · d8cbfdd**
Pasos: mirar los números de La liga y la comparación de meses.
Esperado: cada cifra con nombre y unidad.  Pasó: «85%» y «107 pts» sin decir qué son. Causa: `estadisticas_bloque.dart:365-369` y `estadisticas.dart:958-969`.

**QA-118 · Texto o diseño · Progreso › gráfico de meses y años · Persona · d8cbfdd**
Pasos: mirar las barras y el gráfico de años.
Esperado: decir qué puntos son y la unidad.  Pasó: solo «107 pts», sin título en la comparación de años. Causa: `estadisticas.dart:681` y `1689`; `_cabeceraGrafico` (`685-697`) solo tiene el toggle.

**QA-119 · Texto o diseño · Progreso › Estadísticas › Mi equipo (Año) · Persona con cambio · d8cbfdd**
Pasos: leer la frase debajo de los números.
Esperado: una frase completa.  Pasó: empieza con «No: en lo que va de 2026 estuvo en A y B.» Causa: `estadisticas.dart:1201`; se quitó el «Sí:» pero quedó el «No:».

## Bloque 8: Mi perfil y Ajustes de la liga

**QA-120 · Grave · Mi perfil › Equipamiento · Todos con ficha · d8cbfdd**
Pasos: abrir Mi perfil › Equipamiento en una liga sin ninguna regla de préstamo y pedir equipamiento de emergencia.
Esperado: la sección no aparece.  Pasó: aparece y el pedido se acepta (`{"exito": true}`). Causa: `ajustes_screen.dart:287` compara contra nulo, pero `inventario_modelos.dart:213` y `230` guardan el texto «excepcional» aunque el id sea nulo; `index.ts:4180` y `4076`; `inventario_screen.dart:1054`. El chequeo correcto ya existe en `categorias_screen.dart:1365`.

**QA-121 · Texto o diseño · Mi perfil › «Avisar que estarás fuera» · Todos · d8cbfdd**
Pasos: tocar esa fila.
Esperado: un aviso de ausencia con «No asistiré» y el motivo.  Pasó: abre Asistencia anticipada, y sin reglas arranca en «Asistiré». Causa: `ajustes_screen.dart:277-284`; `anticipada_screen.dart:185` y `760-790`.

**QA-122 · Grave · Ajustes de la liga › buscador de Liga · Pivot · d8cbfdd**
Pasos: buscar «ajustes» en la lupa de Liga y tocar «Ajustes de la liga».
Esperado: los ajustes de la pestaña «Más sobre la liga».  Pasó: abre otra pantalla, «Ajustes», sin Reglas, cuotas, equipos ni funciones. Causa: `equipo_screen.dart:1403-1404` lleva a `201` (`AjustesLigaScreen` viejo) y el contenido nuevo está en `726-819`; el rótulo que promete otra cosa, en `buscador_liga.dart:97`.

**QA-123 · Menor · Mi perfil › buscador · Todos · d8cbfdd**
Pasos: buscar «cuentas» con la liga sin Transparencia y buscar «fuera» o «viaje».
Esperado: solo lo que la persona tiene y que cada resultado abra su edición.  Pasó: devuelve «Cuentas de la liga» aunque la fila está oculta y no encuentra la ausencia; «Mi cumpleaños y mi edad» abre la sección entera. Causa: `ajustes_screen.dart:95-98` y `301`; `buscador_liga.dart:153-247`.

**QA-124 · Menor · Mi perfil › sumarse al equipo técnico y Salud › Nueva opción · Persona y Pivot · d8cbfdd**
Pasos: escribir y volver con atrás.
Esperado: aviso de cambios sin guardar.  Pasó: se pierde lo escrito. Causa: esos formularios usan `abrirFormulario` sin `pieFijo` (`coach_screen.dart:2923`, `salud_liga_screen.dart:51`) y `ProtegerCambios` solo se arma en la rama con pie fijo (`componentes.dart:585`, `525-527`).

**QA-125 · Menor · Mi perfil › Número derby · Todos · d8cbfdd**
Pasos: abrir el número derby desde la fila y escribir letras.
Esperado: teclado numérico.  Pasó: teclado de texto y acepta letras; desde la lupa abre numérico. Causa: `datos_screens.dart:86` contra `ajustes_screen.dart:140`.

**QA-126 · Bloquea · Mi perfil › Cuenta y acceso › Eliminar cuenta · Pivot · d8cbfdd**
Pasos: 1. Crear una cuenta descartable, nombrarla Pivot y entrar (da `adminToken`). 2. `eliminarCuenta` con su token: `{"exito": true}`. 3. Volver a usar ese `adminToken`.
Esperado: la sesión de Pivot queda revocada.  Pasó: el token sigue autorizando `adminPivots` con las 8 áreas, 12 horas más. Causa: `index.ts:2471-2496` borra `sessions` y `pin_attempts` pero no `admin_sessions` ni `admins`; `_validarAdminToken` (`309-316`) no mira si la cuenta está archivada y existe `adminCerrarSesion` (`17415`) sin usar.

**QA-127 · Grave · Mi perfil › Eliminar cuenta · Única persona o único Pivot · d8cbfdd**
Pasos: eliminar la cuenta cuando es la única persona o el único Pivot.
Esperado: avisar y no dejar la liga sin administración.  Pasó: `{"exito": true}` sin revisar cuántas quedan. Causa: `index.ts:2471-2496` no tiene la guarda que sí existe al quitar un Pivot (`13078`, `13140`).

**QA-128 · Menor · Mi perfil › Notificaciones · Todos · d8cbfdd**
Pasos: comparar el catálogo del servidor (32 tipos) con la pantalla.
Esperado: el catálogo completo, como dice el servidor.  Pasó: muestra 26: oculta los 5 de Cuenta y el único `soloAdmin`. Causa: `notificaciones_screen.dart:61-64` y `71-79`.

## Crear liga en modo Rápido

**QA-130 · Grave · Crear liga › «Siguiente» · Pivot que crea la liga · d8cbfdd**
Pasos: escribir el nombre y tocar «Siguiente» dos veces con red lenta.
Esperado: el botón se deshabilita y avanza un paso.  Pasó: avanza dos y se salta «Configuración», así que la liga se crea en Rápido sin elegirlo; con nombre repetido abre dos diálogos. Igual en «Formas de pago». Causa: `_siguiente()` no pone `_ocupado` y relee el paso después de esperar la red (`crear_liga_screen.dart:323-332`, sobre todo `329-331`); el botón solo se deshabilita con `_ocupado` (`837`). «Atrás» también queda activo (`core/asistente.dart:220`).

**QA-131 · Grave · Crear liga › Liga creada › enlace de invitación · d8cbfdd**
Pasos: crear una liga y tocar «Copiar enlace» en cualquiera de sus equipos.
Esperado: cada equipo nace con su código.  Pasó: los equipos se insertan sin `codigo_invitacion`; el enlace queda `.../?equipo=` y no hay forma de regenerarlo. Causa: `index.ts:5903` sin `codigo_invitacion`; solo se genera en `17497`; la app arma el enlace sin comprobarlo (`categorias_screen.dart:2177`, `2436`, `2449`) y la bienvenida descarta los equipos sin código (`crear_liga_screen.dart:1858`).

**QA-132 · Menor · Crear liga › Recompensas · d8cbfdd**
Pasos: en una liga sin pago mensual ni clases, activar un premio y mirar las opciones.
Esperado: no ofrecer premios que se cobran en el próximo pago.  Pasó: ofrece «Descuento en su próximo pago», «Saldo a favor» y «Clase gratis». Causa: el filtro de `_editorPremio` solo mira puntos y mensualidad (`crear_liga_screen.dart:1441-1446`) y `_ajustarPremios` solo ajusta eso (`1538-1546`).

**QA-133 · Menor · Crear liga › Tu cuenta con Google · d8cbfdd**
Pasos: tocar «Continuar con Google» con la revisión de la cuenta caída.
Esperado: no dejar seguir hasta saber si ya tiene liga.  Pasó: avanza, se llena todo y el servidor rechaza al final. Causa: `crear_liga_screen.dart:497` devuelve null y `520-535` solo frena con `tiene == true`; el bloqueo real está en `index.ts:5871`.

**QA-134 · Menor · Crear liga › «Entrar con esa cuenta» · d8cbfdd**
Pasos: entrar con el correo de una cuenta que ya creó liga y tocar ese botón.
Esperado: entrar a Pivot o dejar el correo listo.  Pasó: cierra el asistente y vuelve al inicio con los campos vacíos. Causa: `crear_liga_screen.dart:950` hace `maybePop` y el asistente se abre desde `login_screen.dart:264`.

**QA-135 · Menor · Crear liga › Resumen de una liga Rápida · d8cbfdd**
Pasos: en el Resumen de Rápido, tocar la fila «Pago mensual» o «Equipos».
Esperado: cambiar solo ese dato o avisar.  Pasó: cambia a Paso a paso sin decirlo; «Atrás» cae en un paso nunca visto y la liga se guarda con `modo: 'pasos'`. Causa: `_editar` activa `_avanzado` (`crear_liga_screen.dart:1529-1534`) y `_datos()` guarda el modo según eso (`672`).

Sin hallazgos en: el aislamiento de datos (por código, `crearLiga` no copia nada de otra liga), la lista de pasos del modo Rápido (no se contradicen entre sí) y el bloqueo de servidor para una cuenta que ya creó liga (`revisarCorreoNuevaLiga` → `puedeCrear: false`).

## Arreglos del 12/12 (mañana, Claude)

- QA-050, QA-052 y QA-053: arreglado. El cierre anual calcula saldos de personas, deuda con el equipo técnico, cuentas y conciliación al 31/12 del año. El cierre de 2025 ya guardado en la liga de prueba no se cambia (está cerrado).
- QA-051: arreglado. `cuotasMes` devuelve los cursos aparte (`cursos`, `totalCursos`) y la app los muestra en «Pagos de cursos».
- QA-054: no se cambia. Cerrar un año que ya terminó se puede en cualquier mes; con los saldos al 31/12 el cierre ya no queda mal.
- QA-060: arreglado. Un pago de clase no cuenta como cuota del mes en ninguna lectura y la app lo guarda en el mes de la clase. Los pagos ya registrados no se tocan.
- QA-061, QA-062 y QA-063: arreglado en `registrar_pago_screen.dart`.
- QA-070: arreglado. `armarPartidos` no rearma si algún cruce tiene marcador.
- QA-100: `log_asistencias` ya no tiene política para `anon`. La app lee las otras cuatro tablas por `lecturaDirecta` (con sesión y por liga). Falta quitar sus políticas `anon`: la web vieja y los APK anteriores todavía las usan.

## Revisión para la beta (13/12/2026)

Revisión de los diez puntos de `REPARTO_BETA.md`, parte A de DeepSeek. Solo lectura del código y llamadas a la API con las cuentas de la Liga de prueba QA; sin cambios de código. Commit revisado: `22d6a2e7`.

**Aviso, incidente en Quindes:** al probar el formulario de inscripción rápida (punto 4) se creó una cuenta en Quindes y no en la liga de prueba, porque ese formulario **no manda la liga** y el servidor cae en Quindes por defecto. Se archivó en el acto con `eliminarCuenta` y no aparece en las listas activas, pero la fila queda en Quindes, archivada, sin historial y no se puede borrar por la API. Para eliminarla del todo hace falta SQL de administración. No se tocó ningún otro dato de Quindes.

### 1. Qué quedó hecho de verdad de los 28 puntos del 11/12

26 de los 28 están en el código, con evidencia: modo oscuro (`core/tema.dart:218-223`), tres tonos (`tema.dart:322-366`), navs grandes (`core/flotante.dart:34`, `:66`, `:180`; `core/campo_busqueda.dart:35`), `BarraPivot` en 142 lugares con un solo `AppBar` (`eventos/video_screen.dart:61`, excepción del video), botones de ícono circulares (`tema.dart:531-532`), FAB sin sombra (`tema.dart:580-590`), pestañas del Calendario (`eventos/timeline_screen.dart:1605`), calendario que se achica (`timeline_screen.dart:687`, `:719-737`), transiciones (`core/espacio_barra.dart:66`, `:118`), ventanas de vidrio (`core/dialogo.dart:13`, `:21`), buscadores (`core/campo_busqueda.dart:12-71`), esqueletos con brillo (`core/esqueleto.dart:21`, `:76`), onda en movimiento (`core/onda_avance.dart:11`), tarjetas con reflejo (`core/tarjeta_viva.dart:9`), tarjetas ocultas sincronizadas (`core/banner_ayuda.dart:185`), «Crear tarea» como FAB (`tareas/tareas_screen.dart:299`), Liga sin línea roja, «Crear un equipo» como FAB (`equipo/equipo_screen.dart:309-310`), buscador de Mi perfil (`ajustes/ajustes_screen.dart:202-213`), comentarios (`ajustes/comentarios.dart:66`), formularios con título en pill (`ajustes/componentes.dart:585`, `:596`), Contenidos sin franjas (`coach/coach_screen.dart:174`, `:214`), botón flotante que cambia de subgrupo a grupo (`equipo/habilidades_screen.dart:105`), Reglas sin «Estás viendo» (`pivots/reglas_liga_screen.dart:1165`) y sin «Sugerencias» (0 coincidencias en app y servidor).

Uno cambió después: **Ajustes de la liga** ya no es una subsección sino una vista y una pestaña (`equipo/equipo_screen.dart:201`, `:456`, `:1069`).

Lo que falta o está a medias:
- Dos colores fuera de `tema.dart`: `core/intro.dart:75` (`Color(0x00000000)`) y `eventos/widgets_comunes.dart:261` (degradado negro).
- Tres piezas sin uso que quedaron de esa tarea: `core/fondo_dinamico.dart:11`, `core/flotante.dart:314` (`VeloEstado`, que el MANIFEST ya da por muerto) y `core/vidrio.dart:86` (`FranjaVidrio`).
- El MANIFEST se contradice en dos «Falta» ya resueltos (los 64 px de Contenidos y las tarjetas de Fondos de viaje) y sigue abierto uno: `ligasPivot` y `superLigas` leen `ligas.logo` y no pasan por `_logosDeLigas` (`index.ts:6761-6762`, `:6155`).
- `DISENO.md` quedó desactualizado: recomienda `core/diseno.dart` (0 usos), dice buscador de 52 cuando mide 58 (`core/campo_busqueda.dart:35`) y recomienda `SegmentedButton`, que ya no se usa.

### 2. Tareas hechas que aparecen «vencidas» y «nadie las tomó»

**Es un bug, con dos causas que se suman.** El cron de las 6:00 expira por fecha sin mirar las asignaciones (`supabase/migrations/20260912190100_cron_marcar_tareas_vencidas.sql:47-55`) y la app arma «quiénes la tienen» solo con las asignaciones activas (`index.ts:3570-3585`), así que una tarea aprobada desaparece de `asignados` y el detalle dice «Nadie la tomó todavía» (`tareas/tarea_screen.dart:164-177`), mientras la tarjeta del baúl dice «Venció · se puede rescatar» (`tareas/tareas_screen.dart:757-761`).

Se suma que `soltarTarea` y editar asignaciones devuelven la tarea a `no_iniciada` aunque exista una aprobada (`index.ts:3286-3288`, `:4748-4749`), que rescatar no mueve `fecha_vencimiento` (`index.ts:3306-3316`) y que editar la fecha no cambia el estado (`index.ts:4710-4724`).
Probado en QA: una tarea de 2 cupos, QA Coach la hizo y cobró 1.5 puntos, QA Mes la soltó y la tarea quedó en `no_iniciada` con 2 cupos libres, `asignados: []` y la asignación aprobada de Coach intacta; además se le volvió a ofrecer a Coach para tomarla (se podría cobrar dos veces).

### 3. ¿Existe medio pago por llegar tarde a dar clase?

**Sí, pero es la mitad de la parte de ese entrenamiento, no medio sueldo.** Está en `config_app.pago_coaches.tarde = 0.5` (`index.ts:7472-7479`, leído en `7481-7492`). Se configura en **Finanzas › Pago al equipo técnico**, con el interruptor «Cobrar la mitad al llegar tarde» (`finanzas/pago_coaches_screen.dart:379-386`) y su explicación (`:326-351`). Se aplica a quien quedó marcado «Tarde» en la lista (`index.ts:7580-7585`) y solo a entrenamientos. En **Reglas**, la tarjeta «Equipo técnico» solo dice si se paga y cómo (`pivots/reglas_liga_screen.dart:320-329`, texto en `174-184`): **no menciona la mitad por tarde**. El coach lo ve en «Mi estimado» (`coach/mi_estimado.dart:66-71`).

### 4. ¿Existe el formulario de inscripción rápida?

**Sí existe, pero hoy no sirve para ninguna liga que no sea Quindes.** Es `registro-express/` con la acción `inscribirPersonaExpress` (`index.ts:2357-2415`): pide equipamiento, clase o mes, nombre, WhatsApp y PIN de 4 dígitos, y da una clase gratis por teléfono (`index.ts:2381-2397`).
Problemas:
- **Cae siempre en Quindes**: ni la página ni sus llamadas mandan `liga` ni `equipo` (`registro-express/registro-express.js:287-304`) y `_ligaDelPedido` cae en Quindes por defecto (`index.ts:89-154`, el fallback en `154`). Lo comprobé creando una cuenta y quedó con `ligaId` de Quindes (por eso el aviso del inicio).
- **La clase elegida no se reserva**: el redirect lleva `tipo` y `fechas`, pero la app solo lee `token` (`sesion/sesion.dart:147-170`).
- **Sin correo y con PIN que vence el 18/12** (`index.ts:826`, `870`): si cierra sesión antes de crear contraseña, no tiene cómo volver.
- **No está enlazado desde ningún lado**: solo se llega por URL directa.
- **Sin equipo**: no usa el parámetro `equipo` para la categoría.

### 5. Si se borra la única persona de una liga

**La liga no se borra.** `eliminarCuenta` archiva la persona y borra sus datos personales, de salud y de contacto (`index.ts:2477-2502`), sin tocar `ligas`, `admins`, `config_tiers`, `asistencias` ni `config_app`. Probado en QA: de 9 personas a 8, los 2 equipos y los 25 eventos de diciembre quedaron iguales y QA Pivot siguió entrando. Si era la única Pivot, la liga puede quedar sin nadie que entre como persona; por la web puede seguir como admin puro si se autoeliminó, por la app no. No hay ninguna acción para borrar o limpiar una liga.

### 6. ¿Dos ligas o dos equipos con el mismo nombre?

**Ligas: sí, a propósito, y no rompe datos.** El `unique` está en el slug, no en el nombre (`supabase/migrations/20261117040000_varias_ligas_base.sql:11-20`); `crearLiga` busca un slug libre y avisa «¿Es la misma liga?» (`index.ts:5918-5929`, `app/lib/liga/crear_liga_screen.dart:440-473`). Todo se resuelve por `id` o `slug`, así que solo confunde.

**Equipos: sí, y se rompe.** No hay índice único (`20260823140431_config_tiers.sql:2-12`; `20261117040000_varias_ligas_base.sql:42-54`) y `upsertTier` no compara nombres (`index.ts:17563-17568`). Probado en QA: creé un «Equipo Mes» duplicado y `adminSetTierModo` pasó a responder «Ese equipo no existe en la liga.» porque usa `.maybeSingle()` (`index.ts:11730-11734`). Se rompen cobros (el nombre es la clave de `cobroEquipos`, `index.ts:5946-5950`), reglas por equipo (`graciaClases`, `porEquipo`, `queCuentaEquipos`, `historial_tier`), el roster y los puntos (`equipo.categoria` guarda el nombre), el selector de la app (`equipo/equipo_repo.dart:193-196` colapsa el mapa por nombre) y renombrar o borrar mueve a las personas de los dos (`index.ts:17570-17574`, `:17583-17586`, `:8680-8701`). Además se pueden crear dos equipos iniciales porque `upsertTier` no desmarca el anterior (`index.ts:17544`), y entonces `inscribirPersona` falla por `.maybeSingle()` (`index.ts:2305`).
Los nombres de personas no se pueden repetir: `username` es la clave primaria y los tres caminos de alta lo revisan (`index.ts:2264-2268`, `2388-2389`, `5913-5914`). `_mapaEquipoPorNombre` es de personas, no de equipos (`index.ts:431-441`).

### 7. Fondos de viaje: ¿dónde ve cada persona cuánto lleva recibido?

**En ningún lado.** Solo un Pivot con el área de Finanzas ve una **proyección**: Liga › Equipos › (equipo) › «DE TODA LA LIGA» › Fondos de viaje (`pivots/categorias_screen.dart:1958-1963`) › viaje › «Ver reparto» (`finanzas/tesoreria_screen.dart:2681-2698`). Ese monto se recalcula al abrir y **no se guarda**: `guardarFondo` solo guarda nombre, monto, fechas y tramos (`index.ts:10910-10913`) y el reparto sale de `_repartoFondo` en el momento (`index.ts:10922-10961`). Una persona común no puede verlo: `adminTesoreria` exige `adminToken` (`index.ts:10447-10448`) y el área `finanzas` (`index.ts:343`). `getDatosCompletos` devuelve `calificaFondosViaje` como sí/no (`index.ts:935-936`) pero ninguna pantalla lo muestra. Si se le paga a alguien, ese pago no queda registrado aquí.

### 8. Reglas que quedan puestas en una liga nueva sin haberlas elegido

`crearLiga` escribe un subconjunto (`index.ts:5890-6068`) y `REGLAS_LIGA_BASE` completa el resto (`index.ts:1276-1349`). Los valores reales:

- **Equipos**: `min_clases: 0`, `min_puntos: 0`, `logica: 'O'`, `ventana_meses: 2`, `orden` 1, 2, 3, `es_default` en el inicial, `meses_consecutivos_ascenso: 3`, `meses_gracia_demotion: 1`, `dividir_puntos_mitad: false`, `califica_fondos_viaje: false`, `requisitos: {}` y **sin `codigo_invitacion`** (la columna no tiene default y `crearLiga` no lo manda), así que el enlace de invitación de los equipos iniciales queda vacío.
- **Consecuencia**: con umbrales 0/0, todo el mundo cumple todos los equipos y el recálculo mensual manda a cada persona al primer equipo no inicial.
- **Corte de equipos**: `{modo: 'revisar', dia: 1, avisoDias: 7, autoAprobar: false}`; lo que el asistente responda sobre subir y bajar de equipo se descarta (`crear_liga_screen.dart:688` no lo lee `crearLiga`).
- **Puntos y rachas**: `valores_puntos` a tiempo 1 y tarde 0.5; `racha {cada: 3, puntos: 2}` activa; `toleranciaMin: 15`; `tardeCuentaClase: true`; `rankingVisible: true`; `inactividadDias: 30`; `rectificacionDias: 7`.
- **Cobros**: `cuotaVenceDia: 0`, `cuotaRecargo: 0` (fijo, único), `graciaClases: {}`, `cuotaGraciaDias: 0`, `recompensaPago` inactiva con 1 punto configurado, `cobroEquipos` en `sin_cobro` salvo lo elegido.
- **Pago al equipo técnico**: inactivo, con 25 % y `tarde: 0.5` ya configurados (`index.ts:7494-7508`).
- **Reservas**: 6 clases visibles, cierre 2 horas antes, cupón de cancelación 60 minutos, clase de bienvenida y vuelta del cupón activadas, reserva sin aprobar 2 horas, `deudaModo: 'asistire'`.
- **Asistencia**: `eventosMinPersonas: 5`, `estados` con lesionadx, de viaje, ausente, enfermedad, situación personal y otro, y sus reglas de congelar o eximir cuota; `personalPremios` vencido desde el 11/12/2026; ninguna fila en `reglas_asistencia` (sin asistencia anticipada hasta que alguien la cree).
- **Salud y seguros**: se insertan datos de ejemplo. En Ecuador: `atención médica ['MSP (Ministerio de Salud Pública)', 'IESS', 'Seguro Privado']` y `seguros privados ['Saludsa', 'Ecuasanitas', 'Humana', 'BMI del Ecuador', 'Confiamed', 'BUPA Ecuador', 'Pan American Life', 'CruzBlanca']` (`index.ts:5976-5977`). Fuera de Ecuador: `['Sistema público de salud', 'Seguro Privado']` y `[]`.
- **Otros**: `login_correo: 'true'`, `solicitudes_pivots: 'auto'`, `personalPagaCuota: false`, `coachActivo: true`, `finanzasActiva: true`, zona `America/Guayaquil`, moneda `$`/`USD`, país `EC` si no se manda.
- **Inventario**: no se crean listas ni reglas de préstamo; si después se crea una lista sin regla, el préstamo queda en `'excepcional'` y lo aprueba un Pivot (`index.ts:4207`, `4219`).

### 9. Cuenta creada con correo y sin contraseña

**No queda sin forma de entrar mientras el inicio con código por correo esté encendido, que es el valor por defecto** (`login_correo: 'true'`, `index.ts:5988`). Vuelve con un código al mismo correo (`enviarCodigoCorreo` `index.ts:775-782`, `verificarCodigoCorreo` `784-802`) o con Google si el correo es de Google (`loginGoogle` `712-741`). `inscribirPersona` no pide contraseña (`index.ts:2246-2354`; la app manda nombre, teléfono y correo, `sesion/sesion.dart:279-297`).
**No existe «olvidé mi contraseña»** ni forma de crear una contraseña sin sesión: `cambiarPassword` exige sesión y, si ya hay contraseña, la actual (`index.ts:1204-1217`). Si alguien apaga `login_correo` y el correo no es de Google, la cuenta queda sin forma de entrar; y si pierde el acceso al correo, tampoco hay recuperación.

### 10. Código que ya no se usa (no se borró nada)

- **5 archivos sin importadores**: `core/diseno.dart`, `core/fondo_dinamico.dart`, `core/menu_acciones.dart`, `pivots/icono_bandeja.dart` y `tareas/recurrentes_screen.dart`.
- **6 funciones sin llamadas**: `coach/coach_screen.dart:1652` (`elegirEquipoPlan`), `coach/mi_progreso_piezas.dart:373` (`faltaParaNivel`), `pivots/buscador_liga.dart:252` (`entradasEquipos`), `pivots/categorias_screen.dart:101` (`textoRequisitosEquipo`), `pivots/editores_liga.dart:262` (`textoGracia`) y `pivots/recompensas_screen.dart:32` (`resumenRecompensa`).
- **12 clases sin uso**: `FondoDinamico`, `AccionMenu`, `MenuAcciones`, `IconoBandeja`, `RecurrentesScreen`, `FranjaVidrio`, `VeloEstado`, `GrupoHerramientasLiga`, `TraerTarjeta`, `GirarRuletaTarjeta`, `ChipAlcance` y `BarraEtapas` (con sus constantes `duracionAsistente` y `curvaAsistente`, `liga/crear_liga_widgets.dart:12-13`).
- **20 acciones del servidor que no llama nadie** (ni la app, ni la web vieja, ni un cron): `getDatosPersona`, `getNombres`, `estadoLigas`, `verificarEmailDisponible`, `adminEliminarVenue`, `getProximosEntrenamientos`, `adminRegistrarIngreso`, `adminRegistrarEgreso`, `adminGetEstadoPagosMes`, `adminGetPagosAnual`, `adminGetBalanceFinanciero`, `crearSolicitudPago`, `adminGetSolicitudesPago`, `adminResolverSolicitudPago`, `adminRecalcularStats`, `solicitarLesion`, `pushOffseasonCreado`, `cronProbarWftda`, `pushAsistenciaCambio` y `pushSolicitudPendiente`.
- **38 acciones que solo usa la web vieja congelada** y 8 que siguen vivas por cron u otra función (no se borran).

## Tareas mal marcadas (13/12/2026)

Consulta de solo lectura a la Liga de prueba QA (`0a000000-0000-4000-8000-0000000000aa`), con la cuenta QA Pivot, por la API (`adminGetTareasActivas` y `getTareasApp`), el 13/12/2026 a las 21:30 (hora Ecuador).

**Hoy no queda ninguna tarea mal marcada en la liga de prueba.** Esto es lo que devolvió la API:

| Tarea | id | estado | puntos | cupos | vence | quién la tiene |
|---|---|---|---|---|---|---|
| QA Tarea bloque 2 | `c9a237ef-a53d-4ed3-81af-c68c56883acf` | no_iniciada | 1 | 2 | 20/12/2026 | nadie |
| QA3 recurrente editada | `22ae2bbe-7f15-42ce-a755-13bd826d828d` | en_progreso | 5 | 2 | 18/12/2026 | QA Coach, iniciada |
| QA3 tomar y soltar | `28c52d10-3123-4068-98b6-18a73586e573` | en_progreso | 2 | 2 | 30/12/2026 | QA Mes, iniciada |

- `adminGetTareasActivas` no muestra ninguna asignación con estado `aprobada` en esas 3 tareas: las únicas asignaciones son las 2 `iniciada` de la tabla.
- `getTareasApp` con QA Pivot devuelve `misTareas: []`, `terminadas: []` y `baul: []`; el tablero son esas 3 tareas con 2, 1 y 1 cupos libres.
- Las 7 tareas archivadas están bien: 4 tienen una asignación `aprobada` de QA Coach (`QA36 tarea tarde`, `QA3 restitucion puntos`, `QA3 puntos tarde` y `QA3 revision`) y 3 no tienen personas (`QA3 limite 3`, `QA3 limite 2` y `QA3 archivar`). Ninguna tarea archivada tiene una aprobada sin archivar ni al revés.
- El caso A2 del 12/12 (una tarea de 2 cupos que QA Coach aprobó y QA Mes soltó, con la aprobada de Coach intacta) ya no se puede listar: esa tarea no aparece ni en `adminGetTareasActivas` ni en `getTareasArchivadas`, así que se borró o se le quitó la aprobación después de aquella prueba. La única tarea de la liga que coincide con el caso (2 cupos) es `QA3 tomar y soltar`, pero hoy no tiene la aprobada de Coach, así que si era esa ya se limpió.
- Para que Victor decida: no hay filas viejas mal marcadas que corregir a mano en este momento. La migración nueva (`20261214090000_cron_tareas_no_expira_hechas.sql`, todavía sin aplicar) solo evita que vuelva a pasar desde hoy y no toca filas, puntos ni montos ya pagados.
