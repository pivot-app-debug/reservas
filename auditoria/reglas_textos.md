# Auditoría de textos: Reglas de la liga y Reglas de equipo

**Fecha:** 17/12/2026, 13:35 (hora de Ecuador).
**Tipo de trabajo:** solo lectura y redacción. No se tocó código, tests ni commits.
**Objeto:** contenido de las tarjetas de Reglas de la liga y Reglas de equipo, y etiquetas de la pantalla. No se audita el diseño ni la navegación.

**Fuentes revisadas:**

- `supabase/functions/api/index.ts`, función `reglasLiga` (tarjetas del servidor y textos de `corte`).
- `app/lib/pivots/reglas_liga_screen.dart` (`_locales`, pantalla, filtros, tarjeta de corte, búsqueda).
- `app/lib/pivots/categorias_screen.dart` (`_Regla`, `_EquipoScreen`, `ReglasDeEquipo`, `entradasBusqueda`, textos de corte y de subir/bajar).
- `app/lib/pivots/cobro_equipo_screen.dart` (`textoCobroEquipo`, `modosCobro`).
- `supabase/functions/recalcular-categorias/index.ts` (cálculo real de equipos, mínimos y corte).
- `app/lib/core/periodos_sin_cobro.dart` y `app/lib/eventos/rectificacion.dart` para los textos de esos dos temas.

**Nota sobre cambios concurrentes:** mientras se hacía esta auditoría, otro agente estaba modificando `reglas_liga_screen.dart`, `categorias_screen.dart` y `api/index.ts`: agregó los temas y el filtro por sección, cambió algunos títulos de sección de equipo y corrigió la línea de `eqT.liga`. Las citas de línea son las del árbol de trabajo al 17/12/2026 a las 13:35. Los veredictos se centran en el contenido; donde una etiqueta ya se estaba corrigiendo, se indica.

**Cómo leer los veredictos**

- **BIEN:** el texto se entiende, es neutral y coincide con la regla real. No se propone cambiar.
- **MEJORAR:** la regla es correcta, pero el texto se puede hacer más claro, preciso o consistente sin cambiar lo que promete.
- **CAMBIAR:** el texto promete algo distinto de lo que hace el código, o es tan incompleto que puede llevar a una decisión equivocada. Se da una propuesta concreta.

**Nota de campos:** las tarjetas no tienen un campo `info`; el servidor usa `regla`, `liga`, `tuyo`, `noAplica` y `equipos`. En este documento se transcriben esos campos. `noAplica` es lo que la pantalla muestra dentro del bloque TU CASO cuando la regla no le corresponde a la persona.

---

## Mapa de veredictos

### Tarjetas del servidor (liga)

| id | Título visible | Veredicto |
|---|---|---|
| `cuota` | Cuota y pagos | CAMBIAR |
| `clases` | Clases sueltas | CAMBIAR |
| `puntos` | Asistencia y puntos | CAMBIAR |
| `equipos` | Equipos y cambios de equipo | CAMBIAR |
| `premios` | Recompensas | CAMBIAR |
| `ausencias` | Ausencias: viaje, lesión y otras | CAMBIAR |

El servidor manda el título `Recompensas por pagos a tiempo` para `premios`, pero la app muestra `Recompensas` (`_tituloDe`). Conviene unificar el nombre.

### Tarjetas locales (liga)

| id | Título visible | Veredicto |
|---|---|---|
| `deuda` | Si alguien debe | BIEN |
| `sinCobro` | Meses sin cobro | CAMBIAR |
| `cupon` | Clase gratis de bienvenida | MEJORAR |
| `racha` | Racha de asistencia | MEJORAR |
| `tolerancia` | Llegadas tarde | CAMBIAR |
| `rectificaciones` | Corregir una asistencia | CAMBIAR |
| `minimo` | Pocas personas en un evento | CAMBIAR |
| `privacidad` | Puntos de otras personas | MEJORAR |
| `personal` | Personal de liga | BIEN |
| `tecnico` | Equipo técnico | BIEN |
| `cuentas` | Cuentas de la liga | BIEN |

### Tarjetas de Reglas de equipo (claves de `ReglasDeEquipo`)

| clave | Pregunta visible en Reglas | Veredicto |
|---|---|---|
| `qué pide` | ¿Qué pide para seguir en X? | BIEN (con reserva en Tu caso) |
| `cómo se sube` | ¿Cómo se sube desde Y? | MEJORAR |
| `cuándo se baja` | ¿Cuándo se baja? | MEJORAR |
| `Cobros` | ¿Cómo se paga en X? | MEJORAR |
| `Clases de gracia` | ¿Se puede entrenar sin haber pagado el mes? | BIEN |
| `Pago al equipo técnico` | ¿Cuánto recibe el equipo técnico? | MEJORAR |
| `Fecha límite de pago` | ¿Tiene su propia fecha límite de pago? | BIEN |
| `Recompensa por pagar a tiempo` | ¿Hay premio por pagar a tiempo? | MEJORAR |
| `Equipamiento propio` | ¿Pide equipamiento propio? | BIEN (con reserva en Tu caso) |
| `Curso aprobado` | ¿Pide tener un curso aprobado? | BIEN |
| `Préstamo de equipamiento` | ¿Cuándo se puede pedir equipamiento de la liga? | BIEN |
| `Puntos por asistencia` | ¿Venir a entrenar suma puntos? | MEJORAR |
| `Qué cuenta como clase` | ¿Qué cuenta como clase? | BIEN (con reserva en Tu caso) |

---

# 1. Tarjetas de la liga que arma el servidor

## 1.1. `cuota`: Cuota y pagos

**Texto actual (esencial)**

- `regla`:
  - "La cuota es de <monto> al mes y vence el día <N> de cada mes."
  - Con recargo: "Sin recargo hasta el <N> de <mes>. Desde el <N+1> de <mes> se suman <monto> de recargo." (o el porcentaje con su monto).
  - Sin recargo: "No hay recargo por pagar después del vencimiento."
  - Caso sin cobro: "La liga no cobra cuota mensual."
- `liga` (solo Pivot): "Este mes <N> personas pagan cuota: <X> ya pagó, <Y> debe pagar y <Z> todavía no tiene que pagar porque no usó su clase de gracia." Cuando hay recargo: "Si pagan después del <N> de <mes>, se les suma el recargo."
- `equipos`: "En <equipo> tienes <N> clase(s) al mes sin que se te pida pagar. Desde la siguiente, hay que pagar la cuota del mes." y "Un equipo sigue las reglas de la liga, con una diferencia: su cuota es de <monto> en vez de <monto>."
- `tuyo`: "Tu cuota de <mes> es de <monto>. Si la pagas hasta el <N> de <mes>, pagas <monto>. Desde el <N+1> de <mes>, pagas <monto>." Si no hay vencimiento: "Tu cuota es de <monto> al mes." Cuando el equipo lo permite: "En tu equipo puedes elegir pagar por clase en vez de la cuota mensual." Con clases de gracia: "Tienes <N> clase(s) al mes..." con la explicación correspondiente.
- `noAplica`: "No te aplica: ..." según personal de liga, exención, equipo sin cobro o equipo que paga por clase.

**Se entiende** en lo general. Es neutral. **No coincide con la regla real** en tres puntos:

1. **Los días de gracia no se descuentan.** El recargo real se aplica después de `cuotaVenceDia + cuotaGraciaDias` (`_recargoCuota`, `api/index.ts:2902-2915`). El texto dice que el recargo empieza el día siguiente al vencimiento. La tarjeta de equipo sí menciona los días de gracia; la de la liga no. Tampoco avisa si el recargo es mensual (se repite por cada mes de atraso, `cuotaRecargoModo === 'mensual'`).
2. **"ya pagó" incluye pagos que no están aprobados.** El conteo usa `_estadosCuotaMes`, que devuelve `al_dia`, `en_revision` y `debe`, y suma como pagados todos los que no son `debe` (`api/index.ts:5923-5934` y `17041-17078`). Un comprobante o una reserva pendiente en revisión no es un pago. Conviene decir "ya está al día".
3. **Solo describe la cuota mensual de la liga.** Si un equipo cobra por clase, según el equipamiento o sin cobro, la regla superior sigue diciendo "La cuota es de X al mes". La tarjeta de la liga muestra las diferencias de precio por equipo, pero no los modos de cobro, ni fechas límite o recargos propios de cada equipo. Eso puede contradecir lo que dice la tarjeta de ese equipo.

Además:

- "no usó su clase de gracia" está en singular siempre, aunque `graciaClases` puede ser 2 o más. Y con 0 clases de gracia, el conteo de `enGracia` incluye a quien no vino a ninguna clase, como si no hubiera usado su clase de gracia. Mejor: "aún no llega a las clases que obligan a pagar".
- Cuando ya pasó el día de vencimiento, el texto salta al vencimiento del mes siguiente. Una persona que está atrasada en el mes en curso ve el vencimiento de enero y no ve ninguna mención a lo que debe ahora. La tarjeta de deber es otra, pero el texto no aclara que está mostrando el próximo vencimiento.

**Propuesta concreta**

- `regla`:
  - "La cuota mensual es de <monto> y vence el día <N> de cada mes."
  - "Los días de gracia del equipo corren antes del recargo. Si se paga después de ese plazo, se suma <monto de recargo>." Si el recargo es mensual: "... y se repite por cada mes de atraso."
  - Si hay equipos con modos distintos: "Los equipos que cobran por clase, según su equipamiento o sin cobro no pagan esta cuota mensual; sus condiciones se ven en Reglas de equipo."
- `liga`: "Este mes <N> personas pagan cuota: <X> ya está al día, <Y> debe pagar y <Z> todavía no tiene que pagar porque aún no llega a las clases que obligan a pagar."
- `equipos`: mostrar la diferencia de precio, y también una línea para los equipos con modo distinto o con fecha, recargo o gracia propios. Si no se quiere detallar todo ahí, agregar: "Las fechas, los recargos y las clases de gracia de cada equipo se ven en Reglas de equipo."
- `tuyo`: "Próximo vencimiento: la cuota de <mes> es de <monto> y vence el día <N>. Puedes pagarla sin recargo hasta el <N+gracia> de <mes>." o, si no hay gracia, "hasta el día <N>". Si no hay vencimiento fijo: "Tu cuota es de <monto> al mes."
- En las acciones: "Quitar el recargo" no debería prometer que "no se suma recargo a las cuotas que se paguen tarde" sin aclarar que solo quita el de la liga. Los equipos con recargo propio lo conservan. Mejor: "Desde ahora no se suma recargo de la liga a las cuotas que se paguen tarde. Los equipos con regla propia la conservan. Lo ya cobrado no cambia."

**Veredicto: CAMBIAR.** Es la tarjeta que más importa cuidar porque habla de dinero. El texto actual puede hacer que una persona pague antes del plazo real (por no ver los días de gracia) o que un Pivot crea que alguien pagó cuando solo mandó el comprobante.

---

## 1.2. `clases`: Clases sueltas

**Texto actual (esencial)**

- Si hay precio por clase: "Se puede pagar por clase sin cuota mensual. Cada clase cuesta <monto>."
- Si además hay cuota mensual, `tuyo` genérico: "Si vienes a 3 clases en el mes, pagas <monto x 3>. Si vas a venir a <N> clases o más, te conviene la cuota mensual de <monto>."
- Según el equipo:
  - "En tu equipo puedes elegir entre la cuota mensual de <monto> y pagar por clase. Si en un mes vas a venir a menos de <N> clases, te conviene pagar cada clase a <monto>."
  - "En tu equipo pagas por clase: cada una cuesta <monto>."
- Si no hay precio: "No se venden clases sueltas: se entrena con la cuota mensual." o "La liga no cobra por clase."
- `noAplica`: "No te aplica: en tu equipo no se paga." / "No te aplica: pagas cuota mensual y tus clases ya están incluidas."

**Se entiende**, pero **la regla general no es cierta para todos los equipos**. El código de reservas decide si se puede pagar por clase según el modo del equipo (`ReservasRepo.opciones`): un equipo "por mes" solo ofrece mensualidad; uno "según su equipamiento" solo ofrece clase si se usa equipamiento de la liga; y un equipo puede tener precio de clase propio aunque el precio de la liga sea 0. La tarjeta usa el precio de la liga (`getPreciosClases({}, null)`) para la regla, no los modos ni precios de cada equipo. El `tuyo` individual corrige el caso, pero el texto de arriba igual promete algo que no se puede hacer en un equipo que solo cobra por mes.

El ejemplo de "3 clases" está fijo en el código y choca con el cálculo real de `N = ceil(cuota mensual / precio de clase)`. Si N es 2 o 3, decir "si vienes a 3 clases pagas X" y a la vez "si vienes a 2 o más te conviene la cuota" puede resultar contradictorio o pagar de más. Además ese `tuyo` genérico usa "clases" sin verificar que el equipo permita elegir.

**Propuesta concreta**

- `regla`: "Las clases sueltas cuestan <monto> cada una. Solo se pueden pagar en los equipos que tienen habilitado el pago por clase; en los que cobran solo cuota mensual, las clases están incluidas."
  - Si hay equipos con precio propio: "Cada equipo puede tener su precio de clase; se ve en su tarjeta."
  - Si no se vende en la liga: "La liga no vende clases sueltas; se entrena con la cuota mensual." Aclarar si ningún equipo las vende y no usar esa frase si algún equipo tiene precio propio.
