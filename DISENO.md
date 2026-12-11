# Mapa de estilos de Pivot

Creado por Victor el 05/12/2026. Es la regla para toda pantalla nueva o cambiada.

Si algo no está aquí, se agrega aquí antes de inventarlo en una pantalla.

La base visual es **Liga y Mi perfil**: títulos chicos en mayúsculas, bloques con filas y pocas decoraciones.

Cada pieza vive en un solo lugar. Cambiarla ahí la cambia en toda la app. El import único es `package:coach/core/diseno.dart`.

## 0. Estilo expresivo con vidrio (desde el 10/12/2026)

Decidido por Victor con los mockups del lienzo «Pivot — estilo nuevo (mockups)». Base Material 3 Expressive, con lo flotante en vidrio como en iOS: que no se sienta ni Android ni iOS.

| Qué | Regla | Dónde |
|---|---|---|
| Letra | Be Vietnam Pro (se queda). | `tema.dart` |
| Íconos | Material Symbols Rounded, última versión (`Symbols.<nombre>_rounded`), en contorno y peso 500. El relleno (`fill: 1`) solo para lo activo o elegido. Nunca `Icons.*`. | paquete `material_symbols_icons`, `iconTheme` |
| Fondo | Color de la página con dos brillos rojos muy suaves que se mueven despacio, se corren al hacer scroll y se reacomodan al cambiar de sección. Lo pone `FondoPivot` en cada pantalla (desde `TransicionConBarra`): el `Scaffold` es transparente. Una ruta propia con `PageRouteBuilder` envuelve su página en `FondoPivot`. | `core/fondo_pivot.dart`, `PivotExpresivo.brilloFondo` |
| Lo que flota | Barras de arriba y de abajo, pills de la barra y botones flotantes: vidrio oscuro translúcido con desenfoque y un tinte cálido muy suave. **Sin línea de luz en el borde.** | `PivotExpresivo.vidrio`, `tinte`, `sombra` |
| Barra de abajo | `BarraFlotante`: pill de vidrio separado de los bordes; la sección activa muestra ícono lleno y nombre sobre rojo sutil, las otras solo el ícono. | `core/barra_flotante.dart` |
| Barra de arriba | En reposo transparente (se ve el fondo); cuando el contenido pasa por detrás, vidrio. | `core/vidrio.dart` |
| Jerarquía | Por tono: lo activo en rojo sutil (`PivotExpresivo.activo`). Sin bordes rojos ni reflejos blancos (Victor los descartó). | |
| Superficies | Sin grises: lo secundario usa `PivotExpresivo.secundaria` (rojizo oscuro translúcido). La tarjeta destacada va con `PivotExpresivo.tarjetaDestacada` (como «Estás trabajando»). | |
| Formas | Tarjetas con radio 24 (`PivotRadios.tarjeta`), hojas y diálogos 28, pills, chips, buscadores y cuadritos de ícono totalmente redondos (`PivotRadios.chip`). | |
| Botón flotante | Rojo sutil (no rojo lleno), esquinas de 20. | `floatingActionButtonTheme` |
| Pestañas | Pills: la elegida en rojo sutil. | `tabBarTheme` |
| Grupo conectado | `GrupoConectado` (misma forma de uso que `SegmentedButton`, que ya no se usa): botones juntos con 4 px entre sí, redondos por fuera y con esquinas de 16 (12 compacto) por dentro; lo elegido en rojo de marca con ✓, el resto en la superficie secundaria. | `core/grupo_conectado.dart` |
| Controles de arriba | `PillFlotante` (pill de vidrio), `IconoFlotante` (ícono redondo adentro) y `VeloArriba` (desvanece el contenido arriba, en vez de una franja). Calendario: mes y grupo de íconos en pills, el calendario en una tarjeta de vidrio. Liga: equipo con logo, cantidad y flecha en un pill; lupa y estadio (Ajustes de la liga) redondos. Progreso: las pestañas en un pill. | `core/flotante.dart` |
| Buscador | Redondo, rojo sutil, 52 de alto. | `CampoBusqueda` |

