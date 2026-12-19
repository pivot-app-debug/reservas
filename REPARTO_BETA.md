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
3. **Estados vacios** (38601481): TarjetaCrear acepta boton y alTocar; se uso en Estadisticas, Salud y seguros, ficha de emergencia, Inventario y Comunidad. El calendario vacio no se hizo.
4. **Crear liga sin ejemplos** (8b5462bd): atencionMedica y segurosPrivados arrancan vacios en crearLiga (index.ts:5980). Lo demas de las reglas por defecto sigue igual y entra en la propuesta de Claude.
5. **Recordatorios** (820fb9ed): Navegacion.hayPantallaEncima y esperarInicio en core/navegacion.dart; la hoja de datos pendientes y la cadena de recordatorios esperan a estar en el inicio.
6. **Tareas hechas** (1d46afc2): romarTarea/
escatarTarea rechazan a quien ya la completo, cupos y asignados cuentan las aprobadas, y la app no ofrece una terminada. La migracion del cron (20261214090000_cron_tareas_no_expira_hechas.sql) **ya la aplico Victor** el 14/12 en el SQL Editor.
7. **Nombres de equipo** (dbbf4bb4): _normalizarNombreEquipo en el servidor y core/nombre_equipo.dart en la app; upsertTier y crearLiga rechazan repetidos con «Ya hay un equipo con ese nombre en la liga.». No limpia duplicados que ya existan: adminSetTierModo sigue fallando con dos equipos viejos con el mismo nombre.
8. **Desborde del calendario**: descartado por Victor.

Pendientes que siguen abiertos del QA y le tocan a Claude: QA-100 (lectura REST publica de log_asistencias, Bloquea), QA-126 (el token de Pivot sigue vivo al eliminar la cuenta, Bloquea), QA-070 («Volver a armar» borra un marcador jugado, Bloquea), y el resto de QA-042 a QA-135 anotados en QA_RESULTADOS.md. La parte A de la revision esta en la seccion «Revision para la beta» del mismo archivo.


---

## Triaje de las notas de Victor (15-12-2026, hecho por DeepSeek)

Esto resume sus notas del 15/12 y reparte el trabajo. Lo que dice «Hecho» ya esta en main; lo que dice «Pendiente» es de quien se indica. Si algo cambia, se anota aca para que los tres lo vean.

### Hecho por DeepSeek (no repetir)

- Asistentes invitados en la tarjeta del calendario (B1, 3c914242).
- Tareas hechas que aparecian vencidas y sin nadie: servidor y cron (B6, 1d46afc2; migracion aplicada por Victor el 14/12).
- Salud y seguros de ejemplo al crear liga: ya no se inventan (B4, 8b5462bd).
- Recordatorios en hojas de abajo dentro de un asistente: ya no salen (B5, 820fb9ed).
- Codigo por correo: 6 digitos, 10 minutos y 5 intentos (B2, 8bd7e7cc). 4 digitos no se puede con Supabase.
- Estados vacios: Estadisticas, Salud y seguros, ficha de emergencia, Inventario y Comunidad (B3, 38601481). Falta el del calendario.
- Nombres de equipo repetidos: bloqueado en app y servidor (B7, dbbf4bb4).
- Personal de liga: sin SO, NSO, bench ni equipo tecnico; queda «Oficiales». Desplegable: «Pivots de la liga».
- Equipamiento: el asistente vuelve a Mi perfil.
- Mi perfil: guardar fijo sobre el teclado, aviso de cambios sin guardar, contrasena sin listado de requisitos, Enviar comentarios con barra, buscador que abre la edicion.
- Fecha del evento: salio de la barra y va en un pill; asistentes animados; tarjeta de Novedades arriba; playlist scrolleable; ojo redondo.
- Botones de agregar como FAB (Pruebas, Encuentro, Partido, tallas y piezas); sin FAB en Finanzas.
- Vista de Asistencia en linea con borradores; reglas con filtros en el buscador y reacomodo al abrir; «Recompensas por pagos a tiempo» en la tarjeta; cards de reglas de equipo con tres puntos.
- Registrar un pago: sin pills, varios meses, meses pagados ocultos; Historial de cambios con buscador y filtros en la barra; ventanas con fundido.
- Logo de liga por defecto con el del primer equipo, elegible o propio en Ajustes.
- Linea de 1 px de la barra, desplegables de Tareas como Contenidos y pestanas de Liga con scroll.

### Pendiente para DeepSeek (codigo, alcance claro)

1. Calendario vacio: TarjetaCrear «Esta un poco vacio...», parrafo corto y boton de crear evento.
2. Fecha en la card del evento: resumida («Lunes 14/12») antes de la hora y la ubicacion; si es relativa, «Manana» y nada mas.
3. Nav superior con arrastre entre pestanas, igual que la nav inferior.
4. Quitar bordes solidos: nav superior de Tareas y nav inferior de Que llevar.
5. Eventos cancelados: sin tachado en la barra, cancelado en pill completa, y quitar la seccion Plan del evento en los pasados.
6. Armar plan: informativo desplegable, logos de los equipos en Para quien, quitar Por nivel, cambiar Para personas por Personalizado debajo del ultimo equipo y quitar su subtitulo.
7. Reglas: boton de filtros grande y combinado con el buscador en un solo pill, como Calendario; arreglar el flujo de crear regla de equipo (si no es viable, quitar la opcion).
8. Asistencia anticipada: el parrafo va a una card informativa desplegable.
9. Wizard de tareas recurrentes igual al de eventos recurrentes.
10. Mi perfil: buscador con el mismo pill y tamano que el de Calendario.
11. FABs de Habilidades sin el brillo blanco de arriba.
12. «Nuevo, nueva o nueve» segun los pronombres de la persona.
13. Pills de rol en Estas trabajando: hacerlas mas legibles sin que se vean gigantes.
14. Ajustes de liga: campo de ciudad con lista por pais en vez de texto libre.
15. Estilo del mensaje del codigo de confirmacion (card legible).
16. Movimiento de la linea de la temporada de descanso.
17. Que llevar: el arrastre entre pestanas funcione tambien si el contenido no llega abajo.

### Pendiente para Claude (arquitectura, datos, seguridad)

- Bloquea del QA: QA-100 (lectura REST publica de log_asistencias), QA-126 (token de Pivot vivo al eliminar la cuenta) y QA-070 (Volver a armar borra un marcador jugado).
- Interruptores de Progreso, Partidos y Reglamento; avisos del reglamento fuera.
- Mostrar solo lo que la liga usa: sin equipamiento si no presta, sin reservas ni excepcion si no cobra, sin rachas si no usa puntos.
- Crear liga sin reglas asumidas; los pasos 4, 5, 6 y 10 del asistente (a que equipo entra lxs nuevxs, que equipo cobra que, cambios de equipo) hoy confunden y asumen; el modo rapido no debe pedir ni sufrir lo que no eligio.
- Modo rapido: no mostrar los bottom sheets de configurar perfil ni reglas los primeros dias.
- Bienvenida: iconos, slides y titulos como se pidio; eliminacion de la liga cuando se va la ultima persona y opcion de borrar la liga.
- Liga con un solo Pivot: sin solicitudes que nadie puede aprobar.
- Servidor sin Quindes por defecto (inscripcion rapida incluida).
- Olvide mi contrasena y cuentas sin contrasena; acceso con Google para cuentas de correo.
- Roles por tipo (jugadorx, personal tecnico, oficiales), solicitud para cambiar de tipo, solo los roles de la seccion en cada ficha y rol de capitan con icono.
- Cambiar el nombre de la liga usando el del primer equipo, como el logo.
- Recuento de invitados en eventos terminados (requiere servidor).
- Notificaciones solo para activas; ligas abandonadas (decidir aviso o no).
- Fondos de viaje: ver lo recibido; reparto aunque el equipo no cobre.
- Reglas: forma de explicar el medio pago por tarde; sanciones proporcionales; que no asuma reglas al crear la liga.
- Partidos: postulacion de oficiales y cuerpo tecnico, roster manual, caja solo si se vende, boton Comenzar partido, navegacion de la pantalla en vivo y roles de NSO.
- Progreso: que «Furia legal es nueva en el equipo» sea correcto; «Yo y La liga» dentro de una card; historial por rol; FAB de nueva evaluacion; pills de roles; evaluar guarda sin volver a sugerir.
- Equipamiento en Mi perfil solo si la liga presta.
- Roles en Mi perfil agrupados por tipo de persona.

### Pendiente para Kilo (textos y espacios chicos)

- Cambiar «premios» por «recompensas» en todo el asistente de crear liga.
- Logo de Google en el boton de crear liga, igual que en Android.
- Titulo «Invita a quien quieras» en la bienvenida.
- Textos de los slides de bienvenida (quitar dos frases y un slide de Progreso).

### Despues de la beta (sin dueno todavia)

- Asambleas (evento con minutas, votaciones y objetivos).
- Plantilla de curso FRESH.
- Personalizacion del marcador (temas y colores).
- Entorno de prueba separado de produccion.
- Textos legales por pais y precios.
- Borrar el codigo sin uso de la revision A10.

### Preguntas abiertas para Victor

1. Registrar un pago: en equipos que cobran por mes y por clase, se deja el enlace «Registrar una clase» (para quien vino sin reservar)? Y un mes en revision, se muestra marcado o se oculta?
2. Niveles de Habilidades: se hace ahora o el jueves? No borra habilidades.
3. Progreso y Partidos: quedan fuera de la beta y solo en Quindes?
4. Si el flujo de crear regla de equipo no se puede arreglar, se quita esa opcion?
5. Ligas abandonadas: aviso por correo o se dejan.


---

## Decisiones de Victor (15-12-2026) y estado de las migraciones

1. **Registrar un pago**: se queda el enlace (boton discreto, no una URL) «Registrar una clase». Se puede registrar mensual o por clase cuando el equipo cobra de las dos formas. **Aprobado.**
2. **Pagos dobles**: nunca dos pagos del mismo mes ni de la misma clase. Cada solicitud de pago y cada pago manual lleva su mes o su fecha de clase. Si hay una solicitud pendiente del mismo mes o clase y el Pivot registra uno manual, la pantalla le avisa antes y le ofrece aprobar la pendiente o crear la manual; si crea la manual, la pendiente se **anula con motivo** (no se borra). Lo resuelve Claude con DeepSeek en la logica de Finanzas.
3. **Reglas: crear regla de equipo** es **prioritario antes de la beta**. Se arregla el flujo y de ahi sale una propuesta de las reglas tal como se ven en Ajustes de liga y en el asistente de crear liga (con las notas de Victor sobre que se entiende y que no). Propuesta en Pro.
4. **Sanciones proporcionales**: **prioritario antes de la beta**. Propuesta en Pro: que la sancion se mida contra lo que de verdad se entreno (sin temporadas de descanso ni clases canceladas) y que sea una regla de la liga activada por defecto.
5. Aprobados y anotados para despues: ligas abandonadas, niveles de Habilidades, roles por tipo y capitan, recompensa por invitar con enlace, asambleas, plantilla FRESH.
6. **Entorno de testing/produccion**: lo ve Victor con Claude. El reparto de trabajo queda como esta.
7. **Migraciones pendientes** (consultadas por Victor el 15/12): falta aplicar 20261209140100_cron_sugerir_cancelar.sql (cron de sugerir cancelar), 20261209170000_asistencia_externa_automatica.sql (indice unico de externas) y 20261213060000_log_asistencias_sin_lectura_anon.sql (cierra la lectura publica de log_asistencias, QA-100). El resto de las de diciembre ya esta aplicado. Victor las pega en el SQL Editor.
8. **Verificacion visual**: Victor prueba en el telefono y confirma; cada tanda lleva su lista de que probar. Google, correo y el doc de Google los ve Victor o Claude.


