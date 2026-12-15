# Reparto de trabajo para la beta (13-12-2026)

Antes de empezar, lean AGENTS.md completo y síganlo. Trabajen solo en lo suyo. Cada uno hace sus cambios, corre `flutter analyze` y `flutter test` en `app/`, actualiza CHANGELOG.md, hace commit en español y push. Si algo no está claro, no lo inventen: escríbanlo en la pestaña Preguntas del doc.

---

## Kilo: cambios chicos de texto y espacio

Busca el texto exacto y reemplázalo. No cambies nada más en esos archivos.

1. `app/lib/core/asistente.dart` (línea ~39) y `app/lib/liga/crear_liga_screen.dart` (línea ~846): `'Saltar: lo hago después'` pasa a `'Omitir'`. Actualiza también el comentario de la línea ~42 de asistente.dart.
2. `app/lib/liga/crear_liga_screen.dart` (línea ~1162): borra la fila completa `(Symbols.skip_next_rounded, 'Puedes saltar cualquier pregunta o terminar cuando quieras.'),`.
3. Mismo archivo (línea ~1365): `'¿Usan puntos por asistencia?'` pasa a `'¿Usarán puntos por asistencia?'`. En las opciones de esa pregunta, `Usamos puntos` pasa a `Usaremos puntos`.
4. Mismo archivo: en el paso de crear los equipos, borra el subtítulo que empieza con «Por ejemplo A, B, principiantes» (búscalo con «principiantes»).
5. Mismo archivo, paso «Tu liga en Pivot» (paso 9): borra el subtítulo que está debajo del título.
6. Mismo archivo (línea ~1948), pantalla final «No lo hagas sin ayuda»: deja un solo botón que diga `¡Listo!` y que haga lo mismo que hoy hace el botón que lleva al calendario. Borra el otro botón.
7. `app/lib/coach/coach_screen.dart`: cuando se ve el progreso de otra persona (no el propio), el título «Tu feedback» debe decir «Feedback». Busca «Tu feedback» y usa la variable que ya indica si es la propia persona.
8. Equipamiento (buscar «retenido» o el paso 1 del asistente de equipamiento): el buscador del paso 1 queda tapado por el difuminado de arriba. Agrégale espacio arriba (por ejemplo `SizedBox(height: 12)` antes del buscador) para que quede debajo del difuminado.

---

## DeepSeek, parte A: revisar y reportar (sin cambiar código)

Escribe los resultados en `QA_RESULTADOS.md`, en una sección nueva «Revisión para la beta (fecha)», con el archivo y la línea de cada hallazgo.

1. Lee MANIFEST.md y CHANGELOG.md desde el 11-12-2026 y compáralos con el código: ¿qué quedó hecho de verdad de la tarea grande del 11 (28 puntos de estilo)? Lista lo hecho y lo que falta.
2. Tareas del calendario que la persona sí hizo pero aparecen como «vencidas» y «nadie las tomó»: busca la causa en la app (`app/lib/tareas/`) y en el servidor (`supabase/functions/api/index.ts`). Revisa los datos con SQL de solo lectura. ¿Es un bug? ¿Dónde está?
3. ¿Existe la regla de que el personal técnico que llega tarde a dar clase recibe medio pago? ¿Dónde se configura y dónde se ve en Reglas?
4. ¿Existe el formulario de inscripción rápida (nombre y teléfono, una clase gratis, y después completar la cuenta en la app)? ¿Funciona?
5. Si se borra la única persona de una liga, ¿qué pasa con la liga? ¿Queda sin nadie?
6. ¿Puede haber dos ligas o dos equipos con el mismo nombre? ¿Algo se rompe si pasa?
7. Fondos de viaje: ¿dónde ve cada persona cuánto lleva recibido?
8. Al crear una liga nueva, ¿qué reglas quedan puestas sin que nadie las haya elegido (subir y bajar de equipo, rachas, recompensas, préstamo, salud y seguros, etc.)? Lista cada una con su valor.
9. Si alguien crea la cuenta con correo y nunca pone contraseña, ¿cómo vuelve a entrar después de cerrar sesión?
10. Código que ya no se usa (archivos, funciones o acciones del servidor que nadie llama). Lista lo que se podría borrar. No borres nada.