- `tuyo` genérico: "Si vienes a menos de <N> clases en el mes, pagas <monto por clase>; desde <N> clases, la cuota mensual de <monto> sale mejor." Eliminar el "3" fijo.
- En el caso de elegir: la frase actual está bien, pero conviene decir "menos de <N> clases" y "a partir de <N>" (hoy solo dice "menos de <N>" y no aclara el empate). Si N es 1, el mensaje de "menos de 1 clase" no tiene sentido; en ese caso decir directamente que la cuota mensual conviene desde la primera clase.

**Veredicto: CAMBIAR.** El texto general promete una forma de pago que no todos los equipos habilitan; es un tema de dinero y conviene que la regla de la liga no contradiga a la regla del equipo.

---

## 1.3. `puntos`: Asistencia y puntos

**Texto actual (esencial)**

- `regla`:
  - "Cada vez que vienes a tiempo sumas <N>. Si llegas tarde, sumas <M>." o "Si llegas tarde, no sumas puntos."
  - "La liga no usa puntos por asistencia."
- `liga` (solo Pivot, si hay datos del mes): "En <mes> la liga lleva <N> puntos por asistencia."
- `tuyo`: "Este mes llevas <N> puntos por asistencia."
- `noAplica`: "No te aplica: el personal de liga no suma puntos por asistencia."

**Se entiende** y el tono es correcto. **No coincide** con el cálculo real cuando el equipo tiene apagado que llegar tarde sume:

- El servidor decide cuánto vale cada marca con `_valorMarca` (`api/index.ts:9088-9093`), que devuelve 0 si `tardeCuenta === false`. La tarjeta usa solo `v.tarde > 0` (`api/index.ts:6004`), sin mirar `v.tardeCuenta`. Con una versión que tenga `tarde: 0.5` y `tardeCuenta: false`, la tarjeta promete medio punto por llegar tarde y el sistema da 0.
- Si `aTiempo` es 0 y `tarde` es mayor que 0 (es una configuración posible), la tarjeta dice "La liga no usa puntos por asistencia", aunque llegar tarde sí sume.
- Los valores de puntos pueden ser distintos por equipo (`_versionEn` usa el equipo de la persona). Para un Pivot, la tarjeta "Asistencia y puntos" usa la versión de su propio equipo; "La liga" puede no ser el valor de la liga. Debería decir "En tu equipo".

**Propuesta concreta**

- `regla`:
  - Si `aTiempo > 0`: "Cada clase a la que llegas a tiempo suma <N>." / "Si llegas tarde, suma <M>." o "Si llegas tarde, no suma puntos."
  - Si `aTiempo === 0` y `tardeCuenta` con `tarde > 0`: "En tu equipo solo suma llegar tarde: <M> por clase."
  - Si no suma ninguna: "En tu equipo no se suman puntos por asistencia."
- Cambiar "La liga no usa..." por "En tu equipo no se suman..." (la versión de puntos es por equipo).
- Si hay una próxima versión con fecha, se puede agregar: "Desde el <fecha>: ...". La tarjeta de equipo ya muestra el próximo cambio; en la de la liga no aparece.

**Veredicto: CAMBIAR.**

---

## 1.4. `equipos`: Equipos y cambios de equipo

**Texto actual (esencial)**

- `regla`:
  - Por cada equipo no inicial: "Para estar en <equipo> hay que venir a <N> clases al mes o sumar <N> puntos de tareas." (y/o según la lógica). "Quien no cumple tiene <N> meses para ponerse al día sin que lo cambien de equipo; si en ese tiempo tampoco cumple, pasa a <equipo inicial>." (o "Quien no cumple pasa a..." si no hay gracia).
  - "El mínimo se ajusta a lo que de verdad hubo ese mes: si hay descanso, se cancelan clases o no hay tareas suficientes, el mínimo baja a lo que hubo y nunca se pide más de eso; si no hubo nada, esa parte no cuenta."
  - Automático: "Los cambios de equipo se aplican solos el día <N> de cada mes: si alguien cumple los requisitos hoy, cambia en ese corte. Lo ya cobrado o ya dado no cambia."
  - Revisar: "Los cambios de equipo se revisan el día <N> de cada mes: la lista llega a Notificaciones y un Pivot la aprueba. Nada cambia solo. Lo ya cobrado o ya dado no cambia."
- `liga` (solo Pivot): "Hoy <N> personas están en riesgo de bajar de equipo y tienen un tiempo para ponerse al día." / "Hoy nadie está en riesgo de bajar de equipo." (Esta línea ya se corrigió en el árbol de trabajo; queda bien.)
- `tuyo`:
  - "Estás en tu tiempo para ponerte al día en <equipo>: si este mes cumples lo que pide el equipo, sigues en <equipo>; si no, pasas a <equipo inicial>."
  - "Estás en <equipo>. Para seguir, cada mes tienes que cumplir lo que pide el equipo."
  - "Estás en <equipo inicial>. Para subir a <equipo> hay que cumplir lo que pide <N> meses seguidos; llevas <M>."
- `noAplica`: personal de liga; estado que congela ("No te aplica por ahora: estás «X» y tu equipo queda como está hasta que vuelvas...").

**Se entiende** en lo general, pero hay errores de contenido importantes:

1. **Falta el equipo en la frase de subir.** En `api/index.ts:6053` dice "Para subir a <equipo> hay que cumplir lo que pide <N> meses seguidos". Falta el nombre del equipo después de "pide". Debería ser "hay que cumplir lo que pide <equipo> durante <N> meses seguidos". Esto lo ve cualquiera que esté en el equipo inicial, que suele ser la mayoría.
2. **"Nada cambia solo" no siempre es cierto.** En el modo revisar hay un interruptor `autoAprobar` que, si nadie revisa la lista, aplica los cambios el día del corte (`_cronCorteEquipos`, `api/index.ts:1953-2008`). Ese interruptor se edita en la tarjeta "Cuándo se aplican los cambios": "Si nadie la revisa, se aplica sola". La omnipresente tarjeta de equipos no lo menciona. Debe decir: "si nadie la revisa a tiempo, se aplica sola el día del corte" cuando `autoAprobar` es verdadero, y "nada cambia solo" solo cuando es falso.
3. **El modo automático no espera al día N.** En `recalcular-categorias` la condición `revisar = corteMiembro.modo !== 'auto'` hace que, en automático, la categoría se actualice en cada recálculo, no el día N. El texto "se aplican solos el día N de cada mes" no coincide con el código. La tarjeta "Cuándo se aplican los cambios" y su resumen ("Automático: se aplica solo el día N de cada mes") repiten el mismo problema. Hay que decidir qué se quiere: si la regla es que se aplique el día N, corregir el cálculo; si no, cambiar el texto (por ejemplo: "se aplican solos cuando la liga recalcula, después de cada entrenamiento o al cerrar el mes; no esperan a una fecha fija"). Preguntar a Víctor antes de tocar el cálculo, porque cambia cuándo se mueve la gente de equipo.
4. **Unidades fijas en "mes".** `periodo_unidad` puede ser día, semana, mes o año, y `ventana_meses` puede ser mayor que 1; `gracia_unidad` también puede cambiar. La tarjeta siempre dice "al mes" y "meses". La app ya tiene `_Regla.texto` y `textoPlazo` que arman esa frase con la unidad correcta; el servidor debería usar el mismo criterio.
5. **El corte que se usa es el del equipo de quien lee.** La tarjeta toma `_corteDeEquipo(yoFila.categoria)` (`api/index.ts:6021`), y habla como si fuera la regla de toda la liga. Con cortes por equipo, lo correcto es "En tu equipo, los cambios se aplican el día..." o mostrar el corte de cada equipo.
6. **Pasa a "el equipo inicial" aunque haya equipos intermedios.** El cálculo usa `mejorTierPara`: al bajar, la persona puede quedar en un equipo intermedio que todavía cumple, no siempre en el inicial (`recalcular-categorias`, `mejorTierPara`). Si la liga tiene tres o más equipos, la frase "pasa a <inicial>" puede ser falsa. Sugerencia: "pasa al equipo que le corresponde según lo que cumple".
7. **"Lo ya cobrado o ya dado no cambia"** está copiado de las reglas de dinero. En esta tarjeta, lo que importa es que no se recalculan asistencias ni puntos de meses anteriores. Mejor: "Las asistencias y los puntos que ya contaron no se recalculan."
8. La frase del mínimo está bien, pero "ese mes" debería ser "en el período que se evalúa" si un equipo usa una ventana de varios meses.
9. En `tuyo` del período de gracia no se muestra la fecha hasta la que hay que ponerse al día; el cálculo la guarda (`tier_riesgo_hasta`) y la tarjeta de equipo sí la muestra. Conviene agregarla.

**Propuesta concreta**

- Corregir el `tuyo` del equipo inicial: "Estás en <equipo inicial>. Para subir a <equipo> hay que cumplir lo que pide <equipo> durante <N> meses seguidos; llevas <M>."
- Línea de revisión según `autoAprobar`:
  - Con aprobación automática: "Los cambios de equipo se revisan el día <N> de cada mes: la lista llega a Notificaciones antes; si nadie la revisa, se aplica sola el día <N>. Las asistencias y los puntos que ya contaron no se recalculan."
  - Sin aprobación automática: "Los cambios de equipo se revisan el día <N> de cada mes: la lista llega a Notificaciones y un Pivot la aprueba. Nada cambia solo. Las asistencias y los puntos que ya contaron no se recalculan."
- Frase de automático: mantener "el día <N>" solo si se corrige el cálculo para que respete ese día; si no, "se aplican solos cuando la liga recalcula".
- "En tu equipo, ..." para el corte y para los mínimos.
- Reemplazar "mes" por la unidad configurada; reusar el formato de `_Regla.texto`.
- `tuyo` en riesgo: "Estás en tu tiempo para ponerte al día en <equipo>, que termina el <fecha>: si cumples lo que pide <equipo> antes de esa fecha, sigues en <equipo>; si no, pasas a <el equipo que corresponda>."
- Si hay más de dos equipos, no afirmar que siempre se pasa al inicial.

**Veredicto: CAMBIAR.** Hay una frase gramaticalmente rota que ve mucha gente (el equipo inicial), y el texto del corte promete comportamientos que el código no tiene en dos de sus modos.

---

## 1.5. `premios`: Recompensas (el servidor la llama Recompensas por pagos a tiempo)

**Texto actual (esencial)**

- "Quien paga la cuota hasta el día <N> recibe <premio>." (solo si la liga tiene fecha de vencimiento).
- Por cada regla de recompensa activa: "Quien logra <condición> recibe <premio>." o "En <equipo>, quien logra <condición> recibe <premio>."
- Si no hay líneas: "La liga no tiene recompensas por ahora."
- `tuyo`: "Si pagas tu cuota hasta el día <N>, recibes <premio>." / "La recompensa por pagar a tiempo no te aplica porque no pagas cuota mensual. Las demás recompensas sí." / "Como eres personal de liga, no recibes las recompensas de racha ni las del mes."
- `noAplica`: "No te aplica: ...".
- `liga` (solo Pivot): "En <mes> se dio 1 recompensa." / "En <mes> se dieron <N> recompensas."

**Se entiende** en general. **No coincide** con el código en estos casos:

1. **Si la liga no tiene fecha de vencimiento fija, la recompensa desaparece del texto, pero sigue existiendo.** El servidor solo agrega la línea de pago a tiempo si `vence` (la fecha de la liga) es mayor que cero (`api/index.ts:6064`). El cálculo real, en cambio, usa `_diaPuntoExtra`: si no hay día de vencimiento, la fecha límite para el premio es el día 15 (`api/index.ts:17298-17301`, y se aplica en `17464-17489`). Con `cuotaVenceDia` en 0 y la recompensa activa, la tarjeta muestra "La liga no tiene recompensas por ahora" aunque el sistema sí da un punto extra. Igual pasa con `prem.tuyo`, que también exige `venceMio`.
2. **No incluye las recompensas por pagar a tiempo propias de cada equipo.** La variable `reglasRec` trae `reglas_recompensa`, pero la recompensa por pago a tiempo se guarda en `recompensaPago` y puede tener una versión por equipo (`porEquipo`). La tarjeta solo arma la línea de la liga; las de equipo no aparecen en la regla (solo en el TU CASO de quien lee, si es su equipo). Para un Pivot, la visión de la liga está incompleta.
3. **Puede prometer una clase gratis que no se puede usar.** El premio por pago a tiempo con clase gratis solo sirve en un equipo que cobra por clase (`_recompensaPago`, `api/index.ts:17083-17092`). La línea de la liga usa `_textoRecompensa(rp)` con `rp` crudo, sin ese filtro. Si la recompensa de la liga incluye clase gratis pero los equipos cobran por mes, la tarjeta promete algo que no se entrega.
4. **Puede quedar una frase vacía.** Si `recompensaPago.activa` es verdadera pero todos los componentes son 0 y la clase gratis no corresponde, `_textoRecompensa` devuelve una cadena vacía y la regla queda "Quien paga la cuota hasta el día N recibe .". `activa` en los datos crudos no es lo mismo que "tiene algo que dar" en `_recompensaPago`.
5. **Título distinto.** El servidor manda "Recompensas por pagos a tiempo" y la app lo pisa con "Recompensas". Unificar: usar "Recompensas" en ambos lados. La tarjeta también incluye premios que no son por pagos (racha, tareas, % de asistencia), así que "Recompensas" es el título correcto.

**Propuesta concreta**