### Migraciones: acuerdo con Victor (15-12-2026)

Victor aplica a mano, una por una, estas tres en el SQL Editor: 20261209140100_cron_sugerir_cancelar.sql (cron de sugerir cancelar), 20261209170000_asistencia_externa_automatica.sql (indice unico de externas) y 20261213060000_log_asistencias_sin_lectura_anon.sql (cierra la lectura publica de log_asistencias). El resto de las de diciembre ya esta aplicado. Queda anotado aca para que Claude lo sepa. **La de log_asistencias es la que cierra QA-100.**

### Para Claude: pendientes consolidados (que no queden cabos sueltos)

- **Bloquea:** QA-100 (lectura REST publica de log_asistencias; la migracion 20261213060000 la quita y Victor la aplica), QA-126 (el adminToken sigue vivo 12 horas al eliminar la cuenta), QA-070 (Volver a armar borra un marcador jugado).
- **Pagos dobles (pedido de Victor):** nunca dos pagos del mismo mes ni de la misma clase. Cada solicitud de pago y cada pago manual lleva su mes o fecha de clase; si hay una solicitud pendiente del mismo mes/clase y se registra uno manual, se avisa, se ofrece aprobar la pendiente o crear la manual, y si se crea la manual la pendiente se anula con motivo.
- **Reglas y crear liga (prioritario):** arreglar el flujo de crear regla de equipo y la propuesta de reglas en Ajustes y en el asistente. Propuesta en Pro.
- **Sanciones proporcionales (prioritario):** propuesta en Pro; que la sancion mida lo que se entreno de verdad, sin descanso ni canceladas, regla de la liga activada por defecto.
- **Beta:** Progreso, Partidos y Reglamento ocultos en ligas nuevas y prendidos en Quindes. Crear liga sin reglas asumidas, interruptores de secciones, servidor sin Quindes por defecto, olvide mi contrasena, roles por tipo y capitan: ya estan en la lista de arriba de este archivo y siguen siendo de Claude.
- **Aprobados para despues:** ligas abandonadas, niveles de Habilidades, recompensa por invitar con enlace, asambleas, plantilla FRESH, entorno de testing.
- **Lo que Victor y Claude ven fuera de esto:** Google, correo y el doc de Google; verificacion visual en el telefono la hace Victor.


### Migraciones: resultados de Victor (15-12-2026)

- 20261209170000_asistencia_externa_automatica.sql: **aplicada.**
- 20261213060000_log_asistencias_sin_lectura_anon.sql: **aplicada.** log_asistencias quedo solo con la politica liga_aislada; ya no se lee con la clave publica.
- 20261209140100_cron_sugerir_cancelar.sql: **falta.** El primer intento fallo porque se pego con un cuarto argumento (rrue) que cron.schedule no acepta; se corrige pegando la version de tres argumentos del archivo. El trabajo se llama sugerir-cancelar y corre cada 15 minutos.
- **QA-100 queda a medias**: asistencias sigue con la politica anon_lee_asistencias (
oles = {anon}, cmd = SELECT, qual = true). Hay que quitarla, pero la app lee asistencias por REST (eventos_repo.dart), asi que Claude tiene que pasarla a una accion del servidor antes de quitarla o esas pantallas dejan de cargar. Es de Claude.


### Estado de los 17 puntos (15-12-2026, tras revisarlos en el codigo)

1. Calendario vacio: **Hecho** (4c4637ee).
2. Fecha corta en la card: **Hecho** (4c4637ee).
3. Arrastre en la nav superior: **Hecho** (95cca9c5). TabsFlotantes y ZonaArrastrePestanas: sigue al dedo en Calendario, Liga, Progreso y Yo / La liga.
4. Bordes solidos de Tareas y Que llevar: **Hecho** (tests de por medio).
5. Cancelados (tachado, pill doble y Plan del evento): **Hecho** (d67d5cb4).
6. Armar plan (logos, sin Por nivel, Personalizado): **Hecho** (d518c7ff).
7. Reglas (filtro grande en un pill y crear regla de equipo): **A medias**, prioritario.
8. Card de Asistencia anticipada: **Hecho** (d67d5cb4).
9. Wizard de tareas recurrentes: **Hecho** en la app; **Falta** que el servidor acepte varios dias de la semana (Claude).
10. Buscador de Mi perfil igual al de Calendario: **Hecho** (47c3d526).
11. FABs de Habilidades sin brillo: **Hecho** (47c3d526).
12. Nuevo / Nueva / Nueve: **Hecho** (47c3d526).
13. Pills de rol mas legibles: **Hecho** (47c3d526).
14. Ciudad con lista por pais: **Hecho** en Ajustes de la liga, en la vista de Ajustes de Equipo y en el campo de ciudad de Tu liga en el directorio (`core/ciudades.dart`, `ajustes/campos.dart` `elegirCiudad`: lista del pais y «Otra»; texto libre si el pais no tiene lista). **Falta** en crear liga: sigue con texto libre porque ese archivo es de Claude; puede usar el mismo `elegirCiudad`.
15. Estilo del mensaje del codigo: **Falta**, pero toca inicio de sesion y crear liga, que son de Claude.
16. Linea de la temporada de descanso: **Hecho**.
17. Arrastre de Que llevar si el contenido no llega abajo: **Hecho**.


### Respuestas de Victor a las preguntas de Claude (15-12-2026)

- #31 juntar Fecha y Horario en «Cuándo»: **si**. #30 crear sin piezas: **si**. #32 prestamo de equipamiento: **asi esta bien**. #36 Freshmeat de 8 semanas: **A**. #37 estado al crear y puntos al momento: **A**. #4 nombres de pasos: **ok**.
- #29 temporada de descanso: **A** (mantener «no cuenta» y sumar «empezar de 0»). #27 cuota en revision: **A**. Excepcion de cuota solo en equipos que cobran y para mes y clase: **si**. #39 cierre anual: **A**.
- #1 Reglamento tipo Duolingo: **orden por tandas ok** (despues de la beta). #2 tarjeta de rendimiento del equipo tecnico: **A** (despues de la beta). #3 selector jugador / equipo tecnico: **A** (despues de la beta).
- #26 Baul solo si tiene tareas: **A**. #28 eventos reactivados: **A**, que Claude pase la lista. Tareas mal marcadas: **opcion 1** (pasarlas a Terminadas con quien las hizo). #38 lecturas con clave publica: **A**, quitar las cuatro el dia de la beta. Ciudades: **A** (lista por pais + Otra). Ligas abandonadas: **si** (aviso 6 meses, archivo 12, borrado solo a pedido).
- **Inscripcion rapida**: pendiente de la explicacion de DeepSeek; recomendacion: ocultarla en la beta y arreglarla despues.
- **#35 Crear liga v2**: pendiente. Recomendacion de DeepSeek: **B** (reglas de equipo solo en Paso a paso; en Rapido quedan vacias y se ajustan en Reglas).


### Registro express: definicion para despues de la beta (Victor, 15-12-2026)

Mientras tanto sigue como esta y funciona en Quindes. Para despues del lanzamiento en Play Store, junto con los demas pendientes:

1. Se usa **una sola vez** por persona: la segunda vez que quiera anotarse a una clase ya tiene que descargar la app y completar su registro ahi.
2. Solo sirve para **reservar por clase**, no por mes.
3. Tiene que registrar si la persona **necesita equipamiento y cual**, segun lo que haya disponible.
4. El **nombre y el telefono son obligatorios** para crear el perfil; sin eso no se le da otra clase gratis (evita que alguien se registre de nuevo para otra clase gratis).

No hay que implementarlo ahora; queda anotado para que no se pierda.

### #35 Crear liga v2: decision de Victor

**Opcion B**: las reglas de equipo (requisitos, periodo, subir y bajar) se preguntan solo en **Paso a paso**. En **Rapido** la liga nace sin requisitos y se ajustan despues en Reglas. Condicion: el Rapido tiene que explicar bien que se va a crear la liga y como se ponen las reglas despues (una linea en el Resumen y en la pantalla final). Entra en la propuesta de reglas que hace DeepSeek en Pro.


### Propuesta de reglas y sanciones (DeepSeek, Pro, 15-12-2026)

La propuesta completa esta en **PROPUESTA_REGLAS.md** (sin codigo, para aprobar). Resumen:
- Reglas: una sola pantalla con 6 tarjetas, cada una explicando que es, a quien aplica y como se cambia; arreglar el FAB de crear regla (quitar «Requisitos de un equipo», que no crea nada, y editar requisitos desde la tarjeta Equipos); crear liga con la opcion B ya aprobada.
- Sanciones proporcionales: que el mes que cuenta para subir y bajar se mida contra lo que se entreno de verdad (sin temporada de descanso ni clases canceladas), con una regla por liga activada por defecto. Quedan 4 preguntas para Victor.


### Sanciones proporcionales: estado real (15-12-2026, DeepSeek Pro)

- En el servidor YA esta el ajuste: evaluarCumpleTier() y clasesQueHubo() en supabase/functions/recalcular-categorias/index.ts hacen que el minimo no supere lo que de verdad hubo (min(requisito, clases que hubo)), y las clases canceladas y el descanso ya se excluyen.
- Pendiente de definir con Victor: si el minimo se queda como **tope** (nunca mas que lo que hubo) o como **fraccion** del mes normal redondeada hacia arriba. Dan distinto: Quindes pide 3, en diciembre hubo 2 clases -> tope da 2, fraccion da 1.
- Falta: el texto en la tarjeta Equipos que lo explique, y el tercer modo **Reiniciar** de la temporada de descanso (los 3 modos: pausa / sigue contando / reiniciar).


### Cierre de sanciones y reglas (15-12-2026, DeepSeek Pro)

- Decision de Victor: se usa **tope** (el minimo nunca supera lo que hubo), que ya estaba en el servidor; solo se aclaro en el texto de la tarjeta Equipos (0b5dde66).
- Temporada de descanso con 3 modos: Pausa, Sigue contando y Reiniciar al terminar (0b5dde66). La temporada de Quindes actual queda como esta (pausa).
- La explicacion del caso en el resumen de cada persona queda para despues de la beta (Progreso > Resumen, que sale fuera de la beta).
- De mi lado no queda mas codigo de esta tanda. Siguen de Claude: crear liga sin reglas asumidas (puntos 4 y 9), los interruptores, el punto 15 (estilo del codigo) y el punto 9 de servidor (recurrentes con varios dias).


### Cinco pendientes visuales del doc (15-12-2026, DeepSeek)

Hechos y publicados, con tests:
1. Finanzas Movimientos: buscador y filtros en un solo pill de iconos, titulo en su pill, sin campo visible ni icono de descarga; el contenido pasa por debajo del resumen (MascaraFija). (1233481d)
2. Tabs dinamicos: GrupoConectado anima el elegido (1.0) y achica los otros (0.9), como la nav inferior. Aplica a Error/Idea/Otro, Yo/Liga y asistencia. (13e5c4f3)
3. Nuevo evento, detalle: vista previa de la tarjeta y «Descripcion» en vez de «Descripcion (opcional)». Los textos viejos («Opcional. Asi se vera en el calendario», «Nota para el equipo») ya no existian en el codigo. (7d7d50ce)
4. Fecha vacia: elegirFecha abre en modo anio; los llamadores pasan el valor real. Arregla lo de «nuevo en el equipo» por aceptar el calendario sin cambiar el anio. (b5b47618)
5. Tareas Archivadas: ultimas 3 con «Ver todas» (subseccion con buscador y filtros por fecha, area y personas); borde solido al hacer scroll corregido en SeccionesFijas y en Contenidos. (e76aea9a)

### Auditoria de lo de Kilo (15-12-2026, DeepSeek)

