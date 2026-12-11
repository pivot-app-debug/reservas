# Tarea para DeepSeek (11/12/2026, preparada por Claude)

Lee primero `AGENTS.md` completo y la sección de arriba de `MANIFEST.md` («Pulir nuevo diseño, tanda 1»). Sigue AGENTS.md al pie de la letra (español neutro, colores solo en `core/tema.dart`, `dart format -l 160` solo en lo que cambies, `flutter analyze` sin problemas nuevos, `flutter test` en verde, MANIFEST y CHANGELOG, commit en español y push). Trabaja en dos commits: uno por la parte A y otro por la parte B.

## Parte A: código (notas «Pulir nuevo diseño» del doc)

1. **Bordes duros arriba.** En varias pantallas la barra de arriba tiene un fondo liso con borde recto y el contenido no pasa por debajo de los botones flotantes ni del buscador. Ejemplo: Progreso > Reglamento (`reglamento/`). Busca en `app/lib` todo `Scaffold` que use `BarraPivot` (o `appBar:`) y no tenga `extendBodyBehindAppBar: true`. En cada uno:
   - agrega `extendBodyBehindAppBar: true`;
   - suma `altoBarra(context)` (de `core/vidrio.dart`) al padding de arriba del primer scroll o del cuerpo, para que el contenido arranque debajo de la barra pero se deslice por detrás.

   Copia el patrón de `ajustes/componentes.dart` (`SubAjustes.abrir`), que ya funciona así. Ningún `Container` o `ColoredBox` de fondo detrás de la barra.
2. **Fondo negro debajo de la nav de abajo.** En secciones como Salud y seguros (Mi perfil) se dibuja un fondo negro detrás de la barra de abajo, en vez de dejar ver el contenido. Busca:
   - `bottomNavigationBar:` o `persistentFooterButtons` con fondo;
   - `Scaffold` sin `extendBody: true` dentro del shell (`inicio_shell.dart`);
   - `SafeArea(bottom: true)` que recorte.

   El contenido debe pasar por debajo de la barra, con un espacio final de `96 + MediaQuery.paddingOf(context).bottom`, como en `entrenamiento_screen._paraTodxs`. Revisa todas las subsecciones de Mi perfil y de Liga.
3. **Reglas** (`pivots/reglas_liga_screen.dart` y las subsecciones de reglas en `pivots/`):
   - Quita «Sugerencias» entera: la sección, el botón y la acción del servidor si solo la usa eso. Victor lo pidió: «es confuso y no funciona bien».
   - En «Pagar a tiempo» y en **cada** subsección de Reglas, los párrafos explicativos sueltos debajo de cada bloque pasan a **una** tarjeta informativa desplegable arriba de la subsección: `BannerAyuda` con `clave` única por subsección, `titulo` en pregunta («¿Cómo funciona pagar a tiempo?»), `texto` corto y `pasos` con íconos que lo expliquen mejor. No borres ninguna información: muévela y reescríbela más clara.
4. **Óvalos a círculos.** El tema ya tiene `iconButtonTheme` circular, y `BarraPivot` hace redonda la pill de una sola acción si es `IconButton`, `IconoFlotante` o un widget que implementa `AccionRedonda` (en `core/flotante.dart`). Busca otros íconos que se vean ovalados:
   - `StadiumBorder` o `BorderRadius` en botones que solo tienen ícono;
   - pills de `BarraPivot` con una sola acción que sea un widget propio. A ese widget agrégale `implements AccionRedonda`, como `LupaSeccion` en `pivots/buscador_liga.dart`.
5. **Buscadores con dos X.** `CampoBusqueda` y `CampoBusquedaBarra` tienen `onCerrar`: con texto la X borra; vacío, la X cierra. Busca todos los buscadores que tengan además su propio botón de cerrar al lado (como tenía Liga). Quita ese botón y pasa su acción a `onCerrar`. Liga (`equipo_screen._cerrarBusqueda`) es el ejemplo.

## Parte A2: Qué llevar (nota nueva de Victor, 11/12)

6. En una fiesta, en **Qué llevar** (`eventos/social/`, `abrirSubseccionSocial(cabeceraEnBarra:)`, con las pestañas `TabsFlotantes` en la barra), justo a la derecha del botón «Falta» de la barra de arriba aparece una barrita que no hace nada: probablemente es la barra de desplazamiento (`Scrollbar` o la barra por defecto de un `ListView` o `SingleChildScrollView` horizontal) o un resto de pill vacío. Encuentra qué la dibuja y quítala, sin tocar las pestañas ni el botón «Falta». Si es una barra de desplazamiento, usa `ScrollConfiguration.of(context).copyWith(scrollbars: false)` solo en ese lugar. Prueba con el arnés o con una captura que ya no está.

**No toques** estos archivos, que Claude está cambiando en paralelo: `core/flotante.dart`, `core/barra_flotante.dart`, `core/tabs_flotantes.dart`, `core/tema.dart`, `inicio_shell.dart`, `tareas/tareas_screen.dart`, `coach/coach_screen.dart`, `equipo/habilidades_screen.dart`. Si un punto tuyo los necesita, anótalo como «Falta» y sigue. Haz `git pull --rebase` antes de cada commit.

## Parte B: QA bloque 2 (seguir donde quedaste)

Continúa el bloque 2 de `QA_V1.md` en la liga de prueba `liga-prueba-qa` (id `0a000000-0000-4000-8000-0000000000aa`). Nunca toques la liga real Quindes Volcánicos y todo insert manual va con `liga_id` explícito. Lo que falta:

- Con QA Pivot, crear una fiesta, una tarea, un curso y un préstamo de Inventario.
- Asistiré y No asistiré con QA Mes y QA Clase, y que QA Pivot lo vea.
- Suscripción a clase y a mes: precio mostrado contra cobrado, clase de gracia, saldo a favor.
- Cancelar con motivo y asistencia anticipada.
- Temporada de descanso.
- Permisos cruzados: que QA Clase no pueda hacer nada de Pivots y que QA Personal no vea lo que no le toca.

Anota todo en `QA_RESULTADOS.md` como bloque 2, con los bugs numerados. **No arregles bugs de dinero**: anótalos con pasos para reproducir y Claude los arregla.

## Al terminar

- En el doc «Pivot — QA por sección» (id `12Exhxe8_ZH3MvM60IQtEI2kONrWcaVppOMSR8DiQnWo`), en las notas «Pulir nuevo diseño», borra las que quedaron hechas. Ya están hechas por Claude, así que bórralas también:
  - nav inferior roja;
  - navs y buscadores más grandes;
  - Contenidos (máscara y nav con pills);
  - Ajustes de liga en el desplegable y líneas divisorias;
  - una sola X en Liga;
  - quitar «¿Qué hay en Liga?»;
  - Liga en dos pestañas;
  - Yo / La liga en Resumen;
  - la pregunta de la tarjeta vacía de Personal de liga, ya respondida a Victor.
- Lo que quede a medias, como «Falta (fecha, DeepSeek): …».
- Borra este archivo (`TAREA_DEEPSEEK.md`) en tu último commit.
