# Inventario de estados vacíos y textos tirados

Fecha: 2026-12-17. Solo lectura de código (`app/lib`). Referencias como `archivo:línea`.

Cómo se clasifica cada vacío:
- **(a) texto suelto**: `Text(...)` centrado o con aire, fuera de una tarjeta.
- **(b) card**: `TarjetaCrear` o una tarjeta equivalente (ícono + título + texto).
- **(c) nada**: la sección no se muestra cuando está vacía.

---

## 1. Estados vacíos

### Finanzas
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `tesoreria_screen.dart:2054` | Saldos de personas · «Nadie tiene saldo pendiente.» | (a) texto suelto | No (hay FAB «+» en :2070) |
| `tesoreria_screen.dart:1635` | Movimientos · «No hay resultados con esos filtros» / «No hay movimientos aún registrados» | (a) texto suelto centrado | No |
| `tesoreria_screen.dart:2744` | Fondos de viaje · «Todavía no hay viajes.» | (a) texto suelto | No (hay FAB «+» en :2760) |
| `tesoreria_screen.dart:135` | Selector de persona · «No hay resultados con esa búsqueda» | (a) texto suelto centrado | No |
| `cierres_anteriores_screen.dart:117` | «Todavía no hay cierres de años.» | (a) texto suelto centrado | No |
| `cierre_anual_screen.dart:391` | Cierre · «Nadie tiene saldo pendiente.» | (a) texto suelto (`_texto`) | No |
| `cierre_anual_screen.dart:376` | Cierre · «No se le debe nada al equipo técnico.» | (a) texto suelto (`_texto`) | No |
| `revision_screen.dart:116` | Revisar cuentas · «Todo cuadra / No hay pagos sin registrar…» | (b) card (ícono+texto, sin `TarjetaCrear`) | No |
| `transparencia_screen.dart:236` | «Todavía no hay movimientos.» | (a) texto suelto | No |
| `cobros_programados_screen.dart:220` | «Todavía no hay cobros del banco» | (b) `TarjetaCrear` | Sí («Agregar un cobro del banco») |
| `planes_screen.dart:249` | «Todavía no hay planes de pago» | (b) `TarjetaCrear` | Sí («Crear un plan de pago») |

### Equipo / Comunidad
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `equipo_screen.dart:991` | «No hay resultados con esos filtros» | (a) texto suelto centrado | No |
| `equipo_screen.dart:999-1053` | Desplegable sin nadie («Todavía no hay personal / equipo técnico / Pivots / nadie en X») | (b) card manual (ícono+texto, no `TarjetaCrear`) | No |
| `equipo_screen.dart:1692` | «No hay resultados con esos filtros» (buscador de personas) | (a) texto suelto | No |
| `comunidad_screen.dart:349` | «Todavía no hay grupos ni redes» (Pivot) | (b) `TarjetaCrear` | Sí («Agregar un grupo o red») |
| `comunidad_screen.dart:358` | Idem, no Pivot | (b) `TarjetaCrear` | No (sin botón) |
| `emergencia_screen.dart:218` | «No hay datos de salud» | (b) `TarjetaCrear` | No (la completa la persona) |
| `inventario_screen.dart:412` | «Todavía no hay listas / equipamiento» | (b) `TarjetaCrear` | Sí si Pivot («Crear una lista») |
| `inventario_screen.dart:1015` | Lista vacía · «Todavía no hay nada registrado.» | (a) `ListTile` suelto | No |
| `estadisticas.dart:548` | Año sin datos · «Aún no tienes estadísticas» | (b) `TarjetaCrear` | No (sin botón) |
| `estadisticas.dart:1042` | «No hay clases ni puntos registrados en $anio.» | (a) texto suelto (dentro de bloque) | No |
| `estadisticas.dart:1231` | «No hay datos de equipo para $anio.» | (a) texto suelto | No |
| `desglose_screen.dart:243` | «Todavía no hay puntos por este concepto en…» | (a) texto suelto (dentro de `GrupoAjustes`) | No |
| `roles_screen.dart:132` | Rol · «Nadie todavía» | (a) subtitle de fila | No |
| `persona_screen.dart:73` | «No se encontró a esta persona.» | (a) texto suelto centrado | No |