- Crear liga: boton «Omitir», sin «Puedes saltar cualquier pregunta», sin subtitulos en Tus equipos y Tu liga en Pivot, pregunta «¿Usaran puntos por asistencia?» con «Si, usaremos puntos» / «No usaremos puntos», y boton final «¡Listo!». **Correcto.**
- Progreso: el feedback propio dice «Tu feedback» y el de otra persona «Feedback». **Correcto.**
- Equipamiento, Retenido: el buscador del primer paso tiene aire arriba. **Correcto.**
- Queda un «Saltar» en coach_screen.dart:3974 (Evaluar). No estaba en la lista de Kilo pero contradice el patron «Omitir»; se puede cambiar en un minuto.


---

## Registro para Claude (15-12-2026, DeepSeek)

### Lo que arregle de Kilo
- Evaluar: el boton decia «Saltar» y ahora dice «Omitir» (coach_screen.dart:3974, commit 3a64f895). Cierra el cabo que quedaba de su tanda.

### Lo que hice hoy (visuales del doc)
- Finanzas Movimientos: buscador y filtros en un solo pill de iconos, titulo en su pill, sin campo visible ni icono de descarga, contenido pasando bajo el resumen (1233481d).
- Tabs dinamicos: GrupoConectado anima el elegido (1.0) y achica los otros (0.9) (13e5c4f3).
- Nuevo evento: vista previa en Detalles y campo «Descripcion» (7d7d50ce).
- Fecha vacia: elegirFecha abre en modo anio; los llamadores pasan el valor real (b5b47618).
- Tareas Archivadas: ultimas 3 con «Ver todas»; borde solido al scrollear corregido en SeccionesFijas y Contenidos (e76aea9a).
- Auditoria de Kilo: los tres puntos bien (crear liga con Omitir y ¡Listo!, Tu feedback/Feedback, buscador de Retenido con aire arriba).

### Lo que pidio Victor textualmente
> «quiero que revises ya que estamos en PRO que reglas estan creadas y funcionan y que reglas puede que no esten enumeradas en reglas... No quiero que quede nada definido por defecto y que no se pueda no editar.. todo debe estar en reglas sin excepcion.»
> «si la liga no cobra entonces los equipos tampoco... si la liga no presta equipamiento los equipos tampoco... si la liga no usa puntos ni subes ni bajas ni nada entonces en equipos tampoco... siempre pensemos que Liga es como la punta de la pirámide y los equipos vienen debajo... la idea es que las reglas de liga sirvan como un filtro de las reglas de equipo y del wizard de crear equipo... lo mismo deberia aplicarse al wizard de crear liga cuando creas una liga de 0.»
> «algunos cambios puede que los tengamos pero para claude. sino hazlos vos si es que puedes hacerlos.»

### Lo que entendi
La liga es la configuracion de arriba. Si la liga no cobra (ni mes ni clase), no presta equipamiento, no usa puntos o no cambia de equipo por reglas, entonces cada equipo tampoco puede mostrarlo, cobrarlo o pedirlo: las cards de Reglas y de Reglas de equipo se adaptan u ocultan y los pasos del wizard de crear equipo (y de crear liga) no los muestran ni los asumen. Nada queda fijo por defecto sin poder editarse.