- Calcular la línea de pago a tiempo con `_recompensaPago` (que ya filtra los componentes usables) y con `_diaPuntoExtra` como fecha límite. Si no hay fecha límite fija, decir "hasta el día 15".
- Filtrar el componente de clase gratis según el modo de cobro del equipo al que aplica.
- Incluir una línea por cada equipo con `recompensaPago` propio: "En <equipo>, quien paga la cuota hasta el día <N> recibe <premio>." Si es la de la liga, "Quien paga la cuota hasta el día <N> recibe <premio>."
- No agregar la línea si el premio no tiene ningún componente que entregue.
- Título visible: "Recompensas" en el servidor y en la app.
- `tuyo`: si no aplica por no pagar cuota, mantener; si el premio de su equipo tiene activa verdadera y componentes vacíos, no mostrar premio.

**Veredicto: CAMBIAR.**

---

## 1.6. `ausencias`: Ausencias: viaje, lesión y otras

**Texto actual (esencial)**

- `regla`: "Si avisas que estás «Lesionadx», «De viaje», «Enfermedad»..., tu equipo y tu racha quedan como están. Los días que no estás no cuentan como faltas ni para bajar de equipo, y el mes en que vuelves tampoco." / Si no hay estados que congelen: "Las ausencias cuentan como faltas."
- `liga` (solo Pivot): "Hoy <N> persona(s) está(n) fuera con su equipo congelado." / "Hoy no hay nadie fuera."
- `tuyo`: "Estás «X». Tu equipo queda como está y el mes en que vuelvas no cuenta para cambiarte de equipo." / "Si te vas a ausentar, avísalo en Asistencia anticipada: esos días no te cuentan como faltas."
- `noAplica` en la tarjeta de equipos: "No te aplica por ahora: estás «X» y tu equipo queda como está hasta que vuelvas. El mes en que vuelvas tampoco cuenta."

**Se entiende** la idea general, pero hay tres problemas de contenido:

1. **"Tu racha queda como está" no es cierto.** `_reconstruirRachasHistoricas` (`api/index.ts:12687-12818`) no mira `estado_miembro`: solo mira las marcas de asistencia. `rachaEfectiva` (`14185-14189`) devuelve 0 si la última asistencia es anterior al último evento disponible. Un evento al que no se va durante una ausencia cuenta como falta implícita y corta la racha. Si la racha debe quedar congelada, hay que implementarlo en el cálculo; si no, quitar esa promesa del texto.
2. **Algunos estados requieren aprobación de un Pivot.** "Si avisas que estás..." suena a que basta con avisar. Estados como Lesionadx, Enfermedad o Situación personal tienen `aprobacion: true` en `REGLAS_LIGA_BASE` (`api/index.ts:1363-1372`), y el equipo queda congelado cuando el estado se aplica, no cuando se pide. El texto debe aclarar que el estado se activa cuando un Pivot lo aprueba (o cuando corresponda según el estado).
3. **Usa «» y la palabra "faltas".** "Faltas" no es una unidad que el cálculo de equipos mida; lo que importa es bajar de equipo y los días de ausencia. Además, en el caso sin estados que congelen la tarjeta dice "Las ausencias cuentan como faltas" y en TU CASO invita a avisar en Asistencia anticipada porque "esos días no te cuentan como faltas": se contradicen. Asistencia anticipada sí puede actualizar el estado cuando la persona elige un motivo como De viaje o Lesionadx (`_sincronizarEstado` en `app/lib/eventos/anticipada.dart`), pero la protección depende de que ese estado sea uno de los que congela y, si corresponde, de que un Pivot lo apruebe. El texto del fallback no lo aclara, y cuando la liga no tiene estados que congelen ese aviso no protege nada.

**Propuesta concreta**

- `regla` con estados que congelan: "Si avisas que estarás fuera con un estado que pausa tu equipo (por ejemplo, De viaje o Lesionadx), tu equipo queda como está: los días que no vienes no cuentan para bajar de equipo y el mes en que vuelves tampoco. Algunos estados se activan cuando un Pivot los aprueba."
- Mejor aún, listar los estados que de verdad congelan y aclarar cuáles requieren aprobación, sin comillas angulares.
- `regla` sin estados que congelan: "Los estados de la liga no pausan tu equipo: las ausencias no cambian tu equipo." (No decir "cuentan como faltas").
- `tuyo` sin estado: "Si te vas a ausentar, avísalo en Asistencia anticipada o en Mi perfil, en Avisar que estarás fuera, y elige el motivo que corresponda. Si el estado pausa tu equipo, esos días no cuentan para bajar de equipo; si tu liga no tiene estados que pausen el equipo, avisar no cambia tus requisitos."
- Quitar "tu racha queda como está" si no se implementa el congelamiento de racha.
- Quitar las comillas angulares de `estado_miembro` en `aus.regla`, `aus.tuyo` y `eqT.noAplica`.
- "El mes en que vuelves tampoco": se implementa con `vuelta_en`, pero solo si la vuelta cae dentro del período que se mide. Ajustar el texto si se quiere cubrir el caso de vuelta el día 1.

**Veredicto: CAMBIAR.** Promete que la racha se conserva y no es así; y lo que sugiere para avisar no es lo que protege el equipo.

---

# 2. Tarjetas de la liga que arma la app

## 2.1. `deuda`: Si alguien debe

**Texto actual**

- `regla`: "Quien debe ve una pantalla de pago al abrir la app y no puede usarla hasta pagar o mandar su comprobante." / "A quien debe no se le avisa nada; solo se aplican las clases de gracia de cada equipo." / "Quien debe puede usar la app; al marcar Asistiré ve cuánto debe y el botón para pagar."
- `liga`: "Solo cuenta lo que la app tiene registrado." / "El equipo técnico y las personas exentas nunca se bloquean. Quien ya mandó su comprobante puede seguir usando la app."
- `tuyo`: "Si te queda algo por pagar, al abrir la app verás cuánto debes y tendrás que pagar o mandar tu comprobante para seguir." / "Si te queda algo por pagar, la app no te bloquea ni te avisa al marcar Asistiré." / "Si te queda algo por pagar, al marcar Asistiré verás cuánto debes y el botón para pagar."

**Lectura.** Los tres modos (`asistire`, `bloqueo`, `no`) coinciden con `getMiDeuda`, `marcarAsistenciaUsuario` y la pantalla de bloqueo. El comprobante enviado deja la deuda en `en_revision` o `al_dia`, por lo que puede seguir usando la app (`_estadosCuotaMes`). El equipo técnico y lxs exentxs quedan fuera (`_deudaPersona`); los Pivots sí deben. El texto es claro, neutral y honesto. Las tres opciones del selector dicen lo mismo con otras palabras y también están bien.

**Sugerencia opcional:** "personas exentas" es correcto, pero "lxs exentxs" u otra forma neutral no hace falta; la redacción actual es buena.

**Veredicto: BIEN.** No tocar.

---

## 2.2. `sinCobro`: Meses sin cobro

**Texto actual**

- `regla`: el resultado de `textoPeriodosSinCobro(c)`: "Ninguno por ahora", o los títulos de los períodos vigentes unidos con " · ". Ejemplos de título: "Diciembre", "Diciembre y enero", "Del 19/11 al 15/12".

**Lectura.** Aquí no hay una regla: se ven títulos sueltos. "Ninguno por ahora" no dice qué es lo que no hay. Con "Diciembre" no se sabe si se cobra, cuánto ni a qué equipos. El nombre de la tarjeta ("Meses sin cobro") tampoco incluye los períodos por fechas que la misma función puede devolver. La ayuda de la subsección sí usa frases claras (`PeriodoSinCobro.aviso` y `.detalle`), pero la tarjeta no las aprovecha.

**Propuesta concreta**

- Título de la tarjeta: "Meses y períodos sin cobro".
- `regla` vacía: "No hay meses ni períodos sin cobro por ahora."
- Con períodos: usar `PeriodoSinCobro.aviso` por cada período (por ejemplo, "Diciembre no se cobra: ni la cuota ni las clases sueltas." / "Del 19/11 al 15/12 las clases no se cobran y la cuota mensual no cambia."). Si el período es solo para algunos equipos, agregar "Solo para <equipos>." Si es para toda la liga, no hace falta.
- La línea "·" se puede reemplazar por una línea por período para que se lea mejor.

**Veredicto: CAMBIAR.** Hoy la tarjeta no se entiende; una persona nueva no puede saber qué significa "Diciembre" ni "Ninguno por ahora".

---

## 2.3. `cupon`: Clase gratis de bienvenida

**Texto actual**

- "Las personas nuevas no tienen clase gratis."
- "Cada persona nueva tiene una clase gratis para probar. Si cancela a tiempo, la vuelve a tener." / "... Si cancela, ya no la tiene."

**Lectura.** La regla es correcta en lo general. "A tiempo" no dice cuánto: el sistema devuelve el cupón solo si se cancela con al menos `cuponCancelarMin` minutos de anticipación (60 por defecto, configurable; `api/index.ts:10173`, `app/lib/core/config_liga.dart:127`). Si el cupón se puede volver a tener, ayuda decir el plazo. Que la clase sea solo para "personas nuevas" y no para quien ya tiene cuenta no se aclara; el alta también niega el cupón si el teléfono ya se usó (`api/index.ts:2483`).

**Propuesta concreta**

- "Cada persona nueva tiene una clase gratis para probar. Si cancela hasta <60> minutos antes de la clase, la vuelve a tener." (con el valor que tenga la liga).
- Si `cuponVuelve` es falso: "Cada persona nueva tiene una clase gratis para probar. Si cancela, ya no la tiene." (igual que hoy).
- No hace falta mencionar lo del teléfono; es un detalle interno que se explica en el alta.

**Veredicto: MEJORAR.**

---

## 2.4. `racha`: Racha de asistencia

**Texto actual**

- Activa: "Cada <N> asistencia(s) seguida(s) suman <M> punto(s) extra. Una falta vuelve a empezar la cuenta; un evento cancelado no la corta."
- `liga`: "Cuentan a horario y tarde. Un cambio rige desde que lo guardas; los puntos ya ganados no cambian."
- `tuyo`: "Si vienes a <N> entrenamiento(s) seguido(s), sumas <M> punto(s) extra ese mes."
- Desactivada: "Desactivada: venir seguido no suma puntos extra."

**Lectura.** La regla principal coincide: se suma en cada múltiplo de `cada`; una asistencia marcada como `Ninguno` o un evento real sin marca reinicia la cuenta; los eventos cancelados no la cortan salvo que haya un `Ninguno` explícito (`_reconstruirRachasHistoricas`). Los puntos extra se acreditan al mes del evento, con la versión de la regla de esa fecha (`_rachaPara`). La frase del cambio y la de que los puntos ganados no cambian son correctas.

Dos precisiones:

- "Falta" en una liga deportiva también puede sonar a falta de juego. Mejor "Si faltas a un entrenamiento..." o "Si no vienes a un evento...".
- La racha se cuenta por evento con lista tomada, no solo entrenamientos (el cálculo recorre todos los eventos de `asistencias`). El `tuyo` dice "entrenamientos"; si la liga anota asistencia en partidos u otros eventos, también cuentan. Usar "asistencias" o "eventos" en ambos lados.

**Propuesta concreta**

- `regla`: "Cada <N> asistencias seguidas suman <M> puntos extra. Si faltas a un evento, la cuenta vuelve a cero; un evento cancelado no la corta."
- `tuyo`: "Si vienes a <N> eventos seguidos, sumas <M> puntos extra ese mes." (o "asistencias" si se quiere dejar claro que es cualquier evento con lista).
- Mantener `liga` tal como está.

**Veredicto: MEJORAR.**

---

## 2.5. `tolerancia`: Llegadas tarde

**Texto actual**

- Tolerancia > 0: "Quien llega hasta <N> minutos después de la hora cuenta a horario. Después, al tomar lista se sugiere marcar Tarde."
- Tolerancia 0: "Al tomar lista, cualquier llegada después de la hora se sugiere como Tarde."
- `liga`: "Es una sugerencia: quien toma lista decide."
- `tuyo`: "Si llegas más de <N> minutos tarde, tu asistencia puede quedar como Tarde." / "Si llegas después de la hora, tu asistencia puede quedar como Tarde."

**Lectura.** Con tolerancia mayor que 0, el aviso de la app dice lo mismo: aparece a partir de `hora + tolerancia`, sugiere marcar Tarde y nunca marca solo (`_AvisoTolerancia`, `app/lib/eventos/tomar_asistencia_screen.dart:284-320`). Es coherente.

El caso de 0 no coincide: `_AvisoTolerancia` devuelve un espacio vacío cuando `minutos <= 0`, así que no aparece ninguna sugerencia. El texto promete una sugerencia que la app no muestra. O se muestra el aviso también con 0 (algo razonable: "Ya pasó la hora, sugerimos marcar Tarde"), o se cambia el texto a "Con 0 minutos no hay margen: la app no muestra aviso; quien toma lista decide si marca Tarde."

Además, "cuenta a horario" es una política de la liga que la app no aplica sola: la persona que toma lista puede marcar Tarde de todos modos. Con la línea "Es una sugerencia: quien toma lista decide" queda claro, pero se puede redactar como "La liga da hasta <N> minutos de margen; pasado ese tiempo, la app avisa al tomar lista que se sugiere marcar Tarde." Así no se promete un conteo automático.

**Propuesta concreta**