### Coach / Progreso
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `coach_screen.dart:872` | «Todavía no hay planes» | (b) `TarjetaCrear` | Sí («Armar un plan») |
| `coach_screen.dart:884` | «Los próximos entrenamientos todavía no tienen plan.» | (a) texto suelto | No |
| `coach_screen.dart:1044` | «Todavía no hay habilidades» | (b) `TarjetaCrear` | Sí («Agregar una habilidad») |
| `coach_screen.dart:1221` | «Nadie por evaluar por ahora» | (b) card `ListTile` (ícono+título+sub) | No |
| `coach_screen.dart:1258` | «No hay resultados con esos filtros» | (b) card `ListTile` | No |
| `coach_screen.dart:2689` | «Todavía no hay nadie en el equipo técnico.» | (a) texto suelto centrado | No |
| `coach_screen.dart:2867 / 2886` | «No hay habilidades aún registradas» | (a) texto suelto | No |
| `coach_screen.dart:2936` | «No hay resultados con esos filtros» | (a) texto suelto | No |
| `coach_screen.dart:3677` | «Todavía no hay pruebas» | (b) `TarjetaCrear` | Sí («Crear una prueba») |
| `coach_screen.dart:4031` | «Nadie de tus equipos vino a este evento.» | (a) texto suelto | No |
| `entrenamiento_screen.dart:224` | «Todavía no hay cursos» (admin) | (b) `TarjetaCrear` | Sí («Crear un curso») |
| `entrenamiento_screen.dart:233` | «No hay cursos abiertos ahora» (persona) | (b) card `ListTile` | No |
| `estadisticas_bloque.dart:250` | «Todavía no se cargaron tus datos de este mes.» | (a) texto suelto | No |
| `estadisticas_bloque.dart:320` | «No hay personas para mostrar.» | (a) texto suelto | No |
| `estadisticas_coach.dart:146` | «Todavía no hay entrenamientos con su asistencia.» | (a) texto suelto | No |
| `mi_progreso_hero.dart:133` | «Todavía no hay habilidades en tu liga.» | (a) texto suelto | No |
| `prueba_en_vivo.dart:330` | «No hay personas para esta prueba.» | (a) texto suelto | No |

### Tareas
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `tareas_screen.dart:1235` (`_SinTareas`) | «No hay tareas disponibles» | (b) `TarjetaCrear` | Sí («Crear / Proponer una tarea») |
| `tareas_screen.dart:824` | «No hay sugeridas para ti» | (b) `_VacioVista` (card) | No |
| `tareas_screen.dart:845` | «No hay tareas sin cupos» | (b) `_VacioVista` | No |
| `tareas_screen.dart:869` | «El baúl está vacío» | (b) `_VacioVista` | No |
| `tareas_screen.dart:902` | «No hay tareas recurrentes» | (b) `_VacioVista` | No |
| `tareas_screen.dart:958` | «No hay tareas archivadas» | (b) `_VacioVista` | No |
| `tareas_screen.dart:1027` | «No hay resultados con esos filtros» | (b) `_VacioVista` | Sí («Quitar filtros») |
| `tareas_screen.dart:553` | Filtro · «No hay áreas en esta vista.» | (a) texto suelto (dentro de hoja) | No |
| `tareas_screen.dart:595` | Filtro · «Nadie tiene tareas en esta vista.» | (a) texto suelto | No |
| `tareas_archivadas_screen.dart:214` | «No hay tareas archivadas aún registradas» | (a) texto suelto | No |
| `tareas_archivadas_screen.dart:258` | «No hay resultados con esos filtros» | (a) texto suelto | No |
| `tarea_screen.dart:170` | «Nadie la tomó todavía.» | (a) texto suelto | No |

