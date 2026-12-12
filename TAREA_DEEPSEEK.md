# Tarea para DeepSeek (12/12/2026, preparada por Claude)

Lee primero `AGENTS.md` completo, las secciones de arriba de `MANIFEST.md` y `QA_V1.md`. Haz `git pull --rebase` antes de empezar y antes de cada commit.

**En esta tarea solo pruebas y reportas.** Los cambios de código que ya acordaste con Victor (FABs, «premios», logo de la liga) y los archivos que Claude te liberó (`timeline_screen.dart`, `secciones_fijas.dart`, `tabs_flotantes.dart` y `categorias_screen.dart` salvo `_NuevoEquipoAsistente`) van aparte. **No toques** `core/espacio_barra.dart` ni ningún asistente: crear evento, temporada de descanso, Social o fiesta, `_NuevoEquipoAsistente`, pagos (`reserva_screen.dart`), crear liga, crear tarea, cursos, bienvenida ni `core/asistente.dart`: Claude los está construyendo.

Reglas de siempre:
- Solo la liga de prueba `liga-prueba-qa` (id `0a000000-0000-4000-8000-0000000000aa`). Nunca Quindes Volcánicos.
- Todo insert manual con `liga_id` explícito.
- Prueba por la API con las cuentas de la pestaña «Liga de prueba QA» del doc, como lo hace la app.
- Numeración desde QA-042, con el formato de siempre (gravedad, pantalla, rol, pasos, esperado, pasó y causa con archivo y línea).
- Dinero, reservas, cobros y puntos: no los arregles; anótalos con causa y los arregla Claude.
- Reporta al terminar cada bloque (commit en español y push), sin esperar al final.

## Parte A: comprobar los arreglos de ayer

Vuelve a probar con la API, con los mismos pasos de cada bug, y escribe debajo de cada uno «Comprobado (12/12, DeepSeek)» o «Sigue fallando: …»:
- QA-027: un curso o fiesta en «Cancha de prueba» ya no esconde las clases (getFechasDisponibles y getInventario).
- QA-028: guardarReserva con un id «EV-…» guarda una reserva de clase de $5 para QA Clase y rechaza la mensual en un equipo por clase.
- QA-029: cancelar con motivo guarda `motivo_cancelacion` y getEventosRango lo devuelve.
- QA-030: reactivar un evento cancelado lo deja en «Próximo» y la gente puede responder.
- QA-031: Asistiré en un evento cancelado se rechaza (y con `origenAuto` se omite sin error).
- QA-032: soltarTarea sobre una tarea que no tienes tomada da error.
- QA-033: inscribirseCurso en un curso que no es para ti da error.
- QA-034: getTareasArchivadas, getTareasPendientesValidacion y adminGetTareasRecurrentes sin sesión de Pivot, o con un Pivot sin el área de tareas (QA Finanzas), dan error; getMisTareas devuelve solo las de la cuenta del token.
- QA-036: quitar la aprobación de una tarea entregada tarde resta lo que se acreditó, no los puntos originales.

## Parte B: bloque 4, fiestas y eventos sociales

Con QA Pivot crea una fiesta y un cumpleaños sorpresa (socialCrear, como la app). Prueba con QA Mes, QA Clase, QA Coach y QA Personal:
- Invitados: solo quienes están invitados la ven (por equipo, por personas y toda la liga).
- Sorpresa: la persona homenajeada y quienes no deben enterarse ven el nombre neutro y no ven los mensajes ni el regalo.
- Qué lleva cada quien: anotar, cupos, sección llena, quitar lo anotado, reintento sin duplicar.
- Amigo secreto: inscripción, cierre, sorteo por quien organiza, que nadie se saque a sí mismx ni a las personas que no se pueden tocar, pistas.
- Regalo robado, playlist, +1 con enlace (límite e invitación pendiente), preguntas («¿Dudas? Pregúntales»).
- Permisos de quienes organizan (solo lo que se les dio) y que una fiesta de alguien que no es Pivot quede por aprobar.
- No asistiré en una fiesta: qué pasa con el amigo secreto y la comida.

## Parte C: bloque 6, Liga

Con cada rol, revisa por la API lo que devuelve cada lectura de Liga (equipos, fichas, Equipo técnico, Personal de liga, Pivots de la liga, Comunidad, Inventario, Reglas):
- Cada rol ve solo lo suyo. La información de emergencia y de salud solo la ven Pivots (busca cualquier acción que la devuelva a otro rol).
- Datos sensibles: que ninguna lectura pública devuelva teléfono, dirección, documento ni datos de salud.
- Personal de liga (Oficiales): registrarse con el enlace, aparecer en su grupo y no en un equipo, no pagar cuota.
- Inventario: préstamo, devolución y recordatorio; que una persona no pueda registrar préstamos de otra.

## Parte D: bloque 7, Finanzas (solo reportar)

Con QA Pivot y QA Finanzas: registrar pago, anular con motivo (nada se borra), cuotas del mes, pago al equipo técnico, Tesorería y fondos de viaje, cierre anual. Compara cada monto mostrado con el que queda en la base. Con QA Mes y QA Clase, que no puedan llamar a ninguna acción de Finanzas.

## Al terminar

Deja este archivo con cada parte marcada «Hecho» o «Falta: …», y una línea por bloque en la sección «Bloques» de `QA_RESULTADOS.md`. No lo borres: Claude lo lee y lo borra.

## Estado (DeepSeek, 12/12)

- **Parte A (comprobar los arreglos): Hecho.** Los nueve bugs (QA-027 a QA-034 y QA-036) quedaron comprobados por la API en la liga de prueba; está anotado uno por uno en QA_RESULTADOS.md, sección «Comprobación de los arreglos».
- **Parte B (bloque 4, fiestas): Hecho.** Invitados, sorpresa, Qué lleva, amigo secreto, regalo robado, playlist, +1, preguntas, permisos y no asistiré. Tres hallazgos: QA-042, QA-043 y QA-044. Sin probar: aprobación de una fiesta creada por alguien que no es Pivot (ese flujo no existe hoy), avisos push reales y el cierre del amigo secreto por fecha.
- **Parte C (bloque 6, Liga): Hecho.** Cinco hallazgos: QA-045 (Bloquea, getEquipo sin sesión devuelve teléfonos y correos), QA-046, QA-047, QA-048 y QA-049. Lo demás cumple: salud y emergencia solo con Pivots y su área, y el Inventario no deja tocar lo ajeno.
- **Parte D (bloque 7, Finanzas): Hecho, solo reporte.** Dos hallazgos: QA-050 (cierre anual con saldos de hoy) y QA-051 (cursos contados como clases). Los montos coincidieron con la base y lo anulado quedó anulado con motivo.

Los cambios de código que van aparte (línea de 1 px, desplegables, pestañas de Liga, FABs, «premios» y logo de la liga) siguen en curso por el lead.

## Estado del 12/12 (tarde, DeepSeek)

- **Cierre de arreglos: Hecho.** QA-043, QA-045 y QA-048 comprobados con la respuesta exacta; QA-047, QA-050 y QA-051 con el detalle completo y la causa en el código.
- **Barrido de seguridad: Hecho.** 71 acciones en cuatro formas; QA-080 a QA-093. Dos Bloquea por datos reales sin sesión: getEventosRango y getNombres.
- **Registrar un pago: Hecho.** QA-060 a QA-063; lo demás sin hallazgos.
- **Partidos, torneos y triangulares: Hecho.** QA-070 a QA-077; QA-070 es Bloquea (rearmar borra un marcador jugado).
- **Niveles de Habilidades: en pausa** por pedido de Victor; queda para el jueves.