- Tolerancia > 0: "La liga da hasta <N> minutos de margen. Pasado ese tiempo, la app avisa al tomar lista que se sugiere marcar Tarde. Quien toma lista decide."
- Tolerancia 0: "No hay margen de tolerancia. Al tomar lista, la app avisa que se sugiere marcar Tarde a quien llegue después de la hora." — Solo si se corrige `_AvisoTolerancia` para mostrar el aviso con 0. Si no, "Sin margen de tolerancia; la app no muestra aviso y quien toma lista decide."
- `liga` se mantiene.

**Veredicto: CAMBIAR.**

---

## 2.6. `rectificaciones`: Corregir una asistencia

**Texto actual**

- "Si una asistencia quedó mal tomada, se puede pedir que se corrija. Se revisa en un máximo de <N> días."
- `tuyo`: "Si ves un error en tu asistencia, puedes pedir que se corrija y un Pivot lo revisa."
- Etiqueta del editor: "Días para revisar una corrección".

**Lectura.** `rectificacionDias` es el plazo para **pedir** una corrección: el botón aparece solo si el evento terminó, tiene lista tomada y no pasaron más de N días desde el evento (`BotonRectificacion.aplica`, `app/lib/eventos/rectificacion.dart:28`; el servidor lo valida en `solicitarRectificacionAsistencia`, `api/index.ts:9407-9411`). Ese mismo número se usa como plazo para que un pedido pendiente se descarte si nadie lo revisa (`getMisRectificaciones`, `api/index.ts:9451-9466`). El texto habla solo del plazo de revisión, no del plazo para pedir. La persona que descubre un error a los 10 días puede no saber que ya no puede pedirlo. La etiqueta del editor también confunde las dos cosas.

**Propuesta concreta**

- `regla`: "Si una asistencia quedó mal tomada, puedes pedir que se corrija hasta <N> días después del evento. Un Pivot lo revisa; si nadie lo responde en ese plazo, el pedido se descarta."
- `tuyo`: "Si ves un error en tu asistencia, puedes pedir que se corrija hasta <N> días después del evento. Un Pivot lo revisa."
- Editor: "Días para pedir y revisar una corrección".

**Veredicto: CAMBIAR.**

---

## 2.7. `minimo`: Pocas personas en un evento

**Texto actual**

- Mínimo > 0: "Si una hora antes hay menos de <N> persona(s) confirmada(s), la app sugiere cancelar el evento."
- Mínimo 0: "No se sugiere cancelar un evento por tener pocas personas."
- `liga`: "Es solo una sugerencia para quien organiza; nunca se cancela solo."
- Editor: "Sugerir cancelar con menos de".

**Lectura.** El aviso de "pocas personas" se manda **dos horas antes**, no una: `cronSugerirCancelar` (`api/index.ts:2705-2730`) revisa los eventos de hoy y avisa a los Pivots si faltan 2 horas o menos y hay menos confirmados que el mínimo. El texto dice una hora. Además, el resumen de cada evento a los Pivots usa la preferencia de 1, 2 o 3 horas (`_resumenAdminEvento`); también agrega "Son pocas personas: puedes cancelarlo" cuando corresponde. Lo correcto es hablar de "dos horas antes" (o "en el aviso previo al evento").

El caso de 0 tampoco coincide del todo: la configuración comenta que 0 es "nunca", pero `cronSugerirCancelar` usa `Math.max(1, eventosMinPersonas)`. Con 0, si nadie confirmó, el cron igual sugiere cancelar. La tarjeta dice que no se sugiere. Es un bug de lógica o de texto; conviene decidir: si 0 debe apagar la sugerencia, corregir el `Math.max(1, ...)`; si 0 debe significar "menos de 0 (nunca)" o "menos de 1" en el aviso de dos horas, alinear el texto.

**Propuesta concreta**

- Mínimo > 0: "Dos horas antes del evento, si hay menos de <N> personas confirmadas, la app avisa a los Pivots para que puedan cancelarlo." (El resumen previo a los Pivots, según la preferencia de 1 a 3 horas, también puede decir que son pocas personas.)
- Mínimo 0: "No se avisa por pocas personas." (solo si se corrige el cron; si no, decir lo que de verdad pasa).
- `liga` se mantiene.

**Veredicto: CAMBIAR.**

---

## 2.8. `privacidad`: Puntos de otras personas

**Texto actual**

- `regla`: "Todo el equipo ve los puntos de todas las personas." / "Cada persona solo ve sus propios puntos."
- `liga`: "Los Pivots siempre ven todo."
- `tuyo`: "Ves tus puntos y los de las demás personas." / "Solo ves tus puntos."
- Opciones del selector: "Todo el equipo ve los puntos de todas las personas" / "Cada persona solo ve sus puntos".

**Lectura.** La privacidad de puntos no es por equipo: `rankingVisible` se aplica en toda la liga. En `getEquipo` se ocultan los puntos de las demás personas para quien no es Pivot, y en `getEstadisticasPersona` tampoco se envían los puntos de otra persona (`api/index.ts:14319-14327`, `14421-14422`, `14846`). Decir "todo el equipo" promete una privacidad más acotada de la que hay: cualquier persona de la liga puede ver esos puntos. "Los Pivots siempre ven todo" es correcto para esta regla.

**Propuesta concreta**

- `regla` (visible): "Todas las personas de la liga ven los puntos de las demás." / "Cada persona solo ve sus propios puntos."
- Opción del selector: "Todas las personas de la liga ven los puntos de las demás".
- `liga` y `tuyo` se mantienen.

**Veredicto: MEJORAR.** El texto funciona, pero no dice el alcance real. Por ser un tema de privacidad, conviene la precisión.

---

## 2.9. `personal`: Personal de liga

**Texto actual**

- "El personal de liga suma puntos por asistencia." / "El personal de liga no suma puntos por asistencia."
- "El personal de liga recibe fondos de viaje, aunque su equipo no los reciba." / "El personal de liga recibe fondos de viaje solo si su equipo los recibe."
- "El personal de liga recibe premios de racha y del mes." / "El personal de liga no recibe premios de racha ni del mes."
- `liga`: "Un cambio rige desde el día en que lo guardas: no cambia puntos ya ganados, fondos ya armados ni premios ya dados."

**Lectura.** Coincide con el servidor: los tres interruptores guardan períodos desde hoy (`personalPuntos`, `personalFondos`, `personalPremios`; `api/index.ts:1574-1583`), y se aplican en el cálculo de puntos (`9036-9039`), en fondos de viaje (`3020-3033`) y en las recompensas (`17239`, `17257`). La frase de no retroactividad es correcta. Es consistente y clara.

**Veredicto: BIEN.** No tocar. (Solo el ícono: hoy la tarjeta `personal` usa el ícono de avión porque no tiene caso en `_icono`; no es texto, pero conviene agregarle uno propio.)

---

## 2.10. `tecnico`: Equipo técnico

**Texto actual**

- "La liga tiene equipo técnico: arma los entrenamientos y sigue el progreso de cada persona." / "La liga no usa equipo técnico por ahora."
- `liga`: "¿Se le paga al equipo técnico por dar entrenamientos? No, es voluntario." / "Sí, <monto> por cada entrenamiento dado." / "Sí, el <N> % de lo que se cobra cada mes, repartido por entrenamiento dado."

**Lectura.** Coincide con las herramientas de equipo técnico y con `pago_coaches` (`modo` fijo o porcentaje; el monto y el porcentaje se cargan en la subsección). "Armar los entrenamientos" y "seguir el progreso" describen lo que hace la app. La pregunta y la respuesta se leen bien. Solo depende de que `_cargaPagoTecnico` haya respondido: si falla, la línea no aparece y no se avisa; no es un problema de redacción.

**Veredicto: BIEN.** No tocar.

---

## 2.11. `cuentas`: Cuentas de la liga

**Texto actual**

- "Las cuentas de la liga se llevan en Pivot: ingresos, gastos, saldos y cierre del año."
- "Las cuentas se llevan fuera de Pivot. Las cuotas y los pagos se registran igual."

**Lectura.** Coincide con `finanzasActiva`. Clara y breve. El título "Cuentas de la liga" es bueno.

**Veredicto: BIEN.** No tocar.

---

# 3. Pantalla de Reglas: etiquetas, secciones y filtros

**Sobre "Estás viendo":** en el árbol auditado no existe ese texto en Reglas. Se quitó el 11/12/2026 y el control equivalente es el buscador con el botón de filtros (`CampoBusqueda` + `BotonFiltros`), que abre la hoja de filtros. Si se decide reponerlo, conviene usar el mismo texto y las mismas opciones que en Liga ("Estás viendo" y "Toda la liga" / equipos). Hoy no hay nada que corregir ahí.

## 3.1. Títulos de sección y temas

El otro agente ya agregó temas: cada tarjeta de la liga va en un tema, el tema es una sección de la lista y el filtro ofrece los mismos títulos. Es un avance. Al cierre de esta auditoría los temas son:

- Cuotas y pagos: `cuota`, `clases`, `deuda`, `sinCobro`.
- Descuentos: `cupon`.
- Puntos y recompensas: `puntos`, `racha`, `premios`.
- Asistencia: `tolerancia`, `rectificaciones`, `minimo`.
- Viajes y ausencias: `ausencias`.
- Equipos y cambios de equipo: `equipos`.
- Equipo técnico y personal: `tecnico`, `personal`.
- Cuentas y privacidad: `cuentas`, `privacidad`.
- Otras reglas: sin tarjetas.

Observaciones:

- **"Descuentos"** tiene una sola tarjeta, "Clase gratis de bienvenida", y una clase gratis no es un descuento. O se renombra el tema (por ejemplo, "Clases gratis y descuentos", si va a recibir más reglas), o se mueve esa tarjeta a "Cuotas y pagos", o se espera a tener reglas de descuento de verdad. Hoy el nombre promete algo que el contenido no tiene.
- **"Cuentas y privacidad"** junta dos cosas sin relación. "Puntos de otras personas" es una regla de puntos y privacidad; "Cuentas de la liga" es de Finanzas. Propongo mover `privacidad` a "Puntos y recompensas" y dejar "Cuentas de la liga" con "Equipo técnico y personal" en un tema "Organización de la liga", o en un tema propio de una sola tarjeta si se prefiere. Mejor evitar temas de una sola regla.
- **"Otras reglas"** no se usa hoy. Si no se va a usar como respaldo, no mostrarlo en el filtro.
- **"Equipos y cambios de equipo"** se parece al título de la sección "Cambios de equipo", que es otra cosa (el corte). Si se puede, dejar el tema como "Equipos" y reservar "Cambios de equipo" para el corte, o aclarar en el nombre que es "Requisitos y cambios".
- **"Asistencia"** agrupa tolerancia, correcciones y pocas personas; "Puntos y recompensas" agrupa racha. Es aceptable; la racha también es asistencia, pero se entiende porque da puntos.

## 3.2. Filtro "De quién son las reglas"

Las opciones "Toda la liga" y el nombre de cada equipo se entienden. La etiqueta "De quién son las reglas" también. No propongo cambiarla. Si en algún momento se repone "Estás viendo", conviene no tener las dos cosas a la vez.

## 3.3. Filtro "Estado"

"Todas", "Activas" e "Inactivas" se entienden, y la pastilla de cada tarjeta dice "Activa"/"Desactivada". No tocar. Las reglas sin encender o apagar se muestran siempre; eso no está dicho, pero no hace falta si la pastilla no aparece.

## 3.4. Filtro "Parte de las reglas de <equipo>"

El otro agente ya lo cambió de "Tipo de regla" a "Parte de las reglas de <equipo>" y solo aparece cuando se está viendo un equipo. Está bien. Los rótulos actuales de las opciones son "Pagos", "Puntos y clases" y "Equipamiento". Las secciones de equipo ahora se llaman "COBROS Y PAGOS", "PUNTOS Y ASISTENCIA" y "EQUIPAMIENTO Y CURSOS". **Los rótulos no coinciden.** Propongo que digan igual que las secciones, o al menos que usen las mismas palabras:

- "Pagos", si la sección se queda como "COBROS Y PAGOS", o "Cobros y pagos" en ambos lados.
- "Puntos y asistencia".
- "Equipamiento y cursos".

Si no se quiere que las etiquetas sean tan largas, acortar las secciones al mismo tiempo; lo importante es que el filtro y el título digan lo mismo. El comentario del código ya dice que los rótulos se ajustaron para que dijeran lo mismo que las partes de la lista, pero hoy no lo logran.

## 3.5. Filtro "Sección"

Ahora se llama "Sección" (singular) y ofrece los temas y las secciones especiales. Está bien.

## 3.6. Búsqueda y estados vacíos

- "Buscar en reglas" es claro.
- "Reglas más usadas" es claro. El título de la sección, "REGLAS MÁS USADAS EN <MES>", y el subtítulo "<N> vez/veces" y "Se aplicó a: ..." también se entienden. El conteo viene de los registros del mes anterior; si se quiere, "Usada <N> vez/veces" es más directo que el sustantivo "veces" solo.
- "No hay resultados con esos filtros" sale cuando la búsqueda no encuentra nada, aunque no haya ningún filtro activo (solo el texto de búsqueda). Propongo: "No hay resultados para esa búsqueda." y, si hay filtros activos, "No hay resultados con esos filtros."
- En la búsqueda de un equipo ("Buscar en <equipo>") también sale "No hay resultados con esos filtros", y ahí no hay filtros: solo búsqueda. Debe decir "No hay resultados para esa búsqueda."
- "Buscar en todo" y "Quitar búsqueda" se entienden.

## 3.7. Bloques y acciones de la tarjeta

