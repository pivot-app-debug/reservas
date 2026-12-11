# Resultados del QA de Pivot 1.0

Lo escribe DeepSeek siguiendo `QA_V1.md` (sección 6). Claude anota debajo de cada bug en qué versión quedó arreglado.

## Bloques

- Bloque 0, revisiones automáticas (10/12, b05b069): flutter analyze sin errores ni warnings; flutter test 86 de 86; voseo sin casos; 2 colores sueltos transparentes (core/intro.dart, eventos/widgets_comunes.dart), aceptables.

## Bugs

QA-001 · Bloquea · Liga › Personal de liga · Pivot y cuenta nueva · b05b069
Pasos: 1. Registrarse con el enlace de Personal de liga, o 2. desde la ficha de alguien, pasarlo a Personal de liga.
Esperado: queda como Personal de liga.  Pasó: el servidor guarda tier_modo = fijo y la base solo acepta auto, quinde o mirlxs, así que se rechaza (lo encontró Claude al crear la liga de prueba).

QA-002 · Texto o diseño · Varias pantallas (rutas y avisos) · Todos los roles · e8ba6bf
Pasos: buscar en el código los textos visibles que usan flecha › (o comillas angulares).
Esperado: los textos visibles no llevan flechas ni comillas angulares (AGENTS.md, sección 5).  Pasó: 25 textos visibles usan ›. No hay comillas angulares en textos visibles, solo en comentarios.
Lista completa, por archivo y línea:

- `app/lib/pivots/buscador_liga.dart` líneas 30, 32, 33, 34, 38, 42, 46, 50, 58, 94, 99, 105, 154, 167, 171 y 199. Son las rutas del índice del buscador de la liga: «Liga › Equipos», «Liga › Equipos › Pivots», «Liga › Equipos › Equipo técnico», «Ajustes › Pivots y permisos», «Ajustes › Equipos › De toda la liga», «Liga › Comunidad», «Liga › Equipos › Sin actividad», «Ajustes › Datos de la liga», «Ajustes › Reglas», «Ajustes › Equipos › cada equipo», «Ajustes › Equipos», «Finanzas › Cobros», «Mi perfil › Salud y emergencia», «Mi perfil › Privacidad», «Mi perfil › Cuenta y acceso» y «Liga › Equipos › $e» (equipo variable).
- `app/lib/pivots/categorias_screen.dart` líneas 1307, 1313 y 1315: «Calendario › Cursos» y «Mi perfil › Equipamiento».
- `app/lib/push/avisos_obligatorios.dart` líneas 131, 145, 149 y 151: instrucciones de navegador, «Compartir › Agregar a inicio», «Chrome › Configuración › Configuración de sitios › Notificaciones», «Ajustes del iPhone › Notificaciones › Pivot» y «Safari › Configuración › Sitios web › Notificaciones».
- `app/lib/sesion/sesion.dart` línea 310: «Mi perfil › Cuenta y acceso».
- `app/lib/eventos/social/social_widgets.dart` línea 1557: «Mi perfil › Salud y emergencia › Restricciones alimentarias».

No son textos visibles y quedan fuera del reporte: `app/lib/coach/coach_screen.dart:896`, que usa « › » como separador interno de categorías, y `app/lib/reglamento/reglamento_datos.dart:137`, que reemplaza «» en el texto del reglamento.

## Preguntas
