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
| Lo que flota | Barras de arriba y de abajo, pills de la barra y botones flotantes: vidrio translúcido con desenfoque, tinte cálido y un reflejo suave arriba (`PivotExpresivo.gloss`). **Sin línea de luz en el borde.** Más claro y opaco en oscuro desde el 11/12 (las navs no se distinguían). | `PivotExpresivo.vidrio`, `tinte`, `gloss`, `sombra` |
| Barra de abajo | `BarraFlotante` (alto 72): pill de vidrio separado de los bordes; la sección activa muestra ícono lleno y nombre sobre el tono activo, las otras solo el ícono (`ItemPill`). | `core/barra_flotante.dart`, `core/tabs_flotantes.dart` |
| Barra de arriba | `BarraPivot` (mismos parámetros que `AppBar`): **sin banda ni borde de fondo**. Atrás redondo flotante (`BotonAtrasFlotante`), el título en un pill al lado (`TituloFlotante`) y las acciones juntas en otro pill. Solo un desvanecido mínimo bajo la hora cuando el contenido pasa por detrás (`VeloEstado`). Una línea de carga de 2 px pasa a un indicador chico al lado del título. | `core/flotante.dart` |
| Pestañas de una pantalla | `TabsFlotantes`: misma transición que la barra de abajo (la elegida con ícono lleno y nombre, las otras solo ícono). Calendario (Calendario, Novedades, Tareas) y Progreso (Resumen, Evaluar, Contenidos). | `core/tabs_flotantes.dart` |
| Jerarquía de color | **Tres niveles en toda la app** (Victor, 2026-12-11): 1) `PivotExpresivo.activo` (opaco): navs, pestañas, FAB, lo elegido (chips, opciones, filas); 2) `PivotExpresivo.informativa` (= `p.suave`): tarjetas informativas (`BannerAyuda`) y avisos; 3) `p.tarjeta`: todas las demás tarjetas, con `PivotExpresivo.secundaria` para botones no elegidos y filas internas. El rojo de marca lleno solo para el botón principal, el día de hoy y lo elegido de un `GrupoConectado`. Sin bordes rojos ni reflejos blancos de borde. | `tema.dart` |
| Superficies | Sin grises: lo secundario usa `PivotExpresivo.secundaria`. La tarjeta destacada va con `PivotExpresivo.tarjetaDestacada` (como «Estás trabajando»). Las tarjetas de color del Calendario y de los grupos de filas llevan un reflejo vivo que se corre con el scroll (`TarjetaViva`). | `core/tarjeta_viva.dart` |
| Formas | Tarjetas con radio 24 (`PivotRadios.tarjeta`), hojas y diálogos 28, pills, chips, buscadores y cuadritos de ícono totalmente redondos (`PivotRadios.chip`). | |
| Botón flotante | **Sólido** en el tono activo (nada de lo de atrás se ve a través), esquinas de 20 y sombra. | `floatingActionButtonTheme` |
| Ventanas | Como las hojas: vidrio cálido (`PivotExpresivo.hoja`) sobre lo de atrás desenfocado, radio 28. Se abren con `mostrarDialogo` (mismos parámetros que `showDialog`); las ventanas propias envuelven su contenido en `DialogoVidrio`. | `core/dialogo.dart`, `dialogTheme` |
| Grupo conectado | `GrupoConectado` (misma forma de uso que `SegmentedButton`, que ya no se usa): botones juntos con 4 px entre sí, redondos por fuera y con esquinas de 16 (12 compacto) por dentro; lo elegido en rojo de marca con ✓, el resto en la superficie secundaria. | `core/grupo_conectado.dart` |
| Controles de arriba | `PillFlotante` (pill de vidrio, alto 52), `IconoFlotante` (ícono redondo de 46 adentro). Calendario: pestañas y Filtros/Buscar en pills; el calendario en una tarjeta de vidrio que al cerrarse se achica como una pill. Liga: equipo con logo, cantidad y flecha en un pill; lupa y estadio redondos. | `core/flotante.dart` |
| Buscador | Redondo, rojo sutil casi opaco (`PivotExpresivo.buscador`) sobre vidrio desenfocado, 52 de alto: lo de atrás nunca se lee a través del texto. | `CampoBusqueda` |
| Carga | `Esqueleto`: bloques translúcidos y un reflejo que los recorre en diagonal (`Movimiento.brilloEsqueleto`). Nunca la línea roja de carga. | `core/esqueleto.dart` |
| Avance | `OndaAvance`: la onda se desplaza mientras avanza; recta en 0 %, 100 % o con «reducir animaciones». | `core/onda_avance.dart` |
| Transición entre pantallas | `TransicionPivot`: la nueva entra deslizándose, opaca, y tapa a la anterior (que se corre y se oscurece). Nunca dos pantallas fundidas a la vez. Rutas propias: `RutaPivot` (en vez de `PageRouteBuilder`). | `core/espacio_barra.dart` |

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
| Subsección | `SubAjustes.abrir(context, pantalla)` (usa `RutaPivot`) | Para abrir cualquier pantalla interna, con la misma transición. |
| Formulario con teclado | `abrirFormulario` o una subsección | **Nunca** en una hoja de abajo (bottom sheet). |
| Hoja de abajo | `abrirHoja` / `HojaVidrio` | Solo para elegir opciones, sin escribir. |
| Ventana | `mostrarDialogo` | Confirmar o explicar algo corto. |

## 3. Navegación dentro de una pantalla

| Pieza | Componente | Cuándo |
|---|---|---|
| Pestañas | `TabsFlotantes` arriba de una pantalla (Calendario, Progreso); `TabBar` (pills, `tabBarTheme`) dentro de una pantalla, como en Qué llevar. | Cambiar entre vistas del mismo nivel. |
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

- **Todos** los asistentes usan `Asistente` (`core/asistente.dart`), sin marco propio (mockup «Asistente», 11/12/2026): atrás redondo flotante a la izquierda y, al lado, un pill de vidrio con `EncabezadoPasos` («Paso N de M» y un segmento por paso). Arriba no hay `AppBar` ni banda: los pills flotan solos y su sombra no se corta.
- Debajo, el nombre del asistente chico y el título del paso grande (30, w800); `ayuda` para la explicación.
- Los títulos son sustantivos («Pago mensual», «Configuración», «Fecha», «Resumen»), no preguntas.
- Opciones como tarjetas: `OpcionAsistente` (la elegida en `PivotExpresivo.activo`, sin borde; `iconoFinal` cambia la flecha por otro ícono, por ejemplo «ya tiene plan»). Nada de `Border.all`, `Divider` entre filas ni grises (`p.fondo`, `p.borde`): lo secundario en `PivotExpresivo.secundaria`. Campos de texto con el estilo del tema, sin bordes propios.
- Cabecera: `CabeceraAsistente` (la usan `Asistente` y Crear liga; una × en el primer paso). Botones con `EstiloBoton.principal` y `EstiloBoton.secundario(p)` (redondos de 56; el secundario en `PivotExpresivo.secundaria`, sin borde), también en las pantallas de entrada (inicio de sesión, crear cuenta, Mis ligas).
- Un botón principal por paso, abajo, redondo de 56 («Siguiente»). Si el paso es opcional, debajo va «Saltar: lo hago después»: `Asistente(alSaltar: …)`.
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