## 1. Fichas base (tokens)

| Qué | Dónde | Regla |
|---|---|---|
| Colores | `core/tema.dart` (`PivotPaleta`, `context.pivot`) | Nunca un color suelto en otro archivo. |
| Bordes y radios | `PivotRadios` (`tarjeta`, `grande`, `chip`, `boton`) | Nunca `BorderRadius.circular(12)` con número. |
| Fuente | `fuente()` en `tema.dart` (Be Vietnam Pro) | |
| Estilos de texto compartidos | `PivotEstilos` (`tituloSeccion`) | Si un estilo se repite en dos pantallas, va aquí. |

## 2. Estructura de una pantalla

| Pieza | Componente | Cuándo |
|---|---|---|
| Título de sección | `TituloSeccion` (alias de `EncabezadoSeccion`) | Encima de cada bloque. Texto chico en mayúsculas, sin ícono, fuera de la tarjeta. Puede llevar un número a la derecha. |
| Sección desplegable | `SeccionDesplegable` (`core/desplegable.dart`) | Igual a los equipos de Liga. Para agrupar contenidos que no hace falta ver todos juntos (Habilidades, Pruebas, Cursos). Con `grupo` e `id`, siempre hay una abierta y al abrir otra se cierra la anterior. Regla: dentro de un desplegable, la explicación no es otro desplegable sino el botón (i) del título (`info`), que abre `mostrarInfo`. |
| Pregunta plegable | `PreguntaPlegable` (`liga/perfil_liga.dart`) | Pregunta con la respuesta elegida debajo; al tocarla se abren las opciones. Al responder se cierra y abre la siguiente. Perfil de la liga y asistente de crear liga (textos en futuro). |
| Guardar cambios | `BotonGuardarCambios` + `ProtegerCambios` (`core/cambios_sin_guardar.dart`) | En pantallas que se guardan con botón: «Guardar» aparece abajo solo con cambios, y al volver atrás pregunta «Hay cambios sin guardar». Ya en Perfil de la liga; el resto se pasa en el QA. |
| Bloque de filas | `GrupoAjustes` + `FilaAjuste` | Listas de opciones o de datos que se tocan (como en Mi perfil). Filas separadas por línea fina. |
| Buscador | `CampoBusqueda` / `CampoBusquedaBarra` (`core/campo_busqueda.dart`) | Todos los buscadores de la app: 52 de alto, esquinas de tarjeta, lupa a la izquierda y × para borrar. `suave` cuando va sobre una tarjeta del mismo color; `CampoBusquedaBarra` para el `title` de un `AppBar`. |
| Tarjeta | `Card` (usa `cardTheme`) o `Material(color: p.tarjeta, borderRadius: PivotRadios.tarjeta)` | Contenido propio, como un resumen o un formulario corto. Sin sombra. |
| Tarjeta resumen que abre algo | Número o título grande, detalle gris, etiquetas de texto y un enlace en rojo al final | Para los contenidos de Progreso (Habilidades, Pruebas). |
| Vacío | `TarjetaCrear` | Cuando no hay nada: invita a crear el primero. |
| Explicación plegable | `BannerAyuda` (con `clave` para recordar si se cerró) | Para explicar qué es algo («¿Qué es un curso?»). |
| Subsección | `SubAjustes.abrir(context, pantalla)` | Para abrir cualquier pantalla interna, con la misma transición. |
| Formulario con teclado | `abrirFormulario` o una subsección | **Nunca** en una hoja de abajo (bottom sheet). |
| Hoja de abajo | `showModalBottomSheet` | Solo para elegir opciones, sin escribir. |

## 3. Navegación dentro de una pantalla

