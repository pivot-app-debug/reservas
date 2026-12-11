# Resultados del QA de Pivot 1.0

Lo escribe DeepSeek siguiendo `QA_V1.md` (sección 6). Claude anota debajo de cada bug en qué versión quedó arreglado.

## Bloques

- Bloque 0, revisiones automáticas (10/12, b05b069): flutter analyze sin errores ni warnings; flutter test 86 de 86; voseo sin casos; 2 colores sueltos transparentes (core/intro.dart, eventos/widgets_comunes.dart), aceptables.
- Bloque 1, crear cuenta, crear liga y entrar (10/12, 3b49770b): 8 hallazgos, uno Bloquea (paso Entrenamientos), dos Graves de sesión e invitación y uno de premios. Entrar con usuario y contraseña funciona; la cuenta de Google con liga ya no puede crear otra.
- Bloque 9, notificaciones (10/12, 3b49770b): 8 hallazgos. Dos avisos no se envían nunca y varios abren la pantalla equivocada o ninguna.
- Bloque 10, sin conexión (10/12, 3b49770b): 8 hallazgos, uno Bloquea (un cambio rechazado se borra sin avisar). La cola se guarda al cerrar la app y se reintenta bien cuando el problema es de red.
- Bloque 2, calendario (11/12, 302a58b5): las seis cuentas entran con su rol; fiesta, tarea, curso y préstamo de Inventario creados por QA Pivot y visibles para las personas. Asistiré y No asistiré con QA Mes y QA Clase, y QA Pivot los ve y los cambia. Mes de $20 mostrado y cobrado igual, saldo a favor de $2 aplicado ($18), comprobante subido y clase de gracia: la primera pasa y la segunda pide pagar. Asistencia anticipada (origenAuto) deja una sola marca y no pisa una respuesta. Temporada de descanso quita y devuelve los eventos. Permisos cruzados y ficha de emergencia bien. Quedan 2 Bloquea en reservar clase y 2 Graves al cancelar y reactivar.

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

## Preguntas

Pregunta 1 (bloque 2): ¿Una cuota en revisión (comprobante subido, sin aprobar) debe habilitar todas las clases del mes? Hoy QA Mes pudo marcar Asistiré el 12/12 (la clase de gracia) y después también el 14 y el 16/12 con diciembre en «en_revision», sin que la clase de gracia limite nada. A) Que cuente como pagada hasta que un Pivot la rechace (lo de hoy). B) Que solo cuente la clase de gracia hasta que se apruebe el pago. C) Que deje marcar pero avise a los Pivots. Recomiendo B: es dinero y una cuota sin aprobar todavía no está pagada.
