# Propuesta: reglas y sanciones proporcionales (para aprobar, 15-12-2026)

Preparada por DeepSeek (Pro) a partir del código actual y de las notas de Victor. No toca código todavía: espera su aprobación.

## A. Cómo están hoy

- La pantalla de Reglas muestra **6 tarjetas**: Cuota y pagos, Clases sueltas, Puntos, Equipos y cambios de equipo, Recompensas por pagos a tiempo y Ausencias. Cada tarjeta tiene «Cambiar» que abre el editor correcto (algunas van a Finanzas).
- En el asistente de crear liga se asumen reglas que nadie eligió (lista de la revisión A8): umbrales de equipo en 0, racha de puntos activa, corte en revisión, 25 % al equipo técnico, etc. Los equipos iniciales nacen **sin código de invitación**.
- El FAB «Crear regla» solo permite sumar «Una recompensa» y «Meses sin cobro»; la opción «Requisitos de un equipo» no crea nada: solo te lleva a ver las reglas de ese equipo y hay que tocar «Crear regla» de nuevo (el bug que reportó Victor).

## B. Qué se propone para Reglas

1. **Un solo lugar, siempre igual.** La pantalla de Reglas se queda como está (6 tarjetas + subsecciones), con cada tarjeta explicando en un párrafo qué es, a quién aplica y cómo se cambia, para que una persona nueva lo entienda sin leer código.
2. **Arreglar el flujo de equipo.** Quitar «Requisitos de un equipo» del FAB de crear regla (no es "crear", es "editar la regla de un equipo"). Para editar los requisitos de un equipo se usa la tarjeta «Equipos y cambios de equipo» → «Cambiar» → elegir equipo → «Qué pide». Eso ya casi funciona; solo hay que terminar de enlazarlo y que el FAB deje de ofrecer esa opción.
3. **Crear liga, opción B.** En **Paso a paso**, un paso claro de «Reglas de equipo»: a qué equipo entra la gente nueva y qué pide cada equipo (clases, puntos, período) para subir y bajar. En **Rápido**, no se pregunta; el resumen y la pantalla final explican que la liga se crea con valores por defecto y que las reglas se ajustan después en Reglas.
4. **No asumir reglas al crear.** Los valores por defecto de la liga nueva se revisan con Claude (su punto 4): que queden en blanco o en "no se usa", y que el asistente pregunte solo lo que define la liga (si cobra, cómo, si usa puntos), no el resto.

## C. Sanciones proporcionales (prioritario)

**Problema real de Victor:** si una persona no viene en un mes con pocas clases (por descanso o cancelaciones), al volver le toca la sanción como si el mes hubiese sido normal.

**Propuesta:** que el "mes que cuenta" para subir y bajar se mida contra lo que de verdad se entrenó, no contra el calendario:

- Para **bajar** (tiempo de gracia): un mes solo descuenta si hubo actividad. Si el mes fue temporada de descanso o no hubo clases, no descuenta ni se pierde el tiempo de gracia.
- Para **subir** (meses consecutivos cumpliendo): un mes cuenta como "cumplido" solo si hubo actividad y la persona cumplió **proporcionalmente** a lo habilitado (por ejemplo, si en el mes hubo 6 clases y ella fue a 5 de 6, cumplió; si fue a 5 de 12, no).
- El mínimo de "venir a N clases" también se ajusta a lo habilitado (hoy ya lo hace parcialmente cuando se cancelan clases; falta incluir la temporada de descanso).

**Configuración:** una regla de la liga, **activada por defecto**, con un interruptor «Sanción proporcional a lo entrenado (sin contar descanso ni clases canceladas)» dentro de la tarjeta «Equipos y cambios de equipo», y un texto que lo explique.

**Implementación:** el servidor calcula, para cada persona y período, los entrenamientos habilitados (quitando temporada de descanso y eventos cancelados) y compara contra lo que la persona asistió o cumplió. No cambia puntos ni historial: solo cambia la cuenta de qué mes cuenta y qué se exige.

## D. Preguntas para Victor (antes de implementar)

1. ¿El mínimo del mes (venir a N clases / sumar N puntos) debe ser proporcional a lo habilitado, o solo el conteo de meses consecutivos y la gracia?
2. ¿La temporada de descanso anula el mes para todos, o solo para quien estaba en descanso?
3. En el ascenso (meses seguidos): si un mes es de descanso total, ¿se ignora (no corta la racha) o se corta?
4. ¿Querés que en el resumen de cada persona se explique cuánto entrenó contra lo habilitado, o solo en la tarjeta de la regla?