- "EN LA LIGA", "EN CADA EQUIPO" y "TU CASO" se entienden. "EN CADA EQUIPO" a veces muestra solo las diferencias (precios, clases de gracia) y no todas las reglas de cada equipo; el contenido puede dar a entender que es la lista completa. Propongo "POR EQUIPO" si se mantiene como lista de diferencias. No es urgente.
- El menú de tres puntos: "Opciones de la regla", "Cambiar esta regla", "Esta regla no se puede quitar" y "$titulo es parte de cómo funciona la liga. Se puede cambiar, no quitar." están bien.
- **"Quitar la clase gratis de bienvenida" aparece en el menú de la tarjeta "Clases sueltas"**, no en la de "Clase gratis de bienvenida". Son dos tarjetas distintas; esa opción debería estar en la tarjeta de la clase gratis o en ambas, pero no solo en Clases sueltas.
- **Las confirmaciones de quitar no tienen en cuenta las reglas por equipo.** "Quitar el recargo" dice "no se suma recargo a las cuotas que se paguen tarde" y "Quitar la recompensa por pagar a tiempo" dice "nadie recibe la recompensa". Ambas acciones cambian la regla de la liga; si un equipo tiene su propia versión (`porEquipo`), la conserva. Agregar "de la liga" y aclarar que las reglas propias de cada equipo no cambian.
- El botón "Crea una asistencia anticipada" dentro de TU CASO de Ausencias es claro y lleva al asistente donde se puede elegir el motivo que actualiza el estado; el texto de TU CASO no explica que la protección depende de ese motivo (ver 1.6).

## 3.8. Tarjeta "Cuándo se aplican los cambios"

- Títulos: "Cuándo se aplican los cambios de la liga" / "... de <equipo>" se entienden.
- El resumen cerrado "Automático: se aplica solo el día <N> de cada mes." tiene el problema del modo automático (ver 1.4): el cálculo no espera al día N.
- El resumen "Revisar antes: la lista llega antes del día <N> de cada mes y la revisa un Pivot." no menciona que, si nadie la revisa y el interruptor "Si nadie la revisa, se aplica sola" está encendido, se aplica igual. Debe reflejar ese estado.
- La descripción de la opción "Revisar antes" ("La lista llega antes del corte; un Pivot la aprueba o la deja como está.") también ignora el interruptor. Cambiarla a: "La lista llega antes del corte; un Pivot la aprueba o la deja como está. Si nadie la revisa, se puede aplicar sola o esperar, según el interruptor de abajo."
- El texto de `textoCorteExplicacion` (`categorias_screen.dart`) tiene un párrafo que no corresponde: "Lo ya cobrado o ya dado no cambia. Si cambias la cuota hoy, la de este mes ya se cobró así: el cambio empieza el mes que viene." Esta tarjeta habla de cambios de equipo, no de cuotas. Ese párrafo confunde. Cambiarlo por: "Las asistencias y los puntos que ya contaron no se recalculan."
- El ejemplo del editor (`_ejemploCorte`) dice "si no la revisas, pasa a <equipo> el <fecha>" aunque el interruptor de aprobación automática esté apagado. Debe respetar `autoAprobar`, igual que `textoCorteExplicacion` y `tuCasoCorte`.
- `tuCasoCorte` está bien construido (usa las fechas reales y el modo), pero también usa la palabra "corte" sin explicarla en la tarjeta. En la primera mención, "próximo corte" se puede cambiar por "próxima revisión de equipos".
- El editor tiene "Días para revisar la lista" y "Si nadie la revisa, se aplica sola". Se entienden. La nota que arma `_textoCorte` incluye el ejemplo con la fecha real; corregir lo del ejemplo.

## 3.9. Tarjeta "Reglas más usadas" y la etiqueta de sección

Está bien. Solo hay que tener en cuenta que "Reglas más usadas" se calcula con el mes anterior; si el mes no se indica, el título ya lo indica ("EN <MES>"). No cambiar.

---

# 4. Reglas de equipo

La sección embebida en Reglas tiene ahora estas secciones: REQUISITOS DEL EQUIPO, COBROS Y PAGOS, EQUIPAMIENTO Y CURSOS, PUNTOS Y ASISTENCIA. La pantalla propia del equipo conserva "DE TODA LA LIGA". Los títulos nuevos están mejor que los anteriores ("PUNTOS Y ASISTENCIA" cubre más que "PUNTOS Y CLASES"; "EQUIPAMIENTO Y CURSOS" aclara que incluye el curso). Quedan dos observaciones de etiqueta:

- "COBROS Y PAGOS" usa dos palabras que significan casi lo mismo. Si el resto de la app habla de "Cobros", dejarlo; si los temas de la liga se llaman "Cuotas y pagos", usar el mismo nombre en los dos lugares. Hoy conviven "Cobros", "Pagos", "Cuotas y pagos" y "COBROS Y PAGOS".
- La sección "DE TODA LA LIGA" tiene un texto falso (ver 4.15).

## 4.1. `qué pide`: ¿Qué pide para seguir en X?

**Texto actual:** "Pide <N> clases asistidas al mes o <N> puntos por tareas." (con "y" o "o" según la lógica; "al mes", "por semana", "en los últimos N meses", etc., según `_Regla.texto`).

**Lectura.** La frase de la regla es correcta y usa el mejor formateador del proyecto: respeta la lógica "y"/"o", el período, plural/singular y las unidades. Es el modelo que deberían seguir las tarjetas del servidor. El título es una pregunta clara. TU CASO es específico y muestra cuántas clases y puntos lleva, pero:

- El cálculo de TU CASO (`miCasoEquipo`) toma todos los eventos no cancelados y las externas, sin filtrar por lo que el equipo considera clase (`queCuentaEquipos` ni `tiposCuentan`) ni por si llegar tarde cuenta como clase. El cálculo real de equipos sí filtra. Por eso las frases "de <M> que hubo" y "llevas <N>" pueden no coincidir con el mínimo que se aplica.
- TU CASO muestra el avance del mes en curso; el cálculo de equipos evalúa meses cerrados (con `ventana` en meses, en noviembre se mira octubre). "Este mes vas..." es una proyección, no el resultado que decidirá el próximo cambio. Conviene decir "Cuando cierre el mes vas a llevar..." o "Este mes, que aún no termina...", y que no se lea como el resultado oficial.
- La frase "Vas bien: si sigues así, sigues en X" usa solo el mes en curso; si la persona ya venía en riesgo o falló el mes cerrado anterior, puede adelantar algo que no es cierto.

**Propuesta concreta**

- Dejar `r.texto` como está.
- En TU CASO, hacer que `miCasoEquipo` use la misma regla de "qué cuenta como clase" del equipo y la misma ventana que `recalcular-categorias`; si no se puede, cambiar el texto para no afirmar "de N que hubo" si no es el mismo conteo.
- Aclarar en el texto: "Así vas este mes; el cambio de equipo se decide con los meses cerrados." y no prometer "sigues en X" con un mes abierto.

**Veredicto: BIEN en la regla; MEJORAR en el texto de TU CASO.** (La regla no se toca; hay que alinear los datos del caso o el texto.)

---

## 4.2. `cómo se sube`: ¿Cómo se sube desde Y?

**Texto actual:** "<N> meses seguidos cumpliéndolo." (se forma con `textoSubir`). En la pantalla completa: "Ascenso al equipo: Desde <Y>: <N> meses seguidos cumpliéndolo."

**Lectura.** Es un fragmento que responde a "cómo" sin decir qué hay que cumplir. En la vista embebida la tarjeta anterior dice qué pide; pero el texto se entiende solo a medias y en la búsqueda sale suelto. La expresión "cumpliéndolo" remite a una frase que no está en la misma línea. Tampoco dice a qué equipo se sube (solo "desde <debajo>"). El "N meses seguidos" es correcto: el ascenso se cuenta por meses (una vez por mes calendario), aunque el requisito se mida por semana o año; está bien mantener "meses" aquí.

**Propuesta concreta**

- "Para subir desde <equipo de abajo> a <equipo>, hay que cumplir lo que pide <equipo> durante <N> meses seguidos."
- En la pantalla completa, usar la misma frase.
- O, si se mantiene corta: "Cumplir lo que pide <equipo> durante <N> meses seguidos." (sin "cumpliéndolo").

**Veredicto: MEJORAR.**

---

## 4.3. `cuándo se baja`: ¿Cuándo se baja?

**Texto actual:** "Baja en el siguiente cálculo." / "<plazo> para ponerse al día." (plazo con `textoPlazo(gracia, graciaUnidad)`). En la pantalla completa: "Descenso del equipo: <textoBajar>."

**Lectura.** La respuesta no dice que se baja **si deja de cumplir**. "Cálculo" es jerga interna; la persona no sabe qué cálculo. En el caso con gracia, el título "¿Cuándo se baja?" queda respondido con "3 meses para ponerse al día", sin la condición. TU CASO sí lo dice mejor ("Si cerraras un mes sin cumplir, tendrías..." / "bajarías a Y en el próximo corte"). Conviene que el texto de la tarjeta se parezca a TU CASO, que es claro. También: con tres o más equipos, no siempre se baja al equipo de abajo; el cálculo busca el mejor equipo que todavía cumpla. La pantalla de equipo dice "baja a <nombreDebajo>" de forma fija; si la liga tiene más de dos equipos, puede no ser exacto.

**Propuesta concreta**

- Con gracia: "Si dejas de cumplir lo que pide <equipo>, tienes <plazo> para ponerte al día antes de bajar de equipo."
- Sin gracia: "Si dejas de cumplir lo que pide <equipo>, bajas de equipo en la próxima revisión."
- Si la liga tiene dos equipos: mantener "a <equipo de abajo>" al final. Si tiene tres o más: "bajas al equipo que te corresponda" o "al equipo de abajo que corresponda".
- Reemplazar "cálculo" por "revisión" o "próximo cambio de equipo", y explicar "corte" la primera vez.

**Veredicto: MEJORAR.** (La lógica de la gracia está bien; el texto no dice la condición y usa jerga.)

---

## 4.4. `Cobros`: ¿Cómo se paga en X?

**Texto actual:** `textoCobroEquipo`: "Por mes · mensualidad <monto>", "Por clase · clase <monto>", "Por clase o por mes · ...", "Según su equipamiento", "Sin cobro". El banner de la sección repite "¿Cómo se paga en X?" y el mismo texto; la fila tiene el mismo título y el mismo texto.

**Lectura.** Los primeros dos casos se entienden. "Según su equipamiento" no dice cuál es la regla; el propio `modosCobro` tiene la explicación ("Con equipamiento de la liga, solo por clase. Con equipamiento propio, elige...") y no se usa aquí. "Por clase o por mes · mensualidad $10, clase $5" se entiende. En el banner, la pregunta se repite con la fila de abajo, lo que es redundante, y la descripción de la modalidad se pierde.

**Propuesta concreta**

- Usar una frase en vez de un rótulo: "En <equipo> se paga por mes: la cuota es de <monto>." / "Se paga por clase: <monto> por clase." / "Se puede pagar por mes o por clase." / "Con equipamiento de la liga, solo por clase; con equipamiento propio, por clase o por mes." / "En <equipo> no se paga."
- Cambiar el título del banner a "Pagos de <equipo>" o "Cómo funciona el pago en <equipo>", para no repetir la pregunta de la fila. La fila puede quedar como "¿Cómo se paga en <equipo>?".
- Si se deja "Según su equipamiento", aclarar en la misma línea; si no, no responde la pregunta.

**Veredicto: MEJORAR.** (Los datos que usa son correctos; la forma de mostrarlos deja huecos y repite el título.)

---

## 4.5. `Clases de gracia`: ¿Se puede entrenar sin haber pagado el mes?

**Texto actual:** "No, este equipo no usa clases de gracia." / "No, hay que pagar la cuota antes de marcar Asistiré." / "Sí, <N> clase(s) al mes antes de pagar la cuota." En TU CASO: "Estás en <equipo>: tienes <N> clases al mes en las que puedes entrenar sin haber pagado aún la cuota." y la explicación del banner "Clase de gracia: cada mes tienes <N> entrenamiento(s) en los que no se te pide pagar. Después, pagar la cuota es obligatorio para marcar Asistiré."

**Lectura.** Coincide con `graciaClases` y con el bloqueo de Asistiré cuando se superan las clases de gracia del mes. La palabra "gracia" se explica en la misma tarjeta; "clase" es más coherente con "clases sueltas" que "entrenamiento" en el banner. No hay un problema de fondo. En la búsqueda, el texto "N clases de gracia antes de pagar" se entiende.

**Veredicto: BIEN.** No tocar. Como mejora de consistencia, usar "clases" en el banner (hoy mezcla "clases" y "entrenamientos").

---

## 4.6. `Pago al equipo técnico`: ¿Cuánto recibe el equipo técnico?

**Texto actual:** "Cuánto de lo que paga <equipo> va al equipo técnico, o un monto por entrenamiento." / "Si <equipo> no paga cuota: puede recibir un monto por entrenamiento." En la pantalla propia: "Pago al equipo técnico".

**Lectura.** El título pregunta "cuánto" y el texto no dice un número ni un porcentaje; dice que el monto se configura. Para responder de verdad, habría que cargar el monto/porcentaje que ya se edita en Pago al equipo técnico. Al menos, el título no debería preguntar "cuánto" si no se va a mostrar la cifra. El `tuCaso` es correcto ("No estás en el equipo técnico, así que este pago no te aplica directamente." / "Formas parte del equipo técnico: los entrenamientos de X que des cuentan para este pago.").