### Lo que queda en manos de Claude (bloque «liga punta de la piramide» y afines)
Ya aprobado por Victor (respuestas 1, 2, 3, 7 y 11):
1. **Congruencia liga -> equipo** en Reglas de la liga: cards que deben ocultarse o adaptarse segun lo que la liga usa (ausencias si no hay puntos/rachas/subir y bajar; «si alguien debe» si no se cobra; «meses sin cobro» solo si cobra por mes; «clase gratis de bienvenida» solo si cobra por clase; «puntos de otras personas» solo si hay puntos; «personal de liga» sin nombrar puntos/premios/viajes y solo si aplica; «equipo tecnico» sin % si no se cobra; «cuentas de la liga» con interruptor para apagarlas). «Clases sueltas» y «no pagan cuota» los arreglo yo hoy en el texto; la parte de ocultar/adaptar por liga es de este bloque.
2. **Reglas de equipo**: cobro por «segun su equipamiento» deshabilitado con el motivo si la liga no presta; «cuanto recibe el equipo tecnico» sin % si no se cobra; seccion de equipamiento y reglas de prestamo (si se incluye en el pago, quien lo activa); «puntos y clases» que diga «no se usan puntos» en vez de 0; «veni a entrenar suma puntos» en 0 que diga que no suma (y el bug del editor que tarda/traba); «que cuenta como clase» si no hay puntos; «cuando se aplican los cambios de x equipo» con ejemplos.
3. **Wizard de crear equipo** (pasos 2 a 7) adaptado a lo que la liga usa, y **crear liga** con la misma logica (Victor aprobo la opcion B del #35: en Rapido las reglas de equipo no se preguntan, se explican y se ajustan despues en Reglas).
4. **Llegar tarde**: poder definir si cuenta como clase y cuanto puntaje (completo, medio, ninguno); hoy solo hay si/no.
5. **Fondos de viaje**: interruptor de liga y de equipo para repartir fondos; la opcion «recibe fondos de viaje» de la ficha solo aparece si esta activado.
6. **Asamblea**: tipo de evento nuevo (minutas, votaciones, metas). Victor lo aprobo para tratar con Claude despues de la beta.
7. **Liga con un solo Pivot**: ocultar o convertir en toggle las aprobaciones que solo podria aprobar el mismo Pivot; revisar todo lo que manda a aprobar a un Pivot (Victor lo pidio tambien en Mi perfil: «quiero sumarme al equipo tecnico», excepcion de cuota, etc.).
8. **Equipamiento en Mi perfil**: ocultar la seccion si la liga no presta (punto 3 de Claude).
9. **Opciones de la ficha de persona segun la liga**: dar descuento / registrar un pago / no paga un mes / recibe fondos de viaje / personal de liga (texto «no sera jugador» y, si aplica, que no cobra cuota ni gana puntos) / asistencias externas / bottom sheet de consultas (tarda; subseccion si hay mucha gente). En «no paga un mes», guiar con el mes correcto: mostrar debajo del mes «Uso clase de gracia pero no vino el resto del mes», «Debe pagar» (si asistio mas de una vez usando su clase de gracia) o «No asistio» (Victor, respuesta 9).
10. **Correcciones de asistencia**: respetar el valor de Reglas (
ectificacionDias) y deshabilitar el boton despues de ese plazo; yo dejo la app alineada hoy.
11. **Inventario**: Victor aprobo que para quien no es Pivot se vea solo si tiene algo del equipo o si la liga presta equipamiento; lo hago yo.
12. **Directorio y Ligas en Pivot**: reorganizar (logo y nombre de la liga a Comunidad, tu liga primera con tuerca, contacto eligiendo una persona, redes de Comunidad, toggle «mostrar mi liga en el directorio», quitar la pantalla «Tu liga en el directorio» y el campo ciudad). Lo hago yo.

### Ronda 15-12 (parte 2): lo que hice, con pedido textual, interpretacion y donde

1. **Pais y region.** Pedido: «Cuando cambias el pais en Mas sobre la liga deberia cambiar automaticamente la moneda, restablecerse la ciudad... y la zona horaria... podriamos poner una seccion llamada Pais y region». Entendi: agrupar pais, ciudad, zona horaria y moneda; al cambiar pais, ciudad vacia y moneda/zona automaticas. Hice: grupo Pais y region en equipo_screen.dart y ajustes_liga_screen.dart; cambiosDePais en editores_liga.dart reutiliza monedaCodigoDe, zonaDePais y monedaInfo; rutas del buscador. (9b1df85d)
2. **Salud y seguros.** Pedido: «si no hay seguros ni privados ni publicos deberia estar vacio y decirte que agregues el uno o el otro... para que sirve esto y como se usa. Si aca no hay seguros en mi perfil no debe mostrar esa seccion». Hice: TarjetaCrear en salud_liga_screen.dart; salud_screen.dart (ficha de emergencia) oculta las filas de seguro si la liga no tiene. (9b1df85d)
3. **Avisos al equipo.** Pedido: «el parrafo que aparece debajo del titulo armalo como una card desplegable informativa.. quita el boton llega por la app y por la web». Hice: BannerAyuda con clave en avisos_screen.dart; el boton no existia en el codigo y el texto entro en la card. (9b1df85d)
4. **Estados.** Pedido: textos exactos y «el parrafo de abajo de todo del bottom sheet ponlo en una card...». Hice: textos en cobro_equipo_screen.dart (EstadosScreen) y persona_screen.dart; BannerAyuda con clave ficha_estados con los avisos de subir/bajar y el paso automatico a Activx. (d4cf43d5)
5. **Ficha de persona.** Pedido: avatar y nombre en pill al scrollear; «si mi liga no tiene reglas de subir o bajar... aca solo deberias seleccionar a que equipo va cada uno»; «entre las opciones de pivot y los roles... se crea un espacio extra». Hice: pill con avatar/nombre, selector sin Automatico cuando ningun equipo tiene reglas, sin grupo vacio; ficha de emergencia con nombre/contacto/socio si existe. (d4cf43d5)
6. **Inventario.** Pedido: «lo unico que sirve aca para que vean usuarios no pivots es si estos tienen algo del equipo... caso contrario seria solo para pivots». Hice: InventarioRepo.visible y InventarioScreen.visiblePara (Pivot, prestamo activo o liga presta); oculta fila en equipo y buscador. (d4cf43d5)
7. **Reglas.** Pedido: filtro del tamano de Historial; «Clases sueltas» incoherente; «no pagan cuota» dice todo el equipo paga; «cuando se aplican los cambios» confuso; racha con interruptor; llegar tarde (queda para Claude, respuesta 7). Hice: filtro grande, textos del servidor y de la app, subseccion de racha con interruptor (cada 0) y el servidor acepta 0. (d5511f1a)
8. **Tareas archivadas.** Pedido: «cuando tocas ver todas... buscador en la nav y... icono de filtro en tamano grande». Hice: buscador en la barra y todos los filtros debajo. (0e9ab5e2)
9. **Correcciones.** Pedido: «Debe respetar el valor en reglas pero creo que ahora no lo hace... el boton debe estar deshabilitado si ya pasaron 7 dias». Hice: BotonRectificacion usa rectificacionDias; el servidor rechaza fuera de plazo. (0e9ab5e2)
10. **Fiestas y crear evento.** Pedido: colores distintos para amigo secreto y mis pistas; tabs animadas; termometros como Progreso; mas tamano; «Editar porciones»; card de «con esto se calcula hasta»; iconos; textos de temporada en recuadro; pills ilegibles; cuota durante el descanso si no se cobra. Hice: todo eso en social_vista.dart, social_widgets.dart y crear_evento_screen.dart. (2de8f62b)

Pendiente de mi lado de esta ronda: directorio y Ligas en Pivot (reorganizacion aprobada en la respuesta 5), que hago en la siguiente tanda.

### Ronda 16-12 (DeepSeek): lo que hice y lo que queda

Pedido textual de Victor: «Podemos hacer el cambio que te quedo pendiente... ademas hagamos un cambio extra... en mas sobre la liga donde podemos cambiar el logo de la liga tambien debajo de este tengamos la opcion de poder cambiar el nombre de la liga... luego creo que ligas en pivot en vez de tenerlo dentro de comunidad mas bien tenerlo justo debajo...» y una lista de cambios de Mi perfil, Liga, Calendario, Reglas y buscadores.

Lo que quedó:
1. **País inmediato con confirmación** (157eb572): al cambiar el país pide confirmación y aplica al instante país, zona horaria, moneda y ciudad vacía (ConfigLiga.aplicarCambios). Antes no se reflejaba hasta recargar.
2. **Nombre de la liga** (157eb572): fila debajo de Logo, con «escribir un nombre» o «usar el de un equipo»; se guarda en `config_app.nombre_liga` (aditivo, sin migración) y el servidor lo usa en mis ligas, directorio, notificaciones e invitaciones.
3. **Ligas en Pivot** (157eb572): salió de Comunidad y quedó en Más sobre la liga, debajo de logo y nombre; tu liga primera con su tuerca, buscador como botón ancho en la barra, contacto eligiendo una persona de tu liga, redes reutilizadas de Comunidad (con botón para crearlas si no hay), sin el campo Ciudad y sin la tarjeta vieja «Tu liga en el directorio». Los interruptores guardan al instante.
4. **Tomar asistencia** (5179c4cd): barra con el buscador en el título, presentes en el pill de acciones, solo se sugieren quienes pusieron «Asistiré», y el toque de «a horario» o «tarde» aplica al instante y se guarda en la cola con reintento (sin conexión también).
5. **Mi perfil** (e8734f8a): Documento como ficha roja editable en la misma card (la credencial decorativa solo se ve si está completa, sin filas de abajo); Salud sin la frase de la dieta; «Avisar que estarás fuera» abre el asistente en Motivo, sin «Asistiré», y al cerrar vuelve a Mi perfil.
6. **Novedades, salud y comunidad** (644f4019): X en cada recomendación (se guarda con tarjetas ocultas); Salud y seguros con card que explica para qué sirve, cómo se usa, el botón de emergencia y quién ve los datos; Comunidad con card que explica el canal, cómo agregar y quién los ve.
7. **Buscadores y vacíos estandarizados** (f947aa8b): «Buscar en xxx» (o «Buscar» si no entra), «No hay xxx aún registrados» y «No hay resultados con esos filtros»; Historial de cambios con filtro grande, «Buscar en cambios» y «No hay cambios registrados».

Pendiente de mi lado: la auditoría de títulos flotantes y botones flotantes (+ y títulos sueltos en Comunidad, Tareas, Finanzas, Novedades) para proponer un rediseño, y los cambios de Progreso (los chicos en Flash, los rediseños con mockup en Pro).

Dato para Claude: las opciones de Salud y seguros NO se arman por país; salen de reglas (atencionMedica y segurosPrivados, con las de Ecuador por defecto) y cambiar el país no las modifica. Queda a decidir si al cambiar el país se ofrecen las opciones típicas del país; lo dejo anotado.

### Ronda 16-12 (parte 2, DeepSeek): lo que hice

Pedido textual de Victor: «El primer cambio que te quedó pendiente… se reestablece la ciudad pero aún así no muestra la lista de ciudades… debemos tener ciudades de todo el mundo y al final la opción otro…», «Mi perfil: Identidad y dirección:… mejor más bien dejémoslo como estaba antes… cuando completas los datos se crea el ID», «Salud y emergencia:… los contactos de emergencia deberíamos agregarlos a la card roja de Tu ficha de emergencia, lo mismo con antecedentes… lo único que quedaría fuera sería la sección de comida», «las navs superiores… cambian de lugar… estandarizar tamaños y posicionamiento», «los bugs de Progreso en Flash».

Lo que quedó:
1. **Ciudades del mundo** (ebddf06c): `core/ciudades.dart` pasa de 13 países a 241, con las ciudades principales de cada país (GeoNames cities15000, dominio público) y la opción «Otra» al final; los 13 países que ya estaban conservan su lista.
2. **Documento como ID y salud en la card** (d6e190a8): las filas y el mapa volvieron; el ID rojo aparece solo cuando el documento está completo. En Salud, antecedentes, seguro y contactos de emergencia quedaron dentro de la ficha roja; comida queda afuera.
3. **Navs superiores** (222cad3c): Calendario, Liga, Progreso y Mi perfil quedaron con la misma geometría (72 de alto, pill de 58 centrada); se quitaron los `toolbarHeight` distintos. Test que compara las cuatro barras.
4. **Reglas sin FAB** (2feb3673): se quitó el FAB «Crear regla»; Recompensas es una sola card que lista y gestiona todas (pagar a tiempo + las demás); Meses sin cobro es card propia; filtro Todas / Activas / Inactivas (Todas por defecto).
5. **Bugs de Progreso** (9fb49ce0): QA-114 (cuenta nueva ya no ve clases de otra persona), QA-113 (Mi equipo respeta la fecha de ingreso), QA-112 (historial de feedback con todas las entradas), QA-116 (cachés por liga).

Decisiones de Victor que quedan anotadas: Salud y seguros no se autocompleta por país (cada Pivot carga lo suyo); el FAB de crear regla se quita; la versión desktop se propone con mockup (Pro).

Pendiente de mi lado: auditoría de títulos flotantes y botones flotantes (Pro), y la propuesta de la versión desktop para viewports grandes.

### Ronda 16-12 (parte 3, DeepSeek): lo que hice

Pedido textual de Victor: «suaviza la transición como dices en “Avisar que estás fuera”»; «la versión de desktop dejémosla para cuando terminemos todos los pendientes, esa tarea te la asignas vos para que claude sepa»; «la lista del doc: ok, hagamos lo que sí podrías hacer»; «toasts encima de interacciones… cambiamos los toasts de lugar… o los quitamos… rediseñar el estilo de los toasts a botones tipo pill… auditar los toasts de toda la app»; «Sección salud y seguros: propónme un rediseño con un diagramado más conciso, menos subtítulos».

Lo que quedó:
1. **Avisar que estás fuera** (e861facc): abre directo el asistente, sin esqueleto ni salto; si faltan reglas/cuota, avisa sobre el asistente con «Reintentar».
2. **Código de confirmación en card** (e861facc): en crear liga y en login, con la info de vencimiento dentro.
3. **Sin menciones a WFTDA ni CRG** (e861facc): textos visibles del cupo de partido, el statsbook y el reglamento; la liga sube su plantilla. **Falta del lado del servidor**: dos títulos de push en `index.ts` (~7302 y ~7322) y los créditos del reglamento en el asset; lo dejo anotado para Claude.
4. **Bienvenida** (e861facc): slide de Progreso nuevo, «Invita a quien quieras», sin las frases viejas; un solo botón «¡Listo!» (ya estaba).
5. **Premios → Recompensas** en el asistente de crear liga (e861facc).
6. **Toasts** (8bac2d2c): `core/toast.dart` con aviso pill arriba, animado, uno a la vez, 2 s, sin tapar botones; se migraron 277 `SnackBar` (quedan 3 con acción: Reintentar/Repaso); `snackBarTheme` pill; se limpia al cambiar de pantalla o de sesión.
7. **Salud y seguros: propuesta de rediseño** (para aprobar): dos cards (Salud pública y Seguros privados) con sus filas y su botón dentro, sin subtítulos en mayúscula con párrafo suelto, y se saca «Seguro Privado» de la lista de salud pública (se maneja aparte en la ficha). Mientras tanto no se toca la pantalla.

Pendiente mío: la propuesta de Salud y seguros (espera OK), la auditoría de títulos flotantes y botones flotantes (Pro) y la versión desktop (asignada a mí por Victor; va cuando terminemos los pendientes). Progreso: los bugs ya están; los rediseños con mockup van en Pro.


### Ronda 16-12 (parte 4, DeepSeek)

Pedido textual: «filtros podemos unificar los estilos? ... auditemos todos los filtros de la app y busquemos unificar el estilo»; «en mi perfil ... identidad y direccion carga con retraso ... todo mi perfil debe estar precargado al abrir»; «Amigue secretx ... alguien esta haciendo preguntas a su amigux secretx pero la persona no las esta respondiendo ... deberia llegarle notificaciones push y en novedades ... sin que nadie se entere quien regala ... las preguntas deben aparecer en una card encima de la home del evento y en novedades ... push y card deben redirigir a responder».

Hecho:
1. **Filtros unificados** (399e954e + 562fe5b4): core/filtros.dart con boton (52, icono 27, punto de activos), chips sin iconos, hojas con Quitar filtros y Listo; migradas Reglas, Historial, Calendario, Tareas, Archivadas, Liga, Movimientos y Evaluar.
2. **Precarga de Mi perfil** (562fe5b4): al abrir Mi perfil se piden en paralelo pais, pin de la direccion y equipo; Identidad y direccion abre con el pin, sin esqueleto ni pedidos duplicados; cache por liga.

Pendiente mio, con diseno a confirmar: **Amigue secretx** (avisar al anfitrion de una invitadx que no responde y card de preguntas). Ver la propuesta en el chat; hasta que Victor confirme no se toca.

### Ronda 16-12 (parte 5, DeepSeek)

Aprobado y hecho:
1. **Salud y seguros** (ac935b30): dos cards (Salud pública y Seguros privados) con una línea cada una, filas, botón Agregar y estado vacío; se quitaron los encabezados en mayúscula y los párrafos sueltos; «Seguro Privado» deja de ser una opción fija en Salud pública y en la ficha de Mi perfil se ofrece aparte, solo si hay aseguradoras; lo ya elegido por cada persona no cambia.
2. **Botón de Google** (9374caa0): un solo botón rojo con la G en inicio de sesión y crear liga, en Android y en la web (en web, el botón oficial de Google queda oculto por debajo).
3. **Mi perfil** (9ad852d4): el retraso era Equipamiento (la fila dependía de la regla de préstamo en caché). Ahora se piden en paralelo equipamiento, pagos, transparencia, excepciones y notificaciones al abrir; sin esqueletos ni pedidos duplicados.

Pendiente de confirmar con Victor antes de implementar:
- **Amigue secretx**: la card va arriba de la home de la fiesta; para el anfitrión, la card informa que puede responder él o su invitadx, y debe avisarle; recordatorio cada 2 horas hasta responder; en Novedades, el aviso va dentro de la card del evento (sin cards nuevas). Faltan dos respuestas: horario de los recordatorios y si aplica solo a invitadxs sin cuenta o también a miembros.
- **Toast en la barra**: propuesta de pill «Guardado» en la barra superior en lugar del toast flotante (solo para confirmaciones cortas; los errores siguen en el toast). Espera OK.
- **Auditoría de diseños y estilos** antes de desktop (Pro): inventario de componentes y estilos canónicos; después desktop. Espera OK.

Kilo: Victor pidió que lo pendiente de Kilo lo haga DeepSeek; el botón de Google es el último que quedaba (hecho).

### Ronda 16-12 (parte 6, DeepSeek)

Aprobado y hecho:
1. **Salud y seguros** (1856d39a): la liga nueva ya no trae sistemas de salud pública por defecto (lista vacía en app y servidor; lo guardado se conserva); Subtítulos: «Obra social pública, seguridad social o ministerio de salud pública» y «Prestadoras de servicios de salud que no sean de instituciones públicas»; el resumen de crear liga dice que la lista queda vacía para completar en Ajustes.
2. **Toast en la pill de la barra** (09fabb26): las confirmaciones cortas (Guardado, Enlace copiado, etc.) ahora cambian la pill de la barra por «Guardado» 2 s y vuelven; los errores, textos largos, hojas y búsquedas abiertas siguen con el toast flotante.
3. **Amigo secreto** (9bbc7db0): 
   - Servidor: `invitadxsConPreguntas` en `socialGet`; nueva accion `socialPreguntasInvitadx`; el anfitrion puede responder por su invitadx; recordatorios cada 2 h (de 8 a 22, hasta la hora del evento) al miembro y al anfitrion, con anti-spam en `config_app` (`amigo_recordatorios`), sin revelar quien pregunta.
   - App: card arriba de la home de la fiesta (responder propio; para el anfitrion, responder o avisar por WhatsApp/telefono), aviso en la card del evento en Novedades, deep link `amigo:invitadx&inv=<id>` y `inv` en la push.

Hecho (3c136b0b): el service worker web (`firebase-messaging-sw.js` y su copia en `app/web/`) ahora arma `?evento=<id>&abrir=<pantalla>&inv=<id>` cuando corresponde; los avisos viejos siguen igual.

Proxima tanda en Pro (cuando Victor diga): auditoria de diseños/estilos (navs, hojas, ventanas, cards, tabs, botones, campos, vacios, esqueletos) y propuesta; despues desktop.


### Ronda 16-12 (parte 7, DeepSeek)

Hecho (Flash, commits 5d842be0, fe57ca03, bfbef2ce):
1. Finanzas: Registrar pago de cuotas sin las flechas de mes (queda el calendario); Transferencia, Ingreso y gasto, Use y Devolvi plata con boton fijo que sube con el teclado, sin titulo duplicado y con la barra nueva; Movimientos con filtros animados, buscar por persona en la barra con lista scrollable y Elegir dias exactos con el mismo formato.
2. Liga: se quita el acceso Panel de Pivot; en Ligas en Pivot (tu liga) pasa a icono (workspace_premium, color de marca, tooltip Tu liga); Consultas o dudas: prefetch/cache, excluye a la persona vista y se oculta si no hay a quien escribir.
3. Que llevar: Falta mostraba secciones libres/cubiertas (bug); ahora solo lo que falta, pestanas y contenido animan como Progreso/Liga y, si no falta nada, card Ya no falta nada.
4. Amigo secreto: Avisar usa correo si el contacto es correo (mailto con texto sin revelar a nadie).

Investigacion (respuestas a Victor):
- Cierre del ano: tarjeta arriba de Finanzas solo en enero; asistente de 4 pasos; no liquida deudas ni paga coaches (solo foto en cierres_anuales y bloquea el ano); se puede ignorar; descarga Excel cierre-ano.xlsx (4 hojas), no CSV; no hay acceso a cierres de anos anteriores desde la interfaz (solo totales en Transparencia); sin aviso en Novedades (solo push del 1 de enero).
- Nueva cuenta: Quien tiene la caja es un texto libre responsable, solo para cuentas de efectivo, se muestra como La tiene X; no es obligatorio ni da permisos. Se propone renombrarlo con ayuda o quitarlo (a decidir).
- Panel de Pivot: fila solo visible para el equipo dueno; abre PanelPivotScreen (todas las ligas y numeros). Se quita el acceso.

Pendiente de decision: cierre del ano (acceso a anos anteriores, CSV, aviso en Novedades, liquidar o no), Quien tiene la caja (renombrar o quitar), transferir debajo de cada cuenta en la home de Finanzas, respuesta sobre Femme Fatale (revisar en su ficha / Reglas Equipos).
Pro: auditoria de disenos y desktop cuando se cierre todo lo de Flash.


### Ronda 16-12 (parte 8, DeepSeek): investigacion y propuestas

Respuestas a Victor (sin cambios de codigo todavia):
1. **Ubicacion**: no hay GPS ni permisos de ubicacion. Crear liga propone pais y zona con el locale/zona horaria del telefono (moneda derivada del pais; Ecuador solo como ultimo recurso). Mi perfil NO usa el dispositivo: usa el pais de la liga para el pais del documento, prefijo y busqueda de direcciones; la ciudad se escribe o sale del pin del mapa.
2. **Dos monedas (Costa Rica)**: hoy no se puede. Una sola moneda por liga; las cuentas de tesoreria no tienen moneda; los montos son numeros; todos los totales suman con el mismo simbolo; no hay conversion. Para USD+CRC habria que agregar moneda a cada cuenta, totales separados por moneda, decidir transferencias entre monedas y que pasa con cuotas/reservas, y tocar app y servidor. Se recomienda dejarlo para despues de la beta y para la beta elegir una moneda por liga.
3. **Varias ligas y Mi perfil**: los datos de Mi perfil son por liga (cada ficha en equipo con su liga): nombre derby, numero, direccion, salud, emergencia, equipamiento, roles y foto pueden ser distintos en cada liga. Compartidos: correo e identidad de Google. Contrasena y PIN son por ficha (no de la cuenta); el acceso con correo elige una ficha sin orden claro; eliminar cuenta solo archiva la ficha de la liga actual; el @usuario es unico en todo Pivot; para entrar a una liga existente se usa la pagina vieja de inscripcion. Puntos a definir antes de la beta (cuentas) para Claude.
4. **Asistencia de invitadxs (+1)**: hoy no existe campo de asistencia para +1 (se deriva de la asistencia del anfitrion); no hay accion para editarla; solo el anfitrion agrega/quita. Para permitir que la editen el anfitrion y lxs encargadxs hace falta migracion aditiva (social_invitados.asiste nullable), accion nueva con permisos, aplicarla en todos los calculos derivados (conteo, sorteo, asistencia, comida, invitadosAsistencia) y UI en Quienes van / tarjeta de invitadxs. A definir quien cuenta como encargadx.
5. **Vasos/platos (libre)**: las sugerencias de Pavo/Pernil/Pollo relleno son ideas locales de la app cuando detecta navidad en el titulo/festividad y la seccion es de platos salados; no son secciones del server. Propuesta: mostrar las libres al final de El resto lleva como opcionales para que se vean; marcar cubierta cuando alguien se anota; y NO contar las libres en Tu parte (hoy cuentan 1/N y es inconsistente).

Propuesta de **Cierre del ano (Finanzas)** (para aprobar):
- Aparece como tarjeta en Finanzas desde enero; si no se cierra, queda una tarjeta discreta todo el ano; item en Novedades para Pivots de Finanzas mientras no se cierre (ademas del push del 1/1); se puede ignorar o posponer, nunca obliga.
- Asistente: 1) Revision del ano (ingresos, gastos, resultado, cuentas y sin conciliar, movimientos sin categoria, saldos de personas, deuda con coaches); 2) Personas con saldo/deuda: por defecto queda igual; solo por eleccion explicita se puede condonar o registrar el cobro (toca dinero); 3) Equipo tecnico: ver lo que se debe a cada coach y elegir Pagar ahora (crea los pagos) o dejar para el ano siguiente; 4) Resumen: explica que el ano queda bloqueado y que lo que llegue tarde pasa al 1 de enero siguiente; boton Cerrar.
- Reportes: ademas del Excel del cierre, boton para bajar un CSV completo de movimientos del ano (fecha, tipo, cuenta, categoria, persona, monto, saldo, nota) y un CSV de saldos/deudas al 31/12.
- Cierres anteriores: lista en Finanzas/Transparencia con Ver y Descargar (Excel/CSV); permitir cerrar un ano viejo pendiente desde ahi.
- No se agrega reabrir; si hace falta corregir, se hace con un movimiento de ajuste del ano nuevo.
- Puntos en los que Victor decide si el cierre mueve dinero (condonar/pagar coaches) o solo informa.