## DeepSeek, parte B: cambios

Hazlos después de la parte A, uno por commit.

1. En la tarjeta de un evento o fiesta en el calendario, el número de asistentes debe contar también a lxs invitadxs.
2. El código de confirmación al crear una liga con correo debe tener 4 dígitos en vez de 8. Que venza a los 10 minutos y que permita como máximo 5 intentos. Cambia el servidor y la app.
3. Estados vacíos: donde una sección no tiene datos (calendario sin eventos, estadísticas sin datos, salud y seguros, etc.), muestra una tarjeta `TarjetaCrear` (`core/encabezado_seccion.dart`) con título, un párrafo corto y, si la persona puede crear, el botón de crear. Copia el patrón de Cursos cuando no hay cursos. Textos:
   - calendario: «Está un poco vacío…»
   - estadísticas: «Aún no tienes estadísticas», con el párrafo «Participa en las actividades de tu equipo. Si en tu equipo se ganan puntos o hay eventos, lo verás aquí.»
4. Al crear una liga no se debe crear ningún dato de ejemplo («Sistema de salud público», «Seguro privado» u otros). Si la persona no configuró algo, queda vacío y se ve el estado vacío del punto 3. No borres esos datos de ligas que ya existen.
5. Los recordatorios que salen en hoja de abajo (por ejemplo «Completa tu perfil») no deben aparecer mientras la persona está dentro de un asistente o editando algo.

6. Tareas que vencen aunque alguien las hizo (hallazgo A2): el cron de las 6:00 no debe expirar una tarea que tiene una asignación activa o terminada, y una tarea terminada no se vuelve a ofrecer a nadie. Agrega un test. No cambies montos ya pagados ni filas antiguas: solo la regla desde hoy, y en QA_RESULTADOS.md anota qué tareas reales quedaron mal marcadas, para que Victor decida.
7. Nombres de equipo repetidos (hallazgo A6): no permitas crear ni renombrar un equipo con un nombre que ya existe en la misma liga (sin distinguir mayúsculas ni espacios), en la app y en el servidor, con un mensaje claro.
8. El test de la línea de la barra que falla por un desborde en el Calendario (lo reportó Kilo): encuentra el desborde y arréglalo en la pantalla, no en el test.

No toques: crear liga (salvo el punto 4), reglas, dinero, cuentas e inicio de sesión. Eso lo hace Claude.

---

## Plan de lanzamiento (Victor, 13-12-2026)

La beta cerrada se movió al **lunes 21-12-2026**: primero Quindes (Progreso prendido) y las ligas de Argentina y México. Progreso y Partidos quedan apagados por defecto en ligas nuevas; Partidos y el Reglamento, fuera de la beta.

- **Jueves 17 y viernes 18 (Claude):** puntos 11 (textos legales), 7 (sin Quindes por defecto), 2 (interruptor), 3 y 5.
- **Sábado 19 y domingo 20 (Claude):** punto 4 (propuesta de crear liga, aprobación de Victor y construcción), 8 (olvidé mi contraseña) y 6 (marcar asistencia).
- **Si nos acercamos al límite semanal:** primero sale el 6, después el 8. Del 1 al 5 y el 11 no se recortan. El 4 entra completo o queda para la primera actualización.
- **Lunes 21:** lanzamiento.

## Claude (en este orden)

