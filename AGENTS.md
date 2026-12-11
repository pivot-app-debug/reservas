# AGENTS.md: cómo trabajar en Pivot

Guía para cualquier agente de código: DeepSeek, Kilo, Antigravity, Claude Code u otro. Léela completa antes de tocar nada. Si algo de aquí choca con lo que dice Victor en el momento, vale lo que dice Victor; si choca con otro archivo de reglas, vale este y avísalo.

Escrita el 11/12/2026, a partir de lo que salió bien y mal en las rondas anteriores.

---

## 1. Qué es Pivot

- App para ligas deportivas (roller derby primero, pero sirve para cualquier deporte). Una liga tiene equipos (por ejemplo Quindes y Mirlxs), personas, Pivots (quienes administran), equipo técnico y personal de liga.
- Dueño y único usuario que da instrucciones: **Victor**. Usa la app de verdad con su liga: cada cambio lo prueba en su teléfono.
- App: Flutter en `app/` (Android y web). Servidor: una sola Edge Function de Supabase en `supabase/functions/api/index.ts` (cada acción es un `case` del `switch` al final). Cálculo mensual de equipos: `supabase/functions/recalcular-categorias/index.ts`.
- Proyecto Supabase: `uusbnreitoobqssizbfq`. Repositorio: `pivot-app-debug/reservas` (rama `main`).
- La web vieja (`index.html`, `js/`, `css/`, `vieja/`) está congelada: no se toca.

## 2. Antes de empezar (siempre, en este orden)

1. `git pull --rebase origin main`.
2. Lee `MANIFEST.md` (las primeras secciones son las rondas más recientes: ahí está cómo es la app hoy), `DISENO.md` (el mapa de estilos) y lo más reciente de `CHANGELOG.md`.
3. Lee **todas** las notas que te toca trabajar antes de hacer la primera. Varias notas suelen hablar de la misma pantalla y se contradicen o se completan: la más reciente manda.
4. Para cada nota, escribe una línea con lo que entendiste (ver sección 4). Si la nota pide un rediseño o algo grande, o si tienes una duda real, **pregunta antes de construir** (sección 7).

## 3. Cómo escribe Victor y cómo leerlo

Victor escribe rápido, desde el teléfono, con errores de tipeo y frases largas. No lo tomes literal: busca la intención.

- **«como en X»** es la instrucción más importante. Cuando dice «como en Tu feedback», «como en Liga», «como en Cursos cuando no hay cursos», «como en Reglamento debajo del buscador», abre esa pantalla en el código y **copia ese patrón exacto** (mismo componente, misma posición, mismo comportamiento). No inventes una versión parecida.
- **«¿se entiende?», «¿me explico?», «¿tiene sentido?»** no son preguntas retóricas: si algo no está claro, ese es el momento de preguntar.
- **«quita X»** quita solo X. **«cambia X»** no es «borra X».
- **«no entiendo X»** (por ejemplo «me dice 107 pero no sé a qué se refiere») pide **explicar** X en la pantalla (poner nombre, unidad o texto), **no borrarlo**.
- **«hagámoslo»**, **«ok, hazlo»** debajo de una propuesta es aprobación de esa propuesta, tal como estaba escrita.
- **«ya te dije varias veces»** significa que una versión anterior lo hizo mal. Antes de tocarlo, busca en `CHANGELOG.md` y en el doc qué se hizo y por qué no le sirvió.
- Si una nota pide varias cosas en un solo párrafo, sepáralas en una lista y cumple **todas**. Lo que más se le reclama a los agentes es dejar cosas a medias.

### Glosario: lo que dice Victor y qué es en el código