**Propuesta concreta**

- Cambiar el título a "¿Cómo se le paga al equipo técnico?" y el texto a "Un monto por entrenamiento o un porcentaje de lo que se cobra cada mes." O, si se decide mostrar la cifra, cargarla y decir "Sí: <monto> por entrenamiento" / "<N> % de lo que se cobra". La tarjeta "Equipo técnico" de la liga sí muestra el dato; conviene que la de equipo también.

**Veredicto: MEJORAR.** (No hay una promesa falsa, pero la pregunta no se responde.)

---

## 4.7. `Fecha límite de pago`: ¿Tiene su propia fecha límite de pago?

**Texto actual:** "Sí, la cuota se paga hasta el día <N>." / "No, usa la de la liga: hasta el día <N>." En la pantalla propia: "Día <N> · solo para este equipo" / "Día <N> · igual que en la liga". TU CASO: "Estás en <equipo>: tu cuota vence el día <N> de cada mes. Después de los <N> días de gracia se suma un recargo." / "No pagas cuota mensual, así que la fecha límite no te aplica."

**Lectura.** Correcto. El día se calcula con `diaFechaLimite` (si no hay fecha, 15). La mención del recargo en TU CASO usa los días de gracia de verdad, a diferencia de la tarjeta de la liga (ver 1.1). La frase "tu cuota vence el día N de cada mes" es clara.

**Veredicto: BIEN.** No tocar.

---

## 4.8. `Recompensa por pagar a tiempo`: ¿Hay premio por pagar a tiempo?

**Texto actual:** "Sí, recibe <premio> (solo en este equipo / igual que en la liga)." / "No, igual que en la liga." / "No, solo en este equipo." En la pantalla propia: "Recibe <premio> · solo para este equipo". TU CASO: "Si pagas tu cuota hasta el día <N>, recibes <premio> al aprobarse el pago."

**Lectura.** La parte de "Sí" está bien. La respuesta "No, igual que en la liga." es rara: "No" responde a "¿hay premio?" y "igual que en la liga" no explica nada. Si el equipo tiene regla propia que apaga el premio, "No, solo en este equipo." tampoco se entiende (parece que la regla es para este equipo, no que no haya premio). Mejor: "No, este equipo no da recompensa." y, si aplica, "(usa la regla de la liga)" o "(tiene su propia regla y no la da)". La tarjeta de la liga tiene el problema del día 15 (ver 1.5), pero la de equipo sí usa `diaFechaLimite`, que cae en 15 si no hay fecha fija, y TU CASO dice "hasta el día <N>". Eso está bien.

**Propuesta concreta**

- "Sí, recibe <premio> (solo en este equipo)" / "Sí, recibe <premio> (igual que en la liga)".
- "No: este equipo no da premio por pagar a tiempo." (y si corresponde, agregar "igual que en la liga" o "tiene su propia regla").
- La pantalla propia: "Sin recompensa · ..." ya dice "Sin recompensa"; está bien.

**Veredicto: MEJORAR.**

---

## 4.9. `Equipamiento propio`: ¿Pide equipamiento propio?

**Texto actual:** "No, se puede usar el de la liga." / "Sí, <equipamiento>." En la pantalla propia: "No pide equipamiento propio" / "Pide propio: <equipamiento>". TU CASO: "Hoy usas equipamiento de la liga, así que no cumples este requisito de <equipo> (<equipamiento>). Si pasas a usar equipamiento propio en Mi perfil, ya lo cumplirías." / "Ya usas tu propio equipamiento (...), así que cumples este requisito..." / "Usas tu propio equipamiento, y <equipo> tampoco exige equipamiento propio." / "Usas equipamiento de la liga y <equipo> te permite entrenar así."

**Lectura.** La regla y los casos generales son correctos. Hay dos matices:

- El cálculo de equipos excluye del requisito a quien tiene un permiso de uso activo de la liga (`inventario_prestamos` con `tipo = 'uso'` y vigente; `recalcular-categorias` usa `conPermisoEquipo`). TU CASO no mira ese permiso: a esa persona le diría "no cumples" aunque el cálculo la trate como que cumple. Si el permiso existe en su perfil, debe mostrar "tienes un permiso de uso vigente, así que este requisito no te baja de equipo" o al menos no afirmar que no cumple.
- El banner de la sección dice "lo que falte se puede pedir prestado a la liga". Para equipamiento que el equipo pide como propio, usar el de la liga normalmente hace bajar de equipo; el préstamo o permiso de uso se pide aparte y puede no aprobarse. La frase puede hacer creer que el préstamo resuelve el requisito. Aclarar: "Si falta algo, se puede pedir un préstamo o un permiso de uso a la liga, según las reglas del Inventario. Si el equipo pide ese equipamiento como propio, usar el de la liga puede hacer bajar de equipo."

**Propuesta concreta**

- Ajustar TU CASO para contemplar el permiso de uso vigente.
- Ajustar el banner de EQUIPAMIENTO Y CURSOS: "X puede pedir equipamiento propio y un curso aprobado. Si falta algo, se puede pedir un préstamo o un permiso de uso a la liga según las reglas del Inventario; un permiso de uso aprobado exime del requisito mientras esté vigente." Y en los pasos, el de "Préstamo" puede decir "Préstamo: según las reglas del Inventario."
- No cambiar las respuestas de la tarjeta.

**Veredicto: BIEN en la regla; MEJORAR en TU CASO y en el banner.** El caso del permiso es un caso real de personas que usan el equipamiento de la liga.

---

## 4.10. `Curso aprobado`: ¿Pide tener un curso aprobado?

**Texto actual:** "Sí, <curso>." / "No." En la pantalla propia: "No pide un curso" / "Pide tener aprobado <curso>". TU CASO: "Ya aprobaste <curso>, así que cumples este requisito..." / "Aún no tienes aprobado <curso>. Cuando se abra una edición, puedes inscribirte desde Calendario, en Cursos." / "<equipo> no exige tener ningún curso aprobado."

**Lectura.** Coincide con `requisitos.cursoId` y el cálculo de equipos (que mira `curso_inscripciones` aprobadas). El texto "Cuando se abra una edición, puedes inscribirte desde Calendario, en Cursos." es útil. No hay promesa que no se cumpla. La respuesta "No." a la pregunta es correcta, aunque "No pide un curso." suena más natural; no es necesario cambiar.

**Veredicto: BIEN.** No tocar.

---

## 4.11. `Préstamo de equipamiento`: ¿Cuándo se puede pedir equipamiento de la liga?

**Texto actual:** "Según las reglas de préstamo del Inventario." En la pantalla propia: "Cuándo puede pedir equipamiento de la liga". TU CASO: "Usas equipamiento propio: si se te rompe algo o le das mantenimiento, puedes solicitar equipamiento de emergencia desde Mi perfil, en Equipamiento." / "Usas equipamiento de la liga para entrenar: puedes revisar o cambiar tu talla en Mi perfil, en Equipamiento."

**Lectura.** La respuesta remite a las reglas del Inventario, que es donde está el detalle. Es correcta. Sería más útil agregar el dónde: "Se pide a la liga según las reglas del Inventario; se ve en Mi perfil, en Equipamiento." Pero no es imprescindible. TU CASO es correcto según el tipo de equipamiento. La fila solo aparece si hay una regla de préstamo activa o si quien edita el equipo la puede crear (`_hayPrestamo`), así que no promete algo que no existe.

**Propuesta opcional:** "Se pide a la liga según las reglas del préstamo; las reglas están en el Inventario." **Veredicto: BIEN.** No hace falta tocar.

---

## 4.12. `Puntos por asistencia`: ¿Venir a entrenar suma puntos?

**Texto actual:** con puntos: "Sí, <N> a tiempo · <M> tarde." o "Sí, <N> a tiempo · tarde no suma."; sin puntos: "No, ..."? En el resumen de la sección: "Asistencia: <N> a tiempo · <M> tarde." Con próximo cambio: "Desde el <fecha>: ...".

**Lectura.** El origen es `textoPuntosVersion` (`categorias_screen.dart:4180`). El contenido numérico coincide con las versiones, y el manejo de `tardeCuenta` aquí es correcto (a diferencia de la tarjeta del servidor, ver 1.3). El problema es la presentación:

- **Falta la unidad "puntos"**: "1 a tiempo" no dice qué es 1. En la tarjeta de la liga sí dice "sumas 1 punto".
- **Decimales con punto**: si el valor es 0.5, se lee "0.5 tarde" en vez de "0,5 puntos". El resto de la app y el texto de la liga usan coma decimal (`num` en el servidor reemplaza el punto por coma). En el editor los prompts ya dicen "puntos"; la tarjeta no.
- "tarde no suma" se entiende, pero conviene completar "llegar tarde no suma puntos".

**Propuesta concreta**

- "A tiempo: 1 punto. Tarde: 0,5 puntos." / "A tiempo: 1 punto. Llegar tarde no suma."
- "Sí: 1 punto si llegas a tiempo; 0,5 puntos si llegas tarde." (con coma decimal y la palabra puntos).
- Si no suma: "No; en este equipo no se suman puntos por asistencia."
- En el banner, igual: "Asistencia: 1 punto a tiempo; 0,5 puntos tarde." y lo del próximo cambio "Desde el <fecha>: ...".
- Corregir `textoPuntosVersion` o el lugar donde se formatea para usar coma decimal.

**Veredicto: MEJORAR.** (El dato es correcto; el formato puede confundir sobre las unidades y el decimal.)

---

## 4.13. `Qué cuenta como clase`: ¿Qué cuenta como clase?

**Texto actual:** `textoQueCuenta`: "Todo suma" o la lista de tipos ("Entrenamiento, Partido abierto, ..."), seguida de " · llegar tarde no suma" cuando `tardeCuentaClase` es falso. Ejemplos: "Todo suma", "Entrenamiento, externa". En la pantalla propia: "Qué eventos suman para los requisitos" cuando todavía no cargó.

**Lectura.** Coincide con `queCuentaEquipos`/`tiposCuentan`/`tardeCuentaClase`. "Todo suma" es claro en el contexto de "qué cuenta como clase": incluye todos los tipos y no excluye los externos. "Externa" se traduce a "con otros equipos", que se entiende. "llegar tarde no suma" es el detalle de esta regla. El `tuCaso` ("Estás en X: este mes llevas N clases de M que hubo (resumen)") tiene el problema ya señalado en 4.1: `miCasoEquipo` no filtra por el tipo de evento y `clasesHubo` cuenta todo; para un equipo que solo cuenta Entrenamientos, "de M que hubo" puede incluir partidos o eventos que no cuentan. Hay que alinear ese conteo o cambiar la frase para no prometer un total que no coincide.

**Veredicto: BIEN en la regla; MEJORAR en el texto/dato de TU CASO.**

---

## 4.14. Banner de la sección de puntos y premios

**Texto actual:** "En <equipo> se suman puntos por venir a entrenar y por hacer tareas." o "... y hay premios por asistir." Pasos:
- "Asistencia: <N> a tiempo · <M> tarde." (o la versión con "tarde no suma").
- "Tareas: cada tarea terminada y aprobada suma los puntos que indica."
- "Premios: por ahora no hay premios por asistencia en este equipo." o la lista de premios con `${nombre}: por ${condicion}, ${premio} (de toda la liga)`.

**Lectura.** El contenido coincide: las tareas suman (si aprobadas), los premios se otorgan por condición y las reglas con `deLaLiga` se marcan. La frase "por venir a entrenar" es un poco más angosta que la racha/regla de puntos por asistencia, que también puede contar partidos u otros eventos; no es grave, pero "por asistir" sería más consistente. El punto pendiente es el formato de "Asistencia" (mismo problema de unidades y decimales de 4.12). "Tareas: cada tarea terminada y aprobada suma los puntos que indica." es correcto.

**Propuesta concreta**

- "En <equipo> se suman puntos por asistir y por hacer tareas." (si se quiere incluir cualquier evento).
- Aplicar el formato con "puntos" y coma decimal del paso "Asistencia".
- El resto se mantiene.

**Veredicto: MEJORAR** (por el formato de puntos, y por "entrenar" vs "asistir").

---

## 4.15. Sección "DE TODA LA LIGA" y filas de la pantalla completa

**Texto actual**

- Banner: "Estas reglas valen para todos los equipos; cada equipo puede cambiar solo sus pagos."
- Pasos:
  - "Cobros, asistencia, puntos, equipamiento y privacidad se cambian en Reglas de la liga."
  - "Fondos de viaje: quienes están en <equipo> participan de los fondos de viaje. Cuando la liga viaja a un torneo, aporta parte del costo según sus reglas."
  - "Cuándo se aplican los cambios de equipo y el historial son para toda la liga."
- Fila "Reglas de la liga": "Cobros, asistencia, puntos, equipamiento y privacidad · cada equipo puede cambiar sus pagos".
- Fila "Cuándo se aplican los cambios": "Cuándo se sube o baja de equipo · cambia para todos los equipos".
- Fila "Historial de cambios": "Últimos 6 meses".