Pendiente de Flash para la proxima tanda: quitar el campo Quien tiene la caja; transferir debajo de cada cuenta en la home de Finanzas (saca el general); lo que apruebe de cierre del ano; libras en El resto lleva / Tu parte; pavo/pernil; asistencia de +1 (con migracion); Femme Fatale (falta acceso a datos de Quindes).
Pro: auditoria de estilos (incluye Finanzas si Victor quiere) y desktop.


### Ronda 16-12 (parte 9, DeepSeek): cierre de Flash

Hecho (commits e59ac8c3, e35706da, cd0a58b6):
1. **Finanzas**: Transferir debajo de cada cuenta (la card abre movimientos); se quita el campo Quien tiene la caja (el servidor conserva lo guardado); cierre del ano con tarjeta todo el ano, Cierres anteriores con descarga, recomendacion en la bandeja, CSV de movimientos del ano y CSV de saldos/deudas, textos claros y accesos a Pago al equipo tecnico y Saldos de personas.
2. **Que llevar**: se quitan las ideas automaticas (Pavo, Pernil, Pollo relleno); las libres van en Opcionales de El resto lleva, se marcan Cubierto y quedan fuera de Tu parte.
3. **Invitadxs +1**: migracion 20261216220000_social_invitados_asiste.sql (asiste boolean; null sigue al anfitrion). Accion socialAsistenciaInvitado; anfitrion, creador, Pivot, organizador y encargadxs pueden editar; estado efectivo en conteos, sorteo, comida y asistencia; Quienes van con No asisten y control de edicion; tarjeta de invitadxs con el estado.

**Pendiente de Victor**: aplicar la migracion 20261216220000_social_invitados_asiste.sql en el SQL Editor (hasta que se aplique, los +1 siguen heredando la asistencia del anfitrion y el control queda de solo lectura).

Decisiones de Victor: una moneda por liga para la beta (multimoneda despues, anotado); varias ligas y Mi perfil anotado para Claude; ubicacion como esta; cerrar el ano con el asistente (condonar/cobrar/pagar se hacen en sus pantallas, no en el asistente); Pro para auditoria de estilos (incluye Finanzas) y desktop.


### Ronda 16-12 (parte 10, DeepSeek): ultimos ajustes de Finanzas y Que llevar

Hecho (6312da54):
- Cierres anteriores pasa a boton en la barra de Finanzas, a la derecha de la lupa (primero lupa, despues historial); se quita la fila del contenido.
- Transferir pasa al bottom sheet de la cuenta (Transferir entre cuentas); se quita el boton debajo de cada card.
- No se ofrece cerrar un ano sin movimientos no anulados; los cerrados siguen listados.
- En Que llevar, las libres muestran la cantidad en vez de Cubierto (en la card, en El resto lleva y en Opcionales), con el tilde.

Respuestas: si nunca se cierra un ano no se genera el informe anual, pero no se pierde nada: el ano sigue abierto y editable, la tarjeta de cierre queda todo el ano y Cierres anteriores permite cerrarlo despues; el CSV de movimientos se puede bajar igual desde el cierre en vista previa o desde Movimientos. Las secciones libres (vasos, platos, cubiertos) NO suman en Tu parte; si se quisiera que sumen habria que darles una meta.

Pendiente de Victor: aplicar la migracion 20261216220000_social_invitados_asiste.sql (asistencia de +1 editable).

Listo para pasar a Pro: auditoria de estilos (incluye Finanzas) y propuesta de desktop; despues los rediseños de Progreso.


### Ronda 16-12 (parte 11, DeepSeek): cierre previo a Pro

Hecho (commits d0706fed, 96bfadba, 9b217610):
1. **Tareas y Contenidos**: los desplegables animan tambien al cerrar (ContenidoDesplegable, SliverContenidoDesplegable/SliverPlegable); Tareas, Recurrentes y Contenidos usan la misma pieza.
2. **Ligas en Pivot**: persona de contacto con avatar y nombre, telefono o correo, sin Persona de contacto ni nombre derby; boton de WhatsApp solo si las dos ligas usan WhatsApp; un solo interruptor **Liga publica** con la aclaracion de que los grupos de WhatsApp no los ven otras ligas; se quita Aparecer en Ligas en Pivot; las ligas nuevas nacen publicas; los grupos de WhatsApp quedan excluidos del directorio.
3. **Notificaciones**: se quita Logros de nivel del catalogo (niveles retirados); la pill de Equipo tecnico/Pivot pasa debajo del nombre; Resumen antes de cada evento se mueve a Reglas (Pivots con area asistencia).
4. **Que llevar**: sin tilde junto al numero en las libres; cada seccion libre en la que te anotas suma 1/n en Tu parte (tope 100), tambien en la vista de Pivots; las libres cuentan aunque solo haya libres.

Respuestas: si nunca se cierra un ano no se genera el informe anual pero no se pierde nada (ano abierto y editable, tarjeta todo el ano, Cierres anteriores; el CSV de movimientos se baja igual). El aviso del cierre del ano en Novedades ya existe (recomendacion cierre_anual para Pivots de Finanzas con ano pendiente, al tocarla abre el cierre); si no hay ano pendiente no aparece (2025 cerrado y 2026 en curso). La migracion asiste ya fue aplicada por Victor.