| Victor dice | Es | Dónde |
|---|---|---|
| desplegable, acordeón, tab desplegable | `SeccionDesplegable` (con `grupo` e `id`: una abierta a la vez) | `core/desplegable.dart` |
| tarjeta informativa, card informativa desplegable | `BannerAyuda` (siempre con `clave`, para poder ocultarla) | `core/banner_ayuda.dart` |
| card como en Cursos cuando no hay nada, estado vacío | `TarjetaCrear` | `core/encabezado_seccion.dart` |
| botón crear con borde rojo, como Crear prueba | `BotonCrear(rojo: true)` | `core/encabezado_seccion.dart` |
| buscador | `CampoBusqueda` / `CampoBusquedaBarra` (alto 52) | `core/campo_busqueda.dart` |
| subsección | `SubAjustes.abrir(context, pantalla)` | `ajustes/componentes.dart` |
| bottom sheet, hoja de abajo | `abrirHoja` / `HojaVidrio`. **Solo para elegir opciones, nunca con teclado.** | `core/hoja_vidrio.dart` |
| formulario, ventana para escribir | `abrirFormulario` o una subsección | `ajustes/componentes.dart` |
| glossy, vidrio, transparencia | `Vidrio` | `core/vidrio.dart` |
| fade en los bordes de lo que se desliza | `BordesDifuminados(sangria: 16)` | `core/tema.dart` |
| texto que se mueve si es largo | `TextoDeslizante` | `eventos/widgets_comunes.dart` |
| skeleton, que cargue | `Esqueleto` | `core/esqueleto.dart` |
| fixed, que quede fijo, que se stackee | `SliverPersistentHeader(pinned: true)` en un `CustomScrollView`; para que se suelte al terminar su grupo, `SliverMainAxisGroup` | ver `coach_screen._contenidos` |
| animación, fade, que no corte de golpe | `Movimiento` (`fundido`, `plegable`, `AnimatedSize`, `Plegable`) | `core/movimiento.dart` |
| filas como en Mi perfil | `GrupoAjustes` + `FilaAjuste` | `ajustes/componentes.dart` |
| título chico en mayúsculas | `EncabezadoSeccion` / `PivotEstilos.tituloSeccion` | `core/encabezado_seccion.dart` |
| pills de Progreso | `_PillsProgreso` / `_BarraPills` | `coach/entrenamiento_screen.dart` |
| Estás viendo | el campo de la barra en Liga (`equipo_screen._buscador`) y Reglas (`reglas_liga_screen._controlEnBarra`) | |
| nav superior / inferior | `AppBar` con `Vidrio` / `NavigationBar` de `inicio_shell.dart` | |
| Pivot(s) | quien administra la liga. **Nunca** «admin» ni «administradorxs» en textos. | |
| equipo (Quindes, Mirlxs) | `tier` / `categoria` en el código | `config_tiers` |

## 4. Cómo trabajar cada nota

Para cada nota, en este orden:

1. **Clasifícala:** bug, ajuste chico, función nueva, rediseño o pregunta.
2. **Escribe en una línea qué entendiste** y qué pantalla o patrón vas a copiar. Si es rediseño o función nueva, mándale eso a Victor y espera su OK antes de construir. No vale construir una interpretación y después revertirla (pasó con el estilo iOS de las barras y con Estás viendo en Contenidos: dos rondas perdidas).
3. **Busca cómo está hoy:** el código, no solo el MANIFEST. El MANIFEST puede decir «hecho» y no estarlo.
4. **Hazla completa:** todos los puntos de la nota. Si una parte no se puede, déjala escrita como «Falta: …» y explica por qué.
5. **Verifica contra la nota, punto por punto** (sección 6).

## 5. Reglas que no se rompen

### Textos

- Español neutro, sin voseo (nada de «podés», «tenés», «tocá», «fijate»). Sin suponer femenino: lenguaje neutro con x (todxs, lxs). «Liga», nunca «club».
- Sin «» ni comillas angulares, sin flechas (→, ›) en textos nuevos: «Ajustes de la liga, en Pagos».
- Revisa la ortografía: «Restablecer», no «Reestablecer».
- La app habla de sí misma como «Pivot».

### Diseño

- Colores **solo** en `core/tema.dart` vía `context.pivot`. Nunca `Color(0x…)` ni `Colors.black`/`Colors.white` en otro archivo (`Colors.transparent` sí).
- Radios con `PivotRadios`, duraciones con `Movimiento`. Sigue `DISENO.md`; si falta una pieza, agrégala ahí primero.
- Toda aparición o desaparición se anima (fundido o deslizamiento). Nunca un corte brusco.
- Nada que se escriba con teclado en una hoja de abajo.

### Datos y servidor

- **Nunca borres una función, un número o una sección que Victor no pidió borrar.** Si algo confunde, explícalo en la pantalla. (Pasó: se borró Por rol y los números de Estadísticas.)
- Lo que importa a la persona (avance, preferencias que deben durar) va en el servidor, no en `SharedPreferences`: el teléfono se cambia y se pierde.
- Datos sensibles nunca en caché. La información de emergencia solo la ven Pivots.
- Reglas o cambios que tocan puntos o dinero **nunca cambian lo anterior**: rigen desde el día en que se guardan (patrón: periodos `{desde, hasta}` con `_enPeriodos` y `_alternarPeriodo`, o versiones con `desde`).
- Dinero: nada se borra, se anula con motivo. Antes de cambiar algo que cambie cobros o cuentas existentes, pregunta.
- Migraciones solo aditivas (`add column if not exists`), aplicadas con `apply_migration` y con copia en `supabase/migrations/AAAAMMDDhhmmss_nombre.sql`. Toda tabla nueva necesita `liga_id`, la política `liga_aislada` y el `grant … to liga_api` (ver MANIFEST).
- `index.ts` es enorme: edítalo con reemplazos exactos y chicos, nunca reescribiéndolo entero ni con scripts que cambien la codificación.