**Lectura.** **"Cada equipo puede cambiar solo sus pagos" es falso.** En la app cada equipo puede tener su propia regla de puntos por asistencia, qué cuenta como clase, requisitos (clases, puntos, equipo propio, curso), y su propia fecha de corte (`_CLAVES_POR_EQUIPO`, `cortePorEquipo`, `queCuentaEquipos`, y el editor de cada equipo). La fila lo repite. Además, el paso "Cuándo se aplican los cambios ... son para toda la liga" tampoco es exacto: hay cortes por equipo, aunque el que se edita desde esa fila sea el global. La lista de "cobros, asistencia, puntos, equipamiento y privacidad" no menciona cuotas, recompensas ni ausencias; como resumen de la pantalla Reglas de la liga queda incompleta. "Últimos 6 meses" coincide con el filtro de 183 días del historial del servidor.

**Propuesta concreta**

- Banner: "Cada equipo puede tener sus propios requisitos, su forma de pago, sus puntos, su equipamiento y su fecha de corte. Lo que no tiene regla propia usa la de la liga."
- Pasos:
  - "Cuotas, asistencia, puntos, equipamiento, recompensas y privacidad se cambian en Reglas de la liga."
  - "Cuándo se aplican los cambios de equipo se puede cambiar para toda la liga; cada equipo puede tener su propia fecha."
- Fila "Reglas de la liga": "Cuotas, asistencia, puntos, equipamiento y privacidad; cada equipo puede tener reglas propias."
- Fila "Cuándo se aplican los cambios": "Cuándo se sube o baja de equipo · para toda la liga o por equipo".
- "Historial de cambios · Últimos 6 meses" se mantiene.

**Veredicto: CAMBIAR.** La frase "solo sus pagos" es la que más engaña: da a entender que los requisitos de equipo son de toda la liga y no se pueden tocar por equipo.

---

## 4.16. Pantalla propia del equipo (fuera de Reglas)

**Texto actual**

- "Así funciona <equipo>. Solo los Pivots pueden cambiarlo."
- "Invita al equipo": "Quien se inscribe con este enlace entra a <equipo> si tiene propio: <lista>; si no, entra a <equipo de abajo> y se le explica por qué."
- Si el equipo es el inicial: "Equipo inicial: quien se une entra aquí."
- "Mantenerse en el equipo: Pide <r.texto>." / "Ascenso al equipo: Desde <equipo de abajo>: <r.textoSubir>." / "Descenso del equipo: <r.textoBajar>."
- "Orden: Puesto <N> de <M> (el de arriba es el más exigente)".
- "Reglas de <equipo>: Cobros, gracia, puntos, equipamiento y cómo se sube o baja".
- Búsqueda: "Buscar en <equipo>" y "No hay resultados con esos filtros".

**Lectura.** "Así funciona..." y "Equipo inicial..." están bien. "Invita al equipo" describe la inscripción con el enlace y coincide con la validación de equipo propio (si no se cumple, la inscripción explica por qué). Las filas de mantenerse/subir/bajar repiten los fragmentos de 4.2 y 4.3; arreglarlos en un solo lugar las mejora a todas. "No hay resultados con esos filtros" es incorrecto en una búsqueda sin filtros (ver 3.6). "Reglas de <equipo>" no incluye recompensas, pero tampoco promete todo.

**Propuesta concreta**

- Mantener "Así funciona..." e "Invita al equipo".
- Aplicar las propuestas de 4.2 y 4.3 a las filas de ascenso y descenso.
- "No hay resultados para tu búsqueda." en la búsqueda del equipo.
- "Reglas de <equipo>: pagos, requisitos, puntos, equipamiento y cómo se sube o baja." (agregar requisitos, que es lo primero que se ve en Reglas; "gracia" es un término que se explica en su tarjeta).
- "Orden: puesto <N> de <M>, el de arriba es el más exigente" se entiende; no tocar.

**Veredicto: BIEN en general; MEJORAR en las filas y en la búsqueda.**

---

## 4.17. Resultados de la búsqueda de Reglas de equipo (`entradasBusqueda`)

**Texto actual (visible como subtítulo de cada resultado)**

- "Pide <r.texto>. clases puntos requisitos mantener"
- "<r.textoSubir>. ascenso subir equipo"
- "<r.textoBajar>. descenso bajar gracia"
- "<textoCobroEquipo> pagos mensualidad clase precio"
- "No usa clases de gracia" / "N clases de gracia antes de pagar"
- "Pago a coaches entrenador entrenamiento"
- "Vence día <N> recargo"
- "Recompensa premio pronto pago"
- "Se puede usar el de la liga" / "<equipamiento>"
- "No pide curso" / "<curso>"
- "Préstamo emergencia inventario"
- "Puntos a tiempo tarde asistencia"
- "Eventos que suman clases tarde"

**Lectura.** Las palabras clave están pegadas al final del texto para que el buscador las encuentre, pero ese mismo campo es el que se muestra en la lista de resultados (`subtitle: Text(e.texto, maxLines: 2)`). El resultado se ve como si la frase terminara en una lista de palabras sueltas. Es feo y además molesta a quien lee. El título de cada resultado es una pregunta clara; el subtítulo debería ser una respuesta corta, igual que en las tarjetas. Algunos subtítulos ni siquiera responden: "Préstamo emergencia inventario", "Pago a coaches entrenador entrenamiento", "Puntos a tiempo tarde asistencia".

**Propuesta concreta**

- Separar en la estructura de la entrada un campo visible (`texto`) y uno de búsqueda (`palabras`), y que el buscador mire los dos. El subtítulo visible debe ser una frase.
- Textos visibles propuestos:
  - Qué pide: "Pide <r.texto>." (ya está bien).
  - Cómo se sube: "Cumplir lo que pide <equipo> durante <N> meses seguidos."
  - Cuándo se baja: "Si deja de cumplir, tiene <plazo> para ponerse al día; si no, baja de equipo."
  - Cómo se paga: usar la misma frase de 4.4.
  - Clases de gracia: "Sí, hasta <N> clases al mes antes de pagar." / "No, hay que pagar la cuota antes de marcar Asistiré." / "No usa clases de gracia."
  - Pago al equipo técnico: "Un monto por entrenamiento o un porcentaje de lo que se cobra." (o la cifra real, si se carga).
  - Fecha límite: "Vence el día <N>." / "Usa la fecha de la liga: día <N>."
  - Recompensa: "Sí, <premio>." / "No hay recompensa."
  - Equipamiento propio: "No, se puede usar el de la liga." / "Sí, <equipamiento>."
  - Curso: "No pide curso." / "Sí, <curso>."
  - Préstamo: "Según las reglas de préstamo del Inventario."
  - Puntos: con el formato con "puntos" y coma decimal de 4.12.
  - Qué cuenta como clase: el resultado de `textoQueCuenta`.

**Veredicto: CAMBIAR.** Los resultados de búsqueda son una parte visible de Reglas y hoy muestran palabras clave pegadas a las frases.

---

# 5. Resumen

## (a) Los cambios más importantes, ordenados por impacto

1. **Equipos y cambios de equipo (`equipos`, servidor):** falta el equipo en "cumplir lo que pide <N> meses seguidos" (frase rota para el equipo inicial); "Nada cambia solo" ignora el interruptor de aprobación automática; el modo automático dice que se aplica el día N y el cálculo lo aplica en cada recálculo. Es la tarjeta que decide cambios de equipo y la que más veces se lee mal.
2. **Ausencias (`ausencias`, servidor):** promete que la racha queda como está y el cálculo de racha no lo hace; "si avisas" ignora que varios estados requieren aprobación; usa comillas angulares y "faltas"; el fallback manda a Asistencia anticipada sin aclarar que solo protege si el motivo elegido actualiza el estado a uno que congela (y si no hay estados que congelen, no protege).
3. **Cuota y pagos (`cuota`, servidor):** el texto del recargo ignora los días de gracia y si el recargo es mensual; "ya pagó" incluye comprobantes pendientes; solo muestra la cuota de la liga y no los modos de cobro por equipo.
4. **Asistencia y puntos (`puntos`, servidor):** no mira `tardeCuenta`: puede prometer puntos por llegar tarde cuando el sistema da 0; "La liga no usa puntos" cuando en realidad es un valor por equipo.
5. **Recompensas (`premios`, servidor):** si no hay fecha de vencimiento fija, esconde una recompensa que sí existe (día 15); no muestra las recompensas propias de cada equipo; puede prometer una clase gratis que no se puede usar; puede quedar una frase vacía.
6. **Pocas personas en un evento (`minimo`, local):** dice "una hora antes" y el aviso real es de dos horas; con el mínimo en 0 el cron igual sugiere cancelar si nadie confirmó.
7. **Clases sueltas (`clases`, servidor):** "Se puede pagar por clase" no es cierto para todos los equipos; el ejemplo fijo de 3 clases choca con el cálculo de N.
8. **Meses sin cobro (`sinCobro`, local):** la tarjeta solo muestra títulos ("Diciembre", "Ninguno por ahora") sin decir qué significan ni a qué equipos aplican.
9. **Corregir una asistencia (`rectificaciones`, local):** "Se revisa en un máximo de N días" confunde el plazo para pedir la corrección con el plazo para que se revise; hay que decir las dos cosas.
10. **Reglas de equipo, sección "DE TODA LA LIGA":** "cada equipo puede cambiar solo sus pagos" es falso; cada equipo puede tener requisitos, puntos, equipamiento y corte propios. También la fila "Reglas de la liga" repite esa frase.
11. **Búsqueda de Reglas de equipo:** los subtítulos de resultados muestran palabras clave pegadas a las frases. Separar el texto visible de las palabras de búsqueda.
12. **Llegadas tarde (`tolerancia`, local):** con 0 minutos la tarjeta promete una sugerencia que la app no muestra; además "cuenta a horario" suena a regla automática cuando es una sugerencia de quien toma lista.

## (b) Lo que está bien y no hay que tocar

- **"Si alguien debe"** (`deuda`): los tres modos, la mención al comprobante, a lxs exentxs y al equipo técnico son correctos y claros. Es la mejor tarjeta de la liga junto con las de personal y cuentas.
- **"Personal de liga"** (`personal`): las tres frases y la de no retroactividad coinciden con los períodos y el cálculo.
- **"Equipo técnico"** (`tecnico`) y **"Cuentas de la liga"** (`cuentas`): cortas, correctas y con el nivel justo de detalle.
- **La forma de redactar de `_Regla.texto`** (la que usa "¿Qué pide para seguir en X?"): maneja "y"/"o", el período (mes, semana, año, varios meses), singular/plural y "clases asistidas"/"puntos por tareas". Es el modelo a seguir para las tarjetas del servidor, sobre todo en las unidades.
- **"¿Se puede entrenar sin haber pagado el mes?"**, **"¿Tiene su propia fecha límite de pago?"**, **"¿Pide tener un curso aprobado?"** y **"¿Pide equipamiento propio?"** (la respuesta de la tarjeta): las preguntas y respuestas son claras y coinciden con la regla.
- **TU CASO de Reglas de equipo** en general: es concreto, usa datos reales y explica cuánto falta; los problemas están en la ventana (mes abierto vs cerrado), el filtro de "qué cuenta como clase" y el permiso de uso, no en la idea.
- **"Reglas más usadas"**: el título, "N veces" y "Se aplicó a:" se entienden; no hace falta cambiarlos.
- **Las etiquetas nuevas** "Parte de las reglas de <equipo>", "Sección" (singular), "Estado", "De quién son las reglas", "Buscar en reglas", "Buscar en todo" y "Quitar búsqueda" están bien o ya se están corrigiendo en el árbol de trabajo.
- **Las secciones nuevas de equipo**: "REQUISITOS DEL EQUIPO", "EQUIPAMIENTO Y CURSOS" y "PUNTOS Y ASISTENCIA" son mejores que los títulos anteriores. Solo falta alinear el filtro "Parte de las reglas" con esos tres nombres.
- **"Así funciona <equipo>. Solo los Pivots pueden cambiarlo."**, **"Equipo inicial: quien se une entra aquí."** y **"Invita al equipo"**: correctos.
- **"Cada pago queda registrado. Puedes verlo en Calendario, en Actividad, Pagos y suscripciones."**: correcto y útil; no cambiar.

## (c) Problemas transversales