Auditoria Pro: incluir la de estilos (con Finanzas) + auditoria de textos que dependen de las reglas (cobros, puntos, recompensas, equipos, viajes) para dejarselos listos a Claude; despues desktop y redisenos de Progreso.

Secciones cerradas: Calendario y Mi perfil.


### Ronda 17-12 (parte 12, DeepSeek): cierre definitivo de Flash

Hecho (commits 6f9e6f35, e3643d59, b04ce9f2, 30b14512, b5ea1f44, 871e65e6):
1. **Tareas y Contenidos**: el corte al cerrar era el orden de los slivers (los encabezados de abajo volvian antes del contenido y saltaban 58 px). Se guarda el ancla de la seccion abierta en Tareas y Progreso; cierre suave.
2. **Ligas en Pivot**: la persona de contacto no se guardaba porque el Map viajaba como texto de formulario y el server no podia hacer JSON.parse; ahora va jsonEncode. Titulo **Tu liga en Pivot** y subtitulo corto de Liga publica.
3. **Que llevar**: singular/plural con unidadSocial (1 cosa, 2 cosas); se quita **Sugerido segun dietas y asistentes** de la card y del texto compartido; la pildora y el cuerpo animan como Progreso.
4. **No paga un mes**: guia por mes (**No asistio**, **Uso clase de gracia pero no vino el resto del mes**, **Debe pagar**); sin guia en pagados, sin cobro, mes en curso ni futuros; se quitan la pregunta y el subtitulo; boton rojo de Registrar un pago fijo que sube con el teclado.
5. **Inventario**: nueva lista **Equipamiento de gimnasio** debajo de Botiquin; reglas de prestamo: no se repiten iguales activas, texto en card y adaptado a si la liga cobra; **Mi perfil**: con regla de solo emergencia dice **Solicita equipamiento de emergencia** y abre el asistente directo, sin prestamo se oculta.
6. **Invitadxs +1**: migracion 20261217010000_social_invitados_restricciones.sql (restricciones text); el +1 las carga en su enlace (agregar, editar, borrar); entran a la comida sin nombres; se unifican terminos (Lactosa, Gluten, Mani, Frutos secos, Huevo, Mariscos, Pescado, Mostaza, Sesamo, Sulfitos, Soja, Vegetariana, Vegana y lo desconocido capitalizado).

**Pendiente de Victor**: aplicar la migracion 20261217010000_social_invitados_restricciones.sql en el SQL Editor (sin ella el +1 ve la tarjeta pero guardar da error de migracion).

**Barrido de los ultimos 2 dias** (agente c0, 17-12): pendientes reales de DeepSeek/Flash: (a) Femme Fatale (necesita datos de Quindes); (b) los 3 SnackBar con accion que quedaron de la auditoria de toasts (anticipada x2, reglamento) -> van a la auditoria; (c) «No paga un mes» estaba en el bloque de Claude y nunca se hizo -> hecho ahora. Todo lo demas de las rondas 15-12 y 16-12 tiene Hecho o esta en auditoria/Claude. Dos listas citadas en REPARTO no estan transcritas (cambios de Mi perfil/Liga/Calendario/Reglas y los cambios chicos de Progreso), no se pueden verificar punto por punto.

**Para Claude (pedido de Victor, 17-12)**:
- Al cambiar una regla que afecta varios comportamientos (puntos, recompensas, cobros de cuotas o clases), avisar **antes de guardar** que se va a afectar y por que, con un ejemplo de como es ahora y como quedara, y avisar que se reajustaran funciones si toca muchas secciones.
- Avisos por subir o bajar de equipo: push y tambien en Novedades, diciendo siempre que hacer para no bajar o para subir. Si el estado del equipo esta fijado (Veneno), esos avisos no aplican.
- Siguen abiertos: varias ligas/cuentas, Femme Fatale, WFTDA/CRG en server y creditos, bloque liga punta de la piramide, pagos dobles, multimoneda (despues de la beta).

**Auditoria de Pro (acordado, 17-12)**: estilos (incluye Finanzas); filtros siempre en bottom sheet; cargas con hueso en vez de rueda; **estados vacios con el patron de Cursos** (card con icono, titulo y texto) en toda la app; FABs en pill (radio 100 %); botones sin recuadro (Ver todas en Archivadas) y titulos flotantes; teclados que tapan botones; auditoria de textos que dependen de las reglas para dejarsela hecha a Claude; desktop; redisenos de Progreso con mockup.


### Ronda 17-12 (parte 13, DeepSeek): pedidos nuevos y plan antes de la auditoria

**Pedidos a resolver antes de la auditoria:**
1. Tareas/Contenidos: al ABRIR el desplegable se rompe apenas (visto en Tareas Archivadas); mejorar la apertura sin perder el cierre suave.
2. Que llevar: rehacer la navegacion IGUAL que Progreso (DefaultTabController + TabBarView real, pills TabsFlotantes, sin PageTransitionSwitcher/AnimatedSize/Stack casero ni esconder etiquetas). Explicado a Victor: se copio la estructura por partes y por eso seguia mal.
3. Inventario: subtitulo de Equipamiento de gimnasio solo «Pesas, mancuernas, bandas elasticas» (sin puntos suspensivos).
4. Ligas en Pivot: contacto con numero y botones redondos de WhatsApp y llamar (sin la pill Abrir en WhatsApp); cachear imagenes (auditoria de cacheo).
5. Reglas: filtros por secciones (Liga, Equipos, Cambios de equipo, Avisos, Recompensas...) y lista agrupada con esos titulos; cada titulo es una opcion del filtro.
6. Agregar saldo: quitar el titulo «de quien es el saldo» bajo el buscador. Flujo del gasto pagado de bolsillo: propuesta enviada (ver abajo).

**Propuesta del pago personal** (ejemplo: pagar 5 a DeepSeek de tu bolsillo): en Ingreso y gasto, al elegir Gasto, agregar «Quien pago?»: una cuenta del equipo (como hoy) o «Alguien del equipo (de su bolsillo)»; si es una persona, el gasto se registra sin mover cuentas y se le crea un saldo a favor automatico. En Saldos de personas, un solo formulario con opciones en palabras (Puso plata por el equipo / Se llevo algo y lo debe / Nos paga / Le devolvemos / Le prestamos) y corregir que «Devolucion» dice que entra a una cuenta cuando sale. «Como se aplica?» solo cuando corresponde (deuda que se descuenta con la cuota) y con texto claro. Pendiente de aprobacion de Victor.

**Auditoria de Pro (alcance ampliado, 17-12):** ademas de lo ya acordado, revisar y estandarizar: estados vacios tambien de buscadores sin resultados y de secciones que solo muestran texto (ej. Todavia no hay cierres de anos en Cierres anteriores) — patron de Cursos para lo que tiene accion, a definir para no hay resultados; subtitulos y parrafos largos fuera de cards (textos tirados); ayudas debajo de los buscadores («Escribe lo que buscas: ...») se quitan; titulos debajo del buscador se quitan; cacheo de imagenes y de datos para abrir mas rapido/sin conexion (Ligas en Pivot); QA dentro de la auditoria corrigiendo lo que aparezca. Sesiones: 3 (auditoria de solo lectura + documento; correcciones por tandas; desktop y redisenos de Progreso). Plata recomendada a Victor: 10 USD para auditoria + primera tanda, 15-20 si incluye desktop y Progreso.

**Para Claude (17-12):**
- Enviar comentarios: en Error pedir donde estaba y que hizo (reporte detallado); en Idea decir «Cuentanos mas sobre tu idea» y pedir detalle; en Otro igual; mas dinamico.
- Novedades > Te recomendamos: una pill en cada card con el tema (por ejemplo «Tu perfil» en la de foto, «Salud», «Notificaciones», etc.) para saber a que se refiere.
- Sigue: aviso antes de cambiar reglas que afectan puntos/recompensas/cobros (con ejemplo antes/despues); avisos de subir/bajar de equipo en push y Novedades con que hacer, salvo estado fijado (Veneno).


### Ronda 17-12 (parte 14, DeepSeek): cambios previos a la auditoria

Hecho (commits 7abf5722, a5cd383e, 7de48e24, f3c825d4):
1. **Tareas y Contenidos**: al abrir se saltaba porque el contenido que sale se iba con el sliver (58 px por seccion) y el acomodo no corria la primera vez. Ahora el contenido que sale se dibuja en su lugar (posicionContenido) y el encabezado se crea a demanda; abrir y cerrar suaves en Tareas y Progreso.
2. **Que llevar**: rearmado como Progreso: TabController real + TabBarView (una lista por pestaña) y TabsFlotantes leyendo el controlador; sin PageTransitionSwitcher, Stack, AnimatedSize ni etiquetas escondidas. La subseccion admite cuerpo libre (cuerpoLibre); el arrastre mueve el controlador.
3. **Finanzas**:
   - Gasto con **¿Quien pago?**: cuenta del equipo o alguien del equipo (de su bolsillo). Si es persona: egreso con cuenta_id null, sin mover cuentas, y saldo a favor automatico (movimiento_id); anular/corregir anulan el saldo vinculado; la lista y el CSV dicen Pagado por X o De su bolsillo.
   - Saldos de personas: un solo flujo desde el + (persona y directo al formulario), tipos en palabras (Puso plata por el equipo, Se llevo algo..., Nos esta pagando..., Le devolvemos..., Le prestamos...), sin ¿Como se aplica? (siempre aplicar aparte), Devolucion con la descripcion corregida; historial con los mismos nombres.
4. **Ajustes**: Reglas con lista agrupada y filtro por seccion (Liga, Recompensas, Avisos, Equipos, Cambios; se mantiene el grupo Tipo de regla); Ligas en Pivot con numero y botones redondos de WhatsApp y llamar (fuera la pill Abrir en WhatsApp); Inventario con subtitulo «Pesas, mancuernas, bandas elasticas»; hoja Completa tu perfil sin subtitulo.

**Para la auditoria (sumado 17-12):** bottom sheets del tipo Completa tu perfil sin subtitulo; revisar Finanzas para simplificar los pasos de gastos, ingresos, egresos y deudas; estados vacios de buscadores y de secciones que solo muestran texto; textos tirados (parrafos fuera de cards); ayudas y titulos debajo de buscadores se quitan; cacheo de imagenes (Ligas en Pivot) y de datos para abrir mas rapido o sin conexion; QA dentro de la auditoria.

**Plata**: Victor cargo 5 y quedo con 6.31; se le dijo que la auditoria iba en 3 sesiones y que conviene cargar si se queda corto.


## REGISTRO CONSOLIDADO 16-17 dic (para Claude)