### Archivos

- Todo en **UTF-8**. Si ves `Ã¡`, `Â«` o parecidos, rompiste la codificación (pasó: 401 líneas con tildes rotas en Liga, Reglas y Tareas). Revisa con `git diff` que las tildes sigan bien antes de cada commit.

## 6. Antes de decir que algo está hecho

Checklist para cada nota:

- [ ] Cumple **cada** punto de la nota (relee la nota y tacha uno por uno).
- [ ] Si la nota decía «como en X», se ve y se comporta igual que X.
- [ ] No borré nada que no se pidiera borrar.
- [ ] Textos: neutro, sin voseo, sin «» ni flechas, sin faltas.
- [ ] Sin colores sueltos y con animación al aparecer o desaparecer.
- [ ] Para comportamiento con scroll (fijos, apilados, acomodar la vista): escribí un test de widget que mueve el scroll y comprueba las posiciones, o expliqué cómo lo probé. «Compila» no es «funciona».

Y por cada tanda:

```
cd app
dart format -l 160 <solo los archivos que cambiaste>
flutter analyze            # 0 problemas nuevos
flutter test               # todo en verde
```

Si tocaste el servidor, comprueba que `index.ts` siga compilando.

Después:

1. Actualiza **MANIFEST.md**: sección nueva arriba con la fecha y cómo es ahora, con nombres de archivos y funciones.
2. Actualiza **CHANGELOG.md**: lo más reciente arriba, en lenguaje de Victor.
3. Haz el commit en español, con un título corto y una lista de lo que cambió, y luego `git push`. Si falla, haz `git pull --rebase` y empuja de nuevo.
4. Espera el CI verde: Desplegar Edge Functions, App Web y App Android.
5. Actualiza el doc «Pivot — QA por sección»:
   - Borra solo las notas que quedaron completas.
   - Debajo de las que quedan a medias, escribe «Falta (fecha, agente): …» con qué falta y por qué.
   - Las dudas van en la pestaña Preguntas.
   - En Pendientes, anota qué revisar en el teléfono.

## 7. Cuándo preguntar y cómo

Pregunta **antes** de construir si:

- es un rediseño o una función nueva grande;
- toca dinero, permisos, datos que se borran o textos legales;
- contradice algo que ya se decidió (búscalo en MANIFEST y CHANGELOG);
- la nota se puede leer de dos formas que dan resultados distintos.

Cómo preguntar: en la pestaña Preguntas, numerado, con **2 o 3 opciones concretas** (A, B, C), cuál recomiendas y por qué, en pocas líneas. Mientras tanto, sigue con lo demás. Nunca dejes todo parado por una duda.

## 8. Errores que ya pasaron (no repetirlos)

| Qué pasó | Qué hacer en cambio |
|---|---|
| Victor no entendía un «107» y se borró el bloque de números. | Ponerle nombre y unidad («Puntos en el año», «107 pts»). |
| «Por rol: si no hay nada, no mostrarlo; si hay, como Tu feedback» → se borró entera. | Mostrarla solo cuando hay datos, con el estilo de Tu feedback. |
| «Ver historial de logros como en Tu feedback» → se puso un botón suelto debajo. | Mirar Tu feedback: el botón va **dentro** de la tarjeta, al abrirla. |
| «Marcar habilidades: mejor poner los grupos directamente» → quedó el botón. | Hacer lo que pidió, no la versión más fácil. |
| El MANIFEST decía «hecho» en cosas que no estaban en el código. | Verificar en el código antes de escribir «hecho». |
| No se actualizó CHANGELOG en dos días de cambios. | Actualizarlo en cada tanda. |
| Tildes rotas en 4 archivos. | UTF-8 siempre; revisar el diff. |
| Fijos que «no se fijaban» después de varios intentos. | Probar el scroll con un test; entender slivers (sección 3). |
| El avance del reglamento quedó solo en el teléfono y los «recordatorios» no eran notificaciones. | Lo que debe durar va al servidor; si se pide recordatorio, es una notificación. |
| Se armaron estilos enteros (iOS, glossy en todo) que después hubo que revertir. | Confirmar la idea con Victor antes de cambiar toda la app. |

## 9. Cómo responderle a Victor al terminar

Corto, en español neutro y sin jerga técnica:

1. Qué quedó hecho, por nota.
2. Qué quedó a medias y por qué.
3. Preguntas numeradas con opciones.
4. Qué revisar en el teléfono.

Nada de pegar código ni listas de archivos.