1. **"La liga" cuando en realidad es el equipo de quien lee.** Las tarjetas del servidor usan la versión de puntos y el corte del equipo de la persona (`_versionEn` con `yoFila.categoria` y `_corteDeEquipo`), pero el texto dice "la liga". Con valores por equipo, eso puede ser falso. Ejemplos: "La liga no usa puntos por asistencia", "Los cambios de equipo se revisan el día N" y la regla de la cuota mensual. Corregir a "En tu equipo..." o mostrar explícitamente la regla de la liga con sus diferencias.
2. **Unidades y fechas fijas en "mes".** `periodo_unidad`, `ventana_meses`, `gracia_unidad` y `cuotaRecargoModo` son configurables, pero las tarjetas del servidor dicen "al mes", "meses" y "recargo" sin aplicar la unidad ni la repetición. La app tiene `_Regla` y `textoPlazo`, que ya lo resuelven; conviene reusar ese formato en los textos del servidor.
3. **Fechas relativas sin aclarar.** "Sin recargo hasta el <N> de <mes>" y "Tu cuota de <mes>" muestran el próximo vencimiento cuando ya pasó el del mes en curso. No dicen que es el próximo; una persona atrasada puede leerlo como si el mes actual no le importara. Aclarar "próximo vencimiento" y, si hay deuda del mes actual, decirlo (o enlazar a la vista de deuda).
4. **Decimales y unidades de puntos.** `textoPuntosVersion` muestra "0.5" (punto) y "1 a tiempo" sin la palabra "puntos"; el servidor, en la tarjeta de la liga, usa coma decimal y la palabra "punto". Unificar en coma decimal y con unidad en todos lados (tarjeta de liga, tarjeta de equipo, banner y búsqueda).
5. **Jerga técnica en textos para personas.** "Cálculo" y "corte" aparecen en el texto de bajar de equipo y en el de subir; "recalcular" queda en comentarios. "Corte" puede servir si se explica una vez; "cálculo" no se entiende sin el código. Preferir "revisión", "próximo cambio de equipo" o "fecha de cambio".
6. **Comillas angulares.** Los textos del servidor de Ausencias y de Equipos (noAplica cuando el estado congela) usan «». El resto de la app ya las dejó; pasarlos a frases sin comillas o a nombres de estado sin resaltado.
7. **"Faltas" no se define en el cálculo de equipos.** Solo aparece en la tarjeta de Ausencias y en el fallback. El sistema no tiene una métrica de "faltas"; lo que importa son las clases contadas, la asistencia y el tiempo para ponerse al día. Quitar la palabra.
8. **Plurales y singulares.** "su clase de gracia" cuando hay varias; "personas están" está resuelto en la línea de riesgo; revisar el texto de la cuota ("no usó su clase de gracia") y los textos de "clases" para usar "<N> clases de gracia" o "aún no llega a las clases que obligan a pagar". En las tarjetas que use 1/0, usar los helpers existentes.
9. **Oraciones muy largas.** La de "El mínimo se ajusta..." es una sola oración con cuatro condiciones; la de "Ausencias" encadena equipo, racha, faltas, mes de vuelta y recargo; la de "Cuota y pagos, en la liga" mete tres conteos en un solo párrafo. Partir en dos o usar viñetas mejora la lectura y evita que se pierda la condición importante.
10. **Búsqueda distinta de la lista.** En Reglas de equipo, el mismo campo `texto` sirve de respuesta visible y de palabras clave. En la lista de la liga también hay campos que se muestran truncados a dos líneas. Separar "qué se muestra" de "qué se busca" evita frases raras y facilita mantener las dos cosas.
11. **Vocabulario.** Conviven "Cobros", "Pagos" y "Cuotas"; "Equipo" (plantel) y "Equipamiento" (ropa y accesorios); "Premios" y "Recompensas". Conviene un glosario mínimo y usarlo en filtros, títulos y textos. "Pivot" se usa bien; no hay voseo ni flechas en los textos de usuario de estas pantallas (solo en comentarios).
12. **Estados que requieren aprobación.** La tarjeta de Ausencias, la de Equipos y el texto de "Avisar que estarás fuera" deben decir que un estado no está activo hasta que un Pivot lo aprueba, cuando corresponda. Hoy solo se ve en el asistente.

## (d) Etiquetas de filtros y secciones que se proponen

**Hoja de filtros**

| Dónde | Hoy | Propuesta |
|---|---|---|
| Primer grupo | De quién son las reglas | Se mantiene. Opciones: Toda la liga / cada equipo. |
| Segundo grupo | Estado | Se mantiene: Todas, Activas, Inactivas. |
| Cuarto grupo (solo en vista de equipo) | Parte de las reglas de <equipo>: Pagos, Puntos y clases, Equipamiento | Usar los mismos nombres que las secciones: Pagos (o Cobros y pagos), Puntos y asistencia, Equipamiento y cursos. |
| Grupo de secciones | Sección | Se mantiene. |

**Temas de las reglas de la liga**

| Tema propuesto | Tarjetas | Observación |
|---|---|---|
| Cuotas y pagos | cuota, clases, deuda, sinCobro | Bien. |
| Clases gratis y descuentos (o Clases gratis) | cupon | Hoy "Descuentos" contiene solo una clase gratis; o se renombra o se agregan reglas de descuento de verdad. |
| Puntos y recompensas | puntos, racha, premios, privacidad | Agregar privacidad, que es sobre los puntos de otras personas. |
| Asistencia | tolerancia, rectificaciones, minimo | Bien. |
| Viajes y ausencias | ausencias | Bien. |
| Equipos (o Equipos y requisitos) | equipos | Conviene diferenciarlo de la sección "Cambios de equipo" (el corte). |
| Equipo técnico y personal | tecnico, personal | Bien. |
| Organización de la liga (o Cuentas de la liga) | cuentas | Junto con equipo técnico y personal, o en un tema propio; no mezclarlo con privacidad. |
| Otras reglas | vacío | Sacarlo si no se usa como respaldo. |

**Secciones de Reglas de equipo**

| Hoy | Propuesta |
|---|---|
| REQUISITOS DEL EQUIPO | Se mantiene. |
| COBROS Y PAGOS | CUOTAS Y PAGOS (si se usa el nombre del tema) o COBROS Y PAGOS (si se usa el vocabulario de Finanzas), pero uno solo en toda la pantalla. |
| EQUIPAMIENTO Y CURSOS | Se mantiene. |
| PUNTOS Y ASISTENCIA | Se mantiene. |
| DE TODA LA LIGA | Se mantiene el título; hay que corregir el texto (4.15). |

**Otras etiquetas**

- "Avisos" (sección donde está la preferencia "Resumen antes de cada evento"): es una preferencia, no una regla. Si se puede, "Avisos para Pivots" o "Preferencias de aviso". No es prioritario.
- "EN CADA EQUIPO": se puede dejar; si se mantiene como lista de excepciones, "POR EQUIPO" describe mejor.
- "Reglas más usadas", "Se aplicó a", "N veces": se mantienen.
- "Estás viendo": no existe hoy en Reglas (el control es la hoja de filtros). Si se repone, usar las mismas opciones que en Liga.

---

# Anexo: correspondencia con el código y cómo se comprobó

- **Tarjetas de la liga:** `reglasLiga` en `supabase/functions/api/index.ts` (aprox. 5875-6137). El corte se aplica en `recalcular-categorias/index.ts` y en `_cronCorteEquipos` (`api/index.ts:1953-2008`). La aprobación automática se guarda en `equipos_corte.autoAprobar` y se edita en `editarCorteEquipos` (`categorias_screen.dart`).
- **Recargo de cuota con gracia:** `_recargoCuota` (`api/index.ts:2902-2915`). **Estados de pago:** `_estadosCuotaMes` (`17041-17078`). **Recompensa a tiempo:** `_recompensaPago` (`17083-17092`), `_textoRecompensa` (`17095-17104`), `_diaPuntoExtra` (`17298-17301`) y la acreditación al aprobar (`17464-17489`).
- **Puntos:** `_valorMarca` y `_versionesPuntos` (`api/index.ts:9075-9093`); la tarjeta usa `_versionEn` en `6000-6015`.
- **Racha:** `_reconstruirRachasHistoricas` (`12687-12818`), `rachaEfectiva` (`14185-14189`); la tarjeta de racha es local (`reglas_liga_screen.dart:501-511`).
- **Sugerencia por pocas personas:** `cronSugerirCancelar` (`api/index.ts:2705-2730`) y `_resumenAdminEvento` (`15995-16040`). El texto local está en `reglas_liga_screen.dart:538-546`.
- **Rectificaciones:** `solicitarRectificacionAsistencia` (`api/index.ts:9399-9442`), `getMisRectificaciones` (`9451-9466`); la ventana de pedido en `app/lib/eventos/rectificacion.dart:26-29`.
- **Tolerancia:** `_AvisoTolerancia` (`app/lib/eventos/tomar_asistencia_screen.dart:284-320`); el texto local en `reglas_liga_screen.dart:514-527`.
- **Privacidad:** `getEquipo` (`api/index.ts:14319-14327`), `getEstadisticasPersona` (`14421-14422`), consulta de puntos (`14846`); el texto local en `reglas_liga_screen.dart:549-554`.
- **Ausencias:** `estados` en `REGLAS_LIGA_BASE` (`api/index.ts:1363-1372`), tarjeta en `6094-6105`, `miCasoEquipo` en `5844-5873`, `vueltaEn` en `recalcular-categorias`.
- **Reglas de equipo:** `_Regla` (`categorias_screen.dart:106-203`), `_reglasDelEquipo` (`aprox. 2210-2560`), `_tuCaso*` (`1955-2185`), `ReglasDeEquipo.entradasBusqueda` (`3811-3880`), `textoPuntosVersion` (`4180-4187`), `textoQueCuenta` (`4192-4195`), `textoCorteExplicacion` (`4205-4215`), `tuCasoCorte` (`4219`), `_textoCorte` y `_ejemploCorte` (`4268-4282`).
- **Temas y filtros:** `reglas_liga_screen.dart` `_temas` (`190-198`), `_tiposRegla` (`174`), hoja de filtros (`desde 1833`), `_icono` (`aprox. 1009-1026`).

**Qué no se tocó:** ningún archivo de la app, test, migración ni commit. Las propuestas son para que quien implemente decida; las que cambian comportamiento (automático contra día N, racha congelada, mínimo en 0, permiso de uso) requieren decisión de Víctor, no solo cambiar el texto.

---

# Nota de aplicación (17/12/2026)

Se aplicaron las correcciones que son solo texto (opción A de Víctor). No se
cambió ninguna regla de puntos, dinero, horarios ni permisos.

## Aplicado

- **Tarjetas del servidor (`reglasLiga`):** `cuota` (días de gracia antes del
  recargo, recargo mensual, "ya está al día" y pagos en revisión aparte, modos de
  cobro por equipo y próximo vencimiento), `clases` (solo en equipos con pago por
  clase, sin el ejemplo fijo de 3, conteo con coma y unidades), `puntos` (respeta
  `tardeCuenta`, usa la versión del equipo, muestra la próxima versión), `equipos`
  (nombre del equipo en la frase rota, corte coherente con `autoAprobar`, modo
  automático sin prometer el día N, unidades del período y de la gracia, destino
  de bajada cuando hay más de dos equipos, "las asistencias y los puntos que ya
  contaron no se recalculan"), `premios` (título Recompensas, fecha real del
  premio incluido el día 15, recompensas propias de cada equipo, clase gratis
  solo si se puede usar), `ausencias` (sin comillas angulares ni "faltas",
  aclaración de estados que requieren aprobación, fallback claro; se quitó la
  promesa de que la racha se conserva).
- **Tarjetas locales:** `sinCobro` (título y explicación por período con a quién
  aplica), `cupon` (minutos de anticipación para recuperar la clase), `racha`
  (eventos en vez de entrenamientos), `tolerancia` (sin prometer aviso con 0 y
  como sugerencia), `rectificaciones` (plazo para pedir y plazo de revisión),
  `minimo` (dos horas y qué pasa con 0), `privacidad` (alcance de toda la liga).
- **Reglas de equipo:** `_Regla.textoSubir` y `textoBajar` sin "cumpliéndolo" ni
  "cálculo"; frase de pago en vez de rótulo; pago al equipo técnico; recompensa
  cuando no hay; banner de equipamiento y permiso de uso; textos de "De toda la
  liga" ("solo sus pagos" dejó de ser falso); búsqueda con `texto` visible y
  `palabras` separadas; puntos con unidad y coma decimal; textos de corte y del
  ejemplo del editor según `autoAprobar`.
- **Hoja de filtros:** el grupo "Sección" va en dos filas que se deslizan juntas
  de derecha a izquierda, con el borde difuminado. El resto de los grupos se
  mantiene. Prueba de widget nueva en `test/reglas_cards_test.dart`.
- **Otros textos:** se quitó "cálculo" donde era jerga visible, las comillas
  angulares de los textos existentes y el rótulo "EN CADA EQUIPO" pasó a "POR
  EQUIPO". El tema "Descuentos" pasó a "Clases gratis y descuentos".

## Pendiente (requiere decisión o cambio de comportamiento)

- **Modo automático del corte:** el cálculo lo aplica en cada recálculo y no el
  día N. El texto ya lo dice así; falta decidir si el cálculo debe esperar al día
  N.
- **Racha en ausencias:** el cálculo no congela la racha. Se quitó la promesa del
  texto; falta implementar el congelamiento si se quiere volver a prometerlo.
- **Mínimo en 0:** el cron de dos horas usa `Math.max(1, ...)`, así que con 0
  todavía avisa si nadie confirmó. El texto describe eso; falta decidir si 0
  debe apagarlo.
- **Permiso de uso en "Equipamiento propio":** el texto de TU CASO ahora aclara
  que un permiso vigente exime, pero no detecta ni muestra el permiso de la
  persona. Falta leerlo en `miCasoEquipo`/TU CASO.
- **Datos de TU CASO de equipos:** `miCasoEquipo` sigue contando todos los
  eventos y el mes en curso; no filtra por lo que el equipo cuenta como clase ni
  por meses cerrados. El texto se suavizó, pero los números pueden no coincidir.
- **Búsqueda desde `equipo_screen.dart`:** el llamador que no es de Reglas sigue
  buscando solo `e.texto`; conviene sumar `e.palabras` allí (no se tocó ese
  archivo por instrucción).
- **Selector de opciones de filtros:** "Parte de las reglas" mantiene sus
  rótulos (Cobros y pagos, Puntos y asistencia, Requisitos y equipamiento)
  mientras las secciones dicen "Equipamiento y cursos"; falta alinear el nombre.
- **Menú de quitar:** "Quitar la clase gratis de bienvenida" sigue apareciendo en
  la tarjeta "Clases sueltas" y no en la de la clase gratis.
- **Temas sin reagrupar:** "Cuentas y privacidad" y "Otras reglas" quedan como
  estaban; no se movió `privacidad` a "Puntos y recompensas".