### Eventos / Calendario
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `timeline_screen.dart:1404` | Calendario vacío · «Está un poco vacío…» | (b) `TarjetaCrear` | Sí si puede («Crear un evento / fiesta») |
| `timeline_screen.dart:1448-1453` | «No hay resultados con esos filtros / tareas / eventos / nada» | (a) texto suelto centrado | Sí (botones «Quitar filtros/búsqueda» debajo) |
| `actividad_screen.dart:335` | Novedades · «No hay eventos en los próximos 7 días.» | (a) texto suelto | No |
| `actividad_screen.dart:339` | Cumpleaños / Fiestas vacías | (c) nada (solo se muestran si hay) | — |
| `encuentro.dart:240` | «Organiza el encuentro» (sin armar) | (b) `TarjetaCrear` | Sí («Organizar») |
| `encuentro.dart:500` | «Inscribe los equipos y arma los partidos.» / «Todavía no hay partidos.» | (a) texto suelto centrado | Sí (botones debajo si gestiona) |
| `encuentro.dart:857` | «Todavía no hay equipos.» | (a) texto suelto | Sí («Agregar equipo» si gestiona) |
| `encuentro.dart:995` | «Todavía no hay otras ligas…» (hoja) | (a) texto suelto | No |
| `encuentro.dart:1150` | «Todavía no hay oficiales.» | (a) texto suelto | Sí («Agregar oficial» si gestiona) |
| `encuentro.dart:1477` | «Todavía no hay ventas.» | (a) texto suelto | No |
| `encuentro.dart:1785` | «No hay invitaciones.» | (a) texto suelto centrado | No |
| `partido.dart:238` | «Abre la postulación» | (b) `TarjetaCrear` | Sí («Abrir la postulación») |
| `tomar_asistencia_screen.dart:173` | «No hay personas aún registradas / filtros» | (a) texto suelto centrado | No |
| `anticipada_screen.dart:695 / 721` | «No hay entrenamientos próximos en el calendario.» | (a) texto suelto | No |
| `detalle_screen.dart:1453` | «Todavía no se tomó asistencia de este evento.» | (a) texto suelto | No |
| `lista_lugares.dart:163` | «No hay resultados con esos filtros» | (a) texto suelto | No |

### Cursos
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `cursos_screen.dart:396` | «No hay cursos abiertos por ahora.» (persona) | (a) texto suelto centrado | No |
| `cursos_screen.dart:740` | «Todavía no hay cursos» (Pivot) | (b) `TarjetaCrear` | Sí («Crear un curso») |

### Liga / Directorio
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `directorio_screen.dart:404` | «No hay ligas aún registradas / filtros» | (a) texto suelto centrado | No |
| `directorio_screen.dart:580` | «Todavía no hay redes en Comunidad» | (b) `TarjetaCrear` | Sí («Crear comunidades») |

### Pivots / Ajustes de la liga
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `recompensas_screen.dart:170` | «No hay recompensas por asistencia» | (b) `TarjetaCrear` | Sí («Agregar recompensa») |
| `periodos_sin_cobro_screen.dart:80-102` | «No hay meses ni periodos sin cobro» | (b) card manual (ícono+texto) | Sí («Agregar») |
| `salud_liga_screen.dart:277 / 285` | Listas · «Todavía no hay» | (b) card `_tarjeta` | Sí («Agregar») |
| `reglas_liga_screen.dart:1178` | «No hay resultados con esos filtros» | (a) texto suelto centrado | No |
| `archivadas_screen.dart:215` | «No hay personas archivadas.» | (a) texto suelto | No |
| `avisos_screen.dart:340` | «Todavía no se envió ningún aviso desde la app.» | (a) texto suelto | No |
| `categorias_screen.dart:976` | Historial · «No hay cambios registrados / filtros» | (a) texto suelto centrado | No |
| `categorias_screen.dart:2255` | «No hay resultados con esos filtros» | (a) texto suelto centrado | No |
| `categorias_screen.dart:3056` | «Hoy no hay personas en $nombre que entren en el cálculo.» | (a) texto suelto | No |
| `categorias_screen.dart:3522` | «Todavía no hay cursos creados.» | (a) texto suelto | No |
| `categorias_screen.dart:4285` | «No hay personas aún registradas / filtros» | (a) texto suelto centrado | No |
| `bandeja_screen.dart:752-758` | Bandeja · «No hay nada pendiente» | (a) ícono + título sueltos (sin card) | No |