| Pieza | Componente | Cuándo |
|---|---|---|
| Pestañas | `TabBar` (estilo en `tabBarTheme`: línea roja bajo la etiqueta, sin divisor) | Cambiar entre vistas del mismo nivel, como en Progreso (Resumen, Evaluar, Contenidos) o en Qué llevar. No se le ponen estilos propios. |
| Selector | `SegmentedButton` (estilo en `segmentedButtonTheme`) | Elegir un valor dentro de un formulario (Días o Semanas, Porcentaje o Monto fijo). **No** para cambiar de vista. |
| Filtros | `ChoiceChip` o `FilterChip` (estilo en `chipTheme`) | Filtrar una lista. |
| Carrusel | Lista horizontal dentro de `BordesDifuminados(sangria: 16)` | Llega al borde de la pantalla y difumina solo donde hay más. |

## 4. Movimiento (`core/movimiento.dart`)

| Qué | Usar |
|---|---|
| Duraciones | `Movimiento.corto` (200 ms), `Movimiento.medio` (240 ms), `Movimiento.largo` (300 ms). No se escribe `Duration(milliseconds: …)` para animaciones. |
| Curvas | `Movimiento.curva` (entrada) y `Movimiento.curvaSalida`. |
| Cambiar contenido en el lugar | `AnimatedSwitcher(transitionBuilder: Movimiento.fundido)` |
| Abrir o cerrar un bloque | `AnimatedSize` o `AnimatedSwitcher(transitionBuilder: Movimiento.plegable)` |
| Pestañas o grupos del mismo nivel | `PageTransitionSwitcher(transitionBuilder: Movimiento.cambioVista)` |
| Pasos de un asistente | `PageTransitionSwitcher(transitionBuilder: Movimiento.pasoAsistente)`. Sale uno y después entra el otro, sin encimarse. |

Nunca un corte brusco: todo cambio visible se anima.

## 5. Asistentes (crear liga, crear evento, crear fiesta, cursos)

- Arriba va `EncabezadoPasos` («Paso N de M» con una barra), en `core/asistente.dart`. Para un asistente nuevo se usa `Asistente`, que ya lo trae.
- Los títulos son sustantivos («Pago mensual», «Configuración»), no preguntas largas.
- Un botón principal por paso, abajo («Siguiente»). Si el paso es opcional, debajo va «Saltar: lo hago después».
- Entre pasos se usa `Movimiento.pasoAsistente`.
- Los textos explican sin flechas («Ajustes de la liga, en Pagos»).

## 6. Botones

- **Principal:** `FilledButton`, uno por vista.
- **Secundario:** `OutlinedButton` o `TextButton`.
- **Peligro:** se confirma con un diálogo antes de actuar.

Las formas y tamaños están en el tema: 48 de alto, letra de 14,5 en negrita. No se les da forma ni alto propios.

## 7. Íconos

- **Sí:** donde el ícono dice algo, como un estado, una acción (lápiz, borrar, compartir) o las filas de `FilaAjuste`.
- **No:** decoración al lado de cada título o de cada fila de una lista de datos.
- **Nada de cuadritos con ícono** en tarjetas nuevas.

## 8. Textos

- Español neutro, sin voseo y sin suponer femenino; se usa x (todxs).
- Neutros en deporte: las palabras de roller derby van solo donde la función es de derby.
- La app habla de sí misma como «Pivot», no como «la app».

## 9. Cómo cambiar un estilo en toda la app

| Para cambiar… | Se toca… |
|---|---|
| Pestañas | `tabBarTheme` en `tema.dart` |
| Selectores | `segmentedButtonTheme` |
| Chips | `chipTheme` |
| Tarjetas | `cardTheme` y `PivotRadios.tarjeta` |
| Títulos de sección | `PivotEstilos.tituloSeccion` |
| Buscadores | `CampoBusqueda` en `core/campo_busqueda.dart` |
| Animaciones | `Movimiento` |
| Transición entre pantallas | `pageTransitionsTheme` y `SubAjustes.abrir` |
| Asistentes | `Movimiento.pasoAsistente` y el encabezado de pasos |