Ya esta HECHO y verificado (no rehacer):
- **Finanzas**: Registrar pago de cuotas sin flechas de mes; Transferencia/Ingreso y gasto/Use y Devolvi plata con boton fijo que sube con el teclado; filtros de Movimientos animados, buscar por persona en la barra y Elegir dias exactos con el mismo formato; home con Transferir dentro de la hoja de la cuenta (no boton general) y sin Quien tiene la caja; cierre del ano con tarjeta todo el ano, Cierres anteriores (boton en la barra junto a la lupa), CSV de movimientos y de saldos, recomendacion en Novedades, accesos a Pago al equipo tecnico y Saldos; Gasto con Quien pago (cuenta o alguien del equipo de su bolsillo) que crea saldo a favor automatico; Saldos de personas con un solo flujo, opciones en palabras y sin Como se aplica.
- **Ligas en Pivot**: contacto con avatar/nombre y telefono o correo, WhatsApp solo si ambas ligas lo usan (numero con botones de WhatsApp y llamar), un solo interruptor Liga publica (por defecto activa en ligas nuevas), grupos de WhatsApp excluidos del directorio; se guarda el contacto elegido.
- **Mas sobre la liga**: sin Panel de Pivot; Consultas o dudas prefetch/cache, excluye a la persona vista y se oculta si no hay a quien.
- **Que llevar**: Falta solo lo que falta; libres en Opcionales de El resto lleva, marcan la cantidad (sin tilde) y suman en Tu parte (1/n, tope 100); sin ideas automaticas (Pavo/Pernil/Pollo); singular/plural en cantidades; sin Sugerido segun dietas y asistentes; navegacion de pestanas con TabBarView real como Progreso.
- **Invitadxs +1**: asistencia editable por anfitrion/encargadxs (migracion social_invitados.asiste); restricciones alimentarias que carga el +1 en su enlace, con terminos unificados (Lactosa, Gluten, Mani, Frutos secos, Huevo, Mariscos, Pescado, Mostaza, Sesamo, Sulfitos, Soja, Vegetariana, Vegana). Migracion social_invitados.restricciones APLICADA por Victor.
- **Tareas y Contenidos**: desplegables abren y cierran suaves (posicion del contenido que sale + ancla), en Tareas, Recurrentes, Archivadas y Progreso.
- **Notificaciones**: sin Logros de nivel; pill de Equipo tecnico/Pivot debajo del nombre; Resumen antes de cada evento movido a Reglas (Pivots con area asistencia).
- **Reglas**: filtro por seccion (Liga, Recompensas, Avisos, Equipos, Cambios) y lista agrupada con titulos; recompensas separadas.
- **Inventario**: lista Equipamiento de gimnasio bajo Botiquin; reglas de prestamo sin duplicados exactos, texto en card adaptado a si la liga cobra.
- **Mi perfil**: con regla de solo emergencia dice Solicita equipamiento de emergencia y abre el asistente; hoja Completa tu perfil sin subtitulo.
- **Varios**: ciudades del mundo, documento como ID, salud en card, navs estandarizadas, toasts pill, filtros unificados, boton de Google unificado, amigo secreto completo, cierres de Calendario y Mi perfil.

PENDIENTE PARA CLAUDE (no lo toca DeepSeek):
- Bloque liga punta de la piramide: congruencia liga->equipo, reglas de equipo, wizard crear equipo/liga (opcion B), llegar tarde, fondos de viaje, asamblea, liga con un solo Pivot, equipamiento en Mi perfil segun la liga, opciones de la ficha segun la liga.
- WFTDA/CRG en server (titulos de push ~7435 y 7455) y creditos del reglamento en assets/reglamento.json.
- Varias ligas y Mi perfil / definicion de cuentas (contrasena y PIN por ficha, eliminar cuenta solo la ficha, entrar a liga existente por la pagina vieja).
- Pagos dobles (aviso al registrar pago manual si hay pendiente del mismo mes/clase; aprobar o crear manual y anular pendiente).
- Femme Fatale (revisar su ficha / Reglas Equipos; necesita datos de Quindes).
- Al cambiar una regla que afecta puntos/recompensas/cobros: avisar antes de guardar que se afecta y por que, con ejemplo antes/despues, y avisar que se reajustaran funciones.
- Avisos de subir/bajar de equipo: push y en Novedades, con que hacer para no bajar o para subir; si el estado esta fijado (Veneno) no aplican.
- Enviar comentarios dinamico: en Error pedir donde estaba y que hizo; en Idea y Otro pedir detalle.
- Novedades > Te recomendamos: una pill con el tema (Tu perfil, Salud, Notificaciones...) en cada card.
- Multimoneda (Costa Rica USD+colones) despues de la beta.
- Inscripcion rapida (ocultar en beta) y crear liga v2 opcion B.

MIGRACIONES: ya aplicadas todas las de diciembre por Victor (incluye social_invitados.asiste y social_invitados.restricciones). No hay migraciones nuevas pendientes de aplicar al cierre de este registro.


## Ronda 17-12 (parte 15, DeepSeek Pro): auditoria completa y correcciones

**Auditoria de Pro hecha** (documentos en uditoria/, con archivo:linea):
- estilos.md: ~70 observaciones por seccion + Top 20 (navs, hojas vs formularios, cards, botones, campos, huesos, fades).
- acios_y_textos.md: ~70 estados vacios, ~11 textos tirados, ayudas/titulos bajo buscador, y la propuesta de estandar (TarjetaCrear / texto centrado / BannerAyuda).
- interacciones.md: filtros (1 a corregir), teclados que tapan boton (4), ruedas vs huesos, cortes de animacion, cacheo.
- 
eglas_textos_y_qa.md: ~67 textos que dependen de las reglas (con estado hecho/adaptar/ocultar) + 14 hallazgos de QA. Es el listado para Claude.

**Correcciones aplicadas (commits 17-12):**
1. Pildoras de navegacion animadas como Calendario (Progreso y Que llevar fijan el indice al tocar); barra de abajo que vuelve al inicio de la seccion (Calendario a su pildora, Progreso a Resumen, Liga/Mi perfil arriba).
2. Se quita la card Primeros pasos; la hoja Armamos tus equipos y reglas solo aparece si la liga no toco reglas (historial), abre Reglas y ya no dice valores por defecto.
3. Finanzas: Registrar deshabilitado sin importe.
4. Feedback guiado por tipo (Error pide donde y que hacias) y pill de tema en Te recomendamos.
5. FAB en pill (StadiumBorder); FilledButton.tonal con el color secundario; teclados que ya no tapan Guardar/Enviar (Planes, Recompensas, Pedir plan, Comentarios); Tareas Archivadas con filtros en bottom sheet; Nueva nota de Progreso sin teclado en hoja.
6. Textos tirados a BannerAyuda (Saldos, Cierres, A quien preguntar, baul); buscador sin la ayuda Escribe lo que buscas; ruedas de carga a Esqueleto en cursos, marcador, reglamento, partido, inventario, ficha, encuentro, habilidades; cortes con AnimatedSwitcher/AnimatedSize.
7. Cacheo: Directorio y Mis ligas en memoria por sesion; logos/fotos con CachedNetworkImage/LogoEquipo.
8. Estados vacios estandarizados con TarjetaCrear en Finanzas, Equipo, Liga, Inventario, Reglas, Directorio, Formas de pago, Eventos, Tareas, Progreso, Cursos y Social (con Quitar filtros en los No hay resultados).
9. QA: Registrar un pago usa los medios activos de la liga; prefijo telefonico segun el pais; ficha sin Automatico mientras cargan los equipos.

**Pendiente para Claude (no lo hace DeepSeek):** aplicar los textos por regla de uditoria/reglas_textos_y_qa.md (pagos, puntos, recompensas, equipamiento, viajes, ausencias, subir/bajar); los QA de diseno (tipos nuevos de notificaciones por defecto, Pivot sin areas, Reglas con acoplamiento a texto exacto); bloque liga punta de la piramide; WFTDA/CRG; pagos dobles; varias ligas/cuentas; Femme Fatale; multimoneda; desktop; redisenos de Progreso.

**Estado**: Calendario y Mi perfil cerrados; Flash cerrado; auditoria de Pro y sus correcciones aplicadas. Falta el trabajo de reglas y wizards de Claude de cara al lanzamiento.


### Ronda 17-12 (parte 16, Flash): animacion de pildoras y amigo secreto

Hecho (f816e40b):
- **Pildoras de navegacion (Progreso, Liga, Que llevar)**: la pill elegida ya se agranda y las otras se achican con animacion, como Calendario. Causa: en TabsFlotantes el ItemPill elegido iba envuelto en un ConstrainedBox y los demas no, asi que al cambiar de pestana el arbol cambiaba de forma y el AnimatedSize se recreaba (salto de golpe). Ahora se envuelve siempre igual; la barra de abajo ya animaba (test que lo comprueba).
- **Amigo secreto**: en Tu amigo secreto el ojo oculta solo el avatar y el nombre; las pistas, deseos y preguntas se ven siempre (antes con el ojo apagado se ocultaba toda la ficha). En la tarjeta de la portada el ojo sigue ocultando nombre y avatar.
- Tests nuevos: tabs_pills_animacion_test (pildoras ancho:true y barra de abajo) y amigo_cabecera_test.


### Ronda 17-12 (parte 17): Ligas en Pivot

Hecho (ef1479ad): se quita el boton **Pedir entrar** y su parrafo del bottom sheet que se abre al tocar una liga ajena en Ligas en Pivot (quedan el nombre, contacto y comunidad). El import que quedo sin uso se saco.


### Ronda 17-12 (parte 18, Flash): pedidos del mediodia

Hecho (commits ec434480, 820859f0, 52d9b28c, 8ee15af8, 2cbecc66, 58fcf596):
1. **Calendario**: el pill combinado de filtro y lupa crece/se achica con AnimatedSize como el filtro de Liga al pasar entre Tareas y Novedades.
2. **Tareas**: sin jaloneo al cambiar entre Archivadas y Recurrentes; al abrir una seccion el scroll se acomoda con el alto real del contenido nuevo (como Progreso) y queda el encabezado arriba.
3. **Ventanas**: el blur y el velo cubren toda la pantalla (incluidas barra de estado y de navegacion); velo y blur entran juntos con transicion suave; dialogo, fecha y hora usan el mismo camino; los menus con DialogoVidrio usan barrier transparente.
4. **Finanzas**: contenido bajo la barra con fade (aireArriba en vez de SafeArea arriba) y guardar/registrar fijo sobre el teclado en cuenta, saldos, conciliar, viajes, cobros del banco, pago de coaches y planes; los editores de cobros del banco y pago de coaches pasan a pantalla completa.
5. **Tareas › Personas fijas**: pantalla propia con buscador en la barra, la ayuda en card informativa y guardar fijo. Hoja de recurrente: titulo en una linea y subtitulo «1 de 1 cupo, se asigna automaticamente».
6. **Tareas archivadas editables** (con ajuste de puntos): al tocar una archivada se ve y se puede editar (titulo, notas, area, puntos) y cambiar quien la hizo; el servidor compensa lo acreditado (_puntosTareaCreditados en el mes de fecha_revision) y hay accion nueva adminPersonasArchivada. Cualquier cambio de puntos o persona mueve los puntos ya dados; se avisa en la confirmacion.
7. **Varios**: Pivots de la liga pasa a **Pivots**; la card **Que llevar** de la fiesta queda con el estilo de Amigo secreto (degradado e icono de fondo generico); **Tomar asistencia**: fundido arriba de la lista y aire de abajo correcto (antes la lista no scrolleaba hasta el final porque le faltaba aireAbajo).

**Gringa la Vikinga (respuesta a Victor)**: el «Debe» del 21 de noviembre sale de Registrar un pago > Clase: aparece cuando hay una reserva Cancelada con motivo «Vino sin reserva» o «Paso a deuda» para esa clase. «Vino sin reserva» lo genera el servidor al tomar asistencia (equipo que cobra por clase, evento posterior al 2026-11-16, mes impago, persona que no esta exenta y no es tecnico/coach) y crea un cargo «Clase del 21/11: vino sin reserva» mas la push «Quedo una deuda». No se pudo consultar la base desde aca (Supabase CLI sin acceso); para verificarlo: Finanzas > Saldos de personas (buscar Gringa) o ficha > Registrar un pago > Clase. Si fue error de asistencia, corregir la asistencia de ese evento anula la deuda; si pago, registrar el pago de esa clase; si no corresponde, anular el cargo desde Saldos.


### Ronda 17-12 (parte 19, Flash): logo, historial, reglas por temas y auditorias