### Reservas
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `reserva_screen.dart:333` | «No hay clases disponibles por ahora.» | (a) texto suelto centrado | No |
| `gestionar_reserva.dart:474` | «No hay cupos / entrenamientos disponibles… Vuelve más tarde.» | (a) texto suelto centrado | No |

### Social
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `social_widgets.dart:1691` | «Todavía no hay secciones / Quien organiza no armó la lista.» | (a) texto suelto | Sí (solo «+» si admin, no en texto) |
| `social_widgets.dart:1811` | «Todavía no te anotaste en ninguna sección.» | (a) texto suelto | No |
| `social_widgets.dart:1923` | «Nadie más se anotó todavía.» | (a) texto suelto | No |
| `social_widgets.dart:524` | «Todavía no agregó pistas.» | (a) texto suelto (dentro de card «PISTAS») | No |
| `social_vista.dart:1238` | «No hay preguntas sin responder.» | (a) texto suelto | No |
| `social_piezas.dart:429` | «La lista está vacía por ahora.» | (a) texto suelto (dentro de `TarjetaSocial`) | No |
| `social_piezas.dart:496` | «Todavía no hay premios.» | (a) texto suelto | No |
| `social_piezas.dart:707` | «Todavía no hay mensajes.» | (a) texto suelto | No |
| `social_evento.dart:475` | «Todavía no hay a quién preguntar.» | (a) texto suelto | No |

### Reglamento
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `reglamento_screen.dart:980` | «No hay resultados con esos filtros» | (a) texto suelto centrado | No |
| `reglamento_screen.dart:1670` | «No hay resultados con esos filtros» | (a) texto suelto centrado | No |
| `reglamento_screen.dart:2041` | «Todavía no hay escenarios de este rol…» | (a) texto suelto centrado | No |

### Ajustes / Mi perfil
| Archivo:línea | Pantalla / texto | Cómo | Acción |
|---|---|---|---|
| `pagos_screen.dart:208` | «Todavía no hay pagos registrados.» | (a) texto suelto | No |
| `excepciones_panel.dart:377` | «Todavía no tienes excepciones» | (b) card (título+texto+viñetas, sin ícono) | No (sin botón visible) |
| `excepcion_screen.dart:364` | «Ahora no hay tareas disponibles: crea la tuya.» | (a) texto suelto | No |
| `campos.dart:188 / 254` | «No hay resultados con esos filtros» | (a) texto suelto | No |
| `registrar_pago_screen.dart:383` | «No hay meses por pagar en la lista.» | (a) texto suelto | No |
| `registrar_pago_screen.dart:433` | «No hay clases en las últimas semanas.» | (a) texto suelto | No |
| `inventario_asistentes.dart:901` | «Todavía no hay listas de equipamiento.» | (a) texto suelto | No |

---

## 2. Textos tirados (subtítulos/párrafos fuera de card o BannerAyuda)

| Archivo:línea | Texto resumido |
|---|---|
| `tesoreria_screen.dart:2046` | Saldos de personas: «Préstamos, merch o pagos de más: aparte de la cuota. Al cobrar la cuota se avisa y se elige cómo aplicarlo.» (párrafo introductorio suelto) |
| `tesoreria_screen.dart:2397` | «Entró $X por adelantado / por cuotas de este mes.» (línea suelta bajo la tarjeta) |
| `cierres_anteriores_screen.dart:108` | «Cada año guarda su resumen. Los cerrados se pueden ver y descargar…» (párrafo suelto arriba de la lista) |
| `cierre_anual_screen.dart:352 / 353 / 390 / 407` | Varios `_texto`: «Aquí solo se revisa…», «Los saldos de cada persona no se borran…», «Si las cuentas… son visibles…» (párrafos sueltos en el resumen del cierre) |
| `persona_screen.dart:1476-1482` | «A quién preguntar» (título) + «Quienes gestionan la liga, con lo que puede resolver cada persona…» (subtítulo suelto, no card) |
| `categorias_screen.dart:3056 / 3077` | «Hoy no hay personas en $nombre que entren en el cálculo.» / «Nadie de $debajo lo cumpliría para subir.» |
| `social_widgets.dart:1809 / 1811` | «Confirma tu asistencia para anotarte.» / «Todavía no te anotaste en ninguna sección.» |
| `coach_screen.dart:884` | «Los próximos entrenamientos todavía no tienen plan.» |
| `excepcion_screen.dart:364` | «Ahora no hay tareas disponibles: crea la tuya.» |
| `tareas_screen.dart:860-861` (`_nota`) | Baúl: «Tareas que vencieron sin terminarse… Solo se muestran las de los últimos 3 meses.» (nota suelta sobre la lista) |
| `equipo_screen.dart:1692` | «No hay resultados con esos filtros» sin card (en el buscador de personas). |