1. Cuenta creada con correo y sin contraseña: que nunca quede sin forma de entrar.
2. Apagar Progreso, Partidos y Reglamento con un interruptor por liga, sin borrar código: apagados por defecto en ligas nuevas y Progreso prendido en Quindes. También quitar los avisos del reglamento.
3. Mostrar solo lo que la liga usa: si no cobra, sin reservas, excepción de cuota ni asistencia anticipada que dependa del cobro; si no presta equipamiento, sin Equipamiento en Mi perfil; si no usa puntos, sin rachas ni recompensas de puntos.
4. Crear liga sin reglas asumidas. Primero una propuesta para que Victor la apruebe.
5. Liga con un solo Pivot: sin solicitudes que nadie puede aprobar.
6. Marcar asistencia: solo quienes pusieron que asistirán, y arreglar el botón que tarda o no se aplica.
7. Que el servidor nunca caiga en Quindes por defecto: sin liga, la acción se rechaza (hallazgo A4, inscripción rápida).
8. «Olvidé mi contraseña» y no dejar apagar el código por correo si la cuenta no tiene contraseña ni Google (hallazgo A9).
9. Reglas por defecto de una liga nueva (hallazgo A8) y medio pago por llegar tarde visible en Reglas (A3): entran en la propuesta de crear liga.
10. Después de la beta: fondos de viaje recibidos guardados y visibles (A7).
11. Textos legales antes de Play Store: política de privacidad, términos, consentimiento para los datos de salud y emergencia al registrarse, y borrar la cuenta.


---

## Estado de la parte B de DeepSeek (14-12-2026)

Los ocho puntos quedaron hechos y publicados (release 1.0.523). Para que Claude lo tenga en cuenta al tocar lo suyo:

1. **Asistentes + invitadxs** (3c914242): la tarjeta del calendario suma los +1 solo en fiestas por empezar; en las terminadas sigue siendo la asistencia real. EstadoSocial.invitadosQueSuman() en eventos/social/social_repo.dart.
2. **Código por correo** (8bd7e7cc): se quedó en 6 dígitos (el mínimo de Supabase). El servidor cuenta 10 minutos y 5 intentos por correo en config_app (codigo_correo_<correo>), sin migracion; la app dice «Vence en 10 minutos y tienes 5 intentos». Victor ya puso 600 s en el panel y cambio el correo a 10 minutos.
3. **Estados vacios** (38601481): TarjetaCrear acepta oton y lTocar; se uso en Estadisticas, Salud y seguros, ficha de emergencia, Inventario y Comunidad. El calendario vacio no se hizo.
4. **Crear liga sin ejemplos** (8b5462bd): tencionMedica y segurosPrivados arrancan vacios en crearLiga (index.ts:5980). Lo demas de las reglas por defecto sigue igual y entra en la propuesta de Claude.
5. **Recordatorios** (820fb9ed): Navegacion.hayPantallaEncima y esperarInicio en core/navegacion.dart; la hoja de datos pendientes y la cadena de recordatorios esperan a estar en el inicio.
6. **Tareas hechas** (1d46afc2): 	omarTarea/
escatarTarea rechazan a quien ya la completo, cupos y asignados cuentan las aprobadas, y la app no ofrece una terminada. La migracion del cron (20261214090000_cron_tareas_no_expira_hechas.sql) **ya la aplico Victor** el 14/12 en el SQL Editor.
7. **Nombres de equipo** (dbbf4bb4): _normalizarNombreEquipo en el servidor y core/nombre_equipo.dart en la app; upsertTier y crearLiga rechazan repetidos con «Ya hay un equipo con ese nombre en la liga.». No limpia duplicados que ya existan: dminSetTierModo sigue fallando con dos equipos viejos con el mismo nombre.
8. **Desborde del calendario**: descartado por Victor.

Pendientes que siguen abiertos del QA y le tocan a Claude: QA-100 (lectura REST publica de log_asistencias, Bloquea), QA-126 (el token de Pivot sigue vivo al eliminar la cuenta, Bloquea), QA-070 («Volver a armar» borra un marcador jugado, Bloquea), y el resto de QA-042 a QA-135 anotados en QA_RESULTADOS.md. La parte A de la revision esta en la seccion «Revision para la beta» del mismo archivo.