Hecho (commits dfabecea, 326d2c94, 9d221954, 21673c1b):
1. **Mas sobre la liga - fila Logo**: si hay logo se muestra en lugar del icono a la izquierda (FilaAjuste admite leading); ya no se repite a la derecha.
2. **Historial de cambios en reglas** (categorias_screen.dart): titulo y frase propia para cada clave que registra el servidor; las desconocidas se humanizan; sin guiones bajos ni parentesis; formato «Ahora X. Antes Y.».
3. **Reglas de la liga** (reglas_liga_screen.dart): la seccion Liga se parte en temas con su titulo en la lista y en el filtro: Cuotas y pagos, Descuentos, Puntos y recompensas, Asistencia, Viajes y ausencias, Equipos y cambios de equipo, Equipo tecnico y personal, Cuentas y privacidad; Recompensas se integra a Puntos y recompensas. Se quito el filtro por tipo en la vista de liga (los temas lo reemplazan) y se conservo para reglas de un equipo con los mismos titulos de seccion. Tarjetas con texto largo: «Ver mas» / «Ver menos» con chevron y animacion (core/texto_expandible.dart), en liga y equipo. La vista de equipo se titula Reglas de <equipo>; los filtros se limpian al cambiar de vista; la busqueda abre la regla aunque el filtro la esconda.
4. **«Hoy nadie esta en su tiempo para ponerse al dia»** (servidor): ahora dice «Hoy nadie esta en riesgo de bajar de equipo.» / «Hoy N personas estan en riesgo de bajar de equipo y tienen un tiempo para ponerse al dia.».
5. **Reglas de un equipo** (categorias_screen.dart): orden Requisitos del equipo, Cobros y pagos, Puntos y asistencia, Equipamiento y cursos, De toda la liga (sin filtro); cada seccion responde a su filtro; al cambiar de equipo se reinicia estado y se descartan respuestas viejas; TextoExpandible en tarjetas y detalle.
6. **Personal de liga vacio**: sin «Copiar enlace»; «Crear un enlace nuevo» queda debajo de «Invitar a tu liga»; «Ver mas» expande el texto largo. Con miembros queda igual.
7. **Tareas: nav superior con fade**: EspacioFijo con encabezados fijos ya no pinta una copia solida; se desvanece como el resto (core/flotante.dart).
8. **Auditorias** en auditoria/reglas_textos.md (tarjeta por tarjeta: 17 de liga y 13 de equipo, veredicto y propuestas) y auditoria/permisos_roles.md (matriz por rol y huecos de servidor).

Pendiente de decision (auditorias):
- Textos de reglas: la mayoria de las tarjetas del servidor tienen textos que no coinciden con la logica (cuota: dias de gracia y «ya pago» con comprobantes; puntos: tardeCuenta; premios; ausencias: racha; minimo: dos horas; equipos: nombre del equipo inicial). Estan las propuestas concretas en el doc; falta que Victor decida y aplicar.
- Permisos por rol: huecos de servidor (escrituraDirecta sin area, partidos sin area ni alcance de equipo, coach que se amplia su propio alcance, areas faltantes). Requiere decision antes de tocar. El testeo por tipo de usuario conviene hacerlo despues de cerrar esos huecos y de Progreso (Claude).


## Claude, 17-12-2026: bloque 1 de seguridad

Hecho (no repetir): servidor sin Quindes por defecto (A4; solo el registro express viejo sigue en Quindes, el resto sin liga queda en una liga vacía y en el log como «[sin liga]»); QA-126 y QA-127 en `eliminarCuenta`; QA-100 del lado de la app (sin lectura con clave pública) y migración `20261221090000_quitar_lectura_anon.sql` lista para aplicar el lunes 21.
Pendiente de decisión de Victor: huecos de permisos por rol (`auditoria/permisos_roles.md`).
Para DeepSeek: si al probar algo aparece «No se encontró» o datos vacíos sin razón, avisar: puede ser una pantalla que no manda su liga (revisar el log «[sin liga]»).

### Ronda 17-12 (parte 20, Flash): invitar visible, nav inferior, Contenidos y textos de Reglas

Hecho (esta ronda):
1. **Invitar en Liga**: un solo FAB (como el + de Calendario) que al tocarlo ofrece «Invitar a <equipo o grupo que se esta mirando>» (solo Pivots) y «Crear un equipo»; si lo que se mira no se invita (Pivots, Sin actividad), el FAB dice «Crear un equipo» y abre directo. Pedido de Victor del 17-12 noche: se quitaron los pills de Invitar de la hoja del selector y de la vista del equipo. Equipos: EquipoRepo.cargarCodigosInvitacion (getTiers admin) y enlaceInvitacionEquipo; se comparte como la tarjeta existente. Personal de liga: PersonalLigaScreen.enlaceDeInvitacion (adminPersonalLiga enlace). Equipo tecnico no tiene enlace: abre EquipoTecnicoScreen (sumar a alguien de la liga); la fila para pedir ser coach esta en Mi perfil (se corrigio el texto del vacio, que decia Progreso). MenuAcciones ahora acorta textos largos con puntos suspensivos. Test invitar_liga_test.dart.
2. **Nav inferior**: la primera visita a una pestana (y la que se abre al iniciar) entra con fundido en vez de aparecer de golpe (CapaPestana stateful en inicio_shell.dart). Test pestana_fundido_test.dart.
3. **Progreso Contenidos y Tareas**: encabezados fijos con MascaraFija fundido 0 (el contenido ya no asoma por debajo del encabezado fijo, p. ej. Habilidades basicas); al abrir una seccion la vista se acomoda con AcomodoScroll (core/desplegable.dart) aunque la lista crezca; al cambiar de seccion el contenido que sale ya no empuja al que entra (SliverCaja/_SliverSuperpuesto). Tests coach_contenidos_test.dart y secciones_fijas_test.dart.
4. **Reglas: textos aplicados** (opcion A que eligio Victor): tarjetas del servidor (cuota, clases, puntos, equipos, premios, ausencias) y locales (sinCobro, cupon, racha, tolerancia, rectificaciones, minimo, privacidad) alineadas a la logica actual sin cambiar comportamiento; reglas de equipo (subir/bajar, pago de coaches, recompensa, equipamiento con prestamo/permiso, De toda la liga corregida, busqueda con texto visible y palabras separadas, unidades y coma decimal); POR EQUIPO en vez de EN CADA EQUIPO. El tema Descuentos se dejo con su nombre (pendiente para Claude). Pendientes por logica: modo automatico del corte, racha en ausencias, minimo en 0, permiso de uso en Equipamiento propio, miCasoEquipo, Parte de las reglas vs Equipamiento y cursos, Quitar la clase gratis de bienvenida, textoPeriodosSinCobro sin uso.
5. **Hoja de filtros de Reglas compacta**: Seccion en dos filas de chips que se deslizan juntas de derecha a izquierda dentro de un scroll horizontal con BordesDifuminados.
6. **Otros**: la busqueda de reglas de equipo desde Liga ahora tambien mira palabras; DISENO.md actualizado en la fila de Secciones fijas.
7. **PARA_CLAUDE.md** creado: dice que leer, decisiones pendientes (preguntas 2 a 5 de Victor y el testeo por rol) y resumen de lo hecho el 15, 16 y 17 de diciembre.

Verificacion: 343 tests verdes, flutter analyze sin errores ni warnings, deno check 32 errores (base 33).

## Pedidos de Victor (17-12-2026, noche), para Claude

- **Borrar la liga:** botón para borrar la liga entera con todos sus datos, con advertencia clara y confirmación (pedido de Victor). La liga «Test» (Pruebita1 y Pruebita2) se borró a mano desde la base el 17-12 a pedido de Victor.
- **Registro express para cualquier liga:** hoy `registro-express/` solo funciona para Quindes porque no manda la liga. Debe funcionar en cualquier liga, solo para los equipos de esa liga, y el enlace se tiene que poder enviar fácil y rápido desde la app (con la definición del 15-12: una vez por persona, solo por clase, con equipamiento, nombre y teléfono obligatorios, y que la clase elegida quede reservada).

## Claude, 17-12-2026: permisos por rol (R1 a R7, decisiones de Victor)

Hecho en el servidor (ver MANIFEST, «Permisos por rol en el servidor»): R1 a R4 y R6 como recomendaba la auditoría; R5 opción B (Personal de liga se anota a entrenar y toma tareas, sin cuota, puntos ni partidos; no se cambió código); R7: sin tema Descuentos, la clase gratis va en Cuotas y pagos.
Para DeepSeek: en la app, donde un botón de Pivot se muestre con `esAdmin` pero ahora el servidor pide un área (R7 de la auditoría), la acción va a responder «No tienes permiso para esta área». Conviene pasar esos botones a `tieneArea` con el área que figura en MANIFEST. Tampoco se cambió la app para la propuesta pendiente del equipo técnico: aparece como pedido pendiente para los Pivots, igual que cuando alguien pide sumarse.


## Claude, 17-12-2026: crear liga v2

- Hecho: asistente nuevo (ver MANIFEST, «Crear liga v2»). Victor lo prueba en el teléfono.
- Hecho también: Reglas en pirámide (ver MANIFEST). La nota anterior para DeepSeek sobre «Sin configurar» ya no hace falta.
- Hecho también: perfil en 3 pasos y pantalla «¡Listo!» (la liga se crea al terminar el perfil).
- Para DeepSeek (opcional): revisar que, con `usaPuntos === false`, ninguna otra pantalla (Recompensas, Mi perfil, Calendario) muestre puntos.

- Claude, 17-12 noche: tarea de Quindes «Gestionar equipamiento del fresh/mirlxs» pasada de expirada a Terminadas (Vic aprobada; la asignación iniciada de Laru sin cambios). Era la única. Pendiente cerrado.

- Claude, 17-12 noche: hechos pagos dobles, olvidé mi contraseña (y arreglo del código por correo sin liga), títulos de avisos del reglamento sin WFTDA. Marcar asistencia ya lo había hecho DeepSeek (ronda 16-12, punto 4): lo doy por cerrado.
- Claude, 17-12 noche: personal de liga sin roles de jugadorx (servidor y Mi perfil) y mínimo de personas en 0 sin aviso (PARA_CLAUDE 7, tercer punto).
- Para DeepSeek (textos, sin lógica): en PARA_CLAUDE 7, «Parte de las reglas» debe decir lo mismo que la sección («Equipamiento y cursos» o el que quede) y sacar «Quitar la clase gratis de bienvenida» de la tarjeta «Clases sueltas» si ya está en Cuotas y pagos.
- Claude, 17-12 noche: comida de eventos por tipo de plato (ver MANIFEST). DeepSeek: no tocar `por_persona` de secciones en porciones desde la app; lo calcula el servidor.
- Claude, 17-12 noche: Qué llevar sin pestañas, sugerencias, sin porcentajes y avisos de qué llevar (ver MANIFEST). DeepSeek: revisar textos de la vista nueva; no volver a poner pestañas ni porcentajes.
- Claude, 18-12: fiesta de Navidad de Quindes (19-12) con pedido de Victor: puré y ensalada de col pasados a Acompañantes, cake salado a Snacks; secciones con tipo de plato (postres y snacks en 0,5).
- Claude, 18-12: hechos eliminar la liga (migración aplicada) y registro rápido para cualquier liga (?liga=<slug>). Pendiente de revisar: que la página de registro rápido cumpla la definición del 15-12 (una vez por persona, solo por clase, nombre y teléfono obligatorios).

- (Claude, 18-12) Tareas: nuevo estado de asignación `no_terminada` (el Pivot decide al archivar). Si tocas listados de asignaciones, tenlo en cuenta: cuenta como 0 puntos.


## Claude, 18-12 noche (para que DeepSeek lo sepa)
- Resumen de Progreso rediseñado (mockup) lo hizo Claude completo, también la parte visual: no repetir. Ver MANIFEST «Resumen del mockup».
- Reglas pasó a secciones como Mi perfil con interruptores dentro de cada sección (MANIFEST «Reglas por secciones»).
- Habilidades: un grupo se abre para una persona cuando se le evalúa algo de él; `getFichaDeportiva` con `todas: 'true'` para quien evalúa.