---

## 3. Ayudas y títulos debajo de buscadores

| Archivo:línea | Qué es |
|---|---|
| `pivots/buscador_liga.dart:353` | Ayuda al abrir el buscador: «Escribe lo que buscas: "tarde", "precio", "whatsapp", "deudas"…» (texto centrado; es la ayuda canónica del buscador de Ajustes). |
| `pivots/buscador_liga.dart:363` | Resultado vacío: «No hay resultados con esos filtros» (centrado). |
| `equipo_screen.dart` (selector «Estás viendo») | Campo de la barra con lo que se está viendo; no es título debajo, va dentro de la barra. |
| `reglas_liga_screen.dart:1398-1401` | «REGLAS MÁS USADAS EN …»: título de sección que aparece debajo del control/buscador. |
| `reglas_liga_screen.dart:1812` | Filtros en hoja: «De quién son las reglas» (título de filtro). |
| `tareas_archivadas_screen.dart:217` | Los filtros se despliegan «debajo del buscador». |
| `tesoreria_screen.dart:731-736` | «SALDOS DE PERSONAS · N DEBEN»: título debajo del buscador/cuentas de Finanzas. |

Nota: no existe un texto literal «¿De quién es el saldo?» en el código. Los títulos reales que aparecen debajo del buscador en Finanzas son «SALDOS DE PERSONAS» (Tesorería) y, en Reglas, «REGLAS MÁS USADAS…» y el filtro «De quién son las reglas».

---

## Propuesta de estándar

- **`TarjetaCrear` (con acción)** solo cuando el vacío invita a **crear algo nuevo** y quien mira puede crearlo: Cursos, Pruebas, Habilidades, Planes de pago, Cobros del banco, Recompensas, Periodos sin cobro, listas de Inventario, grupos de Comunidad, redes del Directorio, la tarea disponible, el Calendario vacío, Organizar encuentro y Abrir postulación. Si no puede crear, la misma `TarjetaCrear` **sin botón** (patrón ya usado en Comunidad, Inventario, Emergencia, Estadísticas).
- **Texto centrado simple (sin acción)** para lo que **no se puede crear ni corregir** desde ahí: «Todavía no hay cierres de años», «Nadie tiene saldo pendiente» (Saldos y Cierre), «No hay movimientos», «No hay viajes», historial, asistencia, ventas, invitaciones, y **todos los «No hay resultados con esos filtros»**. Regla: si hay filtros/búsqueda activos, el texto va acompañado de un botón «Quitar filtros / Buscar en todo» (como ya hace `timeline_screen.dart:1457-1464`).
- **Card informativa (`BannerAyuda`)** para los **párrafos de explicación** hoy sueltos: el párrafo de Saldos de personas, el intro de Cierres anteriores, los `_texto` del Cierre anual, «A quién preguntar» en la ficha de persona y las notas tipo baúl. Deben llevar `clave` para poder ocultarse, salvo en asistentes (regla de DISENO.md).
- **Buscadores**: estandarizar la ayuda de apertura con el texto «Escribe lo que buscas: …» del `BuscadorLigaScreen` y no dejar títulos sueltos debajo: los títulos de sección (como «SALDOS DE PERSONAS») se mantienen como `tituloSeccion`, y los que hoy flotan debajo del buscador se integran a ese mismo patrón.

Resumen de cantidades (aproximadas, estados vacíos distintos): **~70 vacíos** (≈13 en card con acción, ≈9 en card sin acción, el resto texto suelto; ~6 secciones que no muestran nada), **~11 textos tirados** y **4-5 ayudas/títulos debajo de buscadores**.
