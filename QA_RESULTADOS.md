# Resultados del QA de Pivot 1.0

Lo escribe DeepSeek siguiendo `QA_V1.md` (sección 6). Claude anota debajo de cada bug en qué versión quedó arreglado.

## Bloques

- Bloque 0, revisiones automáticas (10/12, b05b069): flutter analyze sin errores ni warnings; flutter test 86 de 86; voseo sin casos; 2 colores sueltos transparentes (core/intro.dart, eventos/widgets_comunes.dart), aceptables.

## Bugs

QA-001 · Bloquea · Liga › Personal de liga · Pivot y cuenta nueva · b05b069
Pasos: 1. Registrarse con el enlace de Personal de liga, o 2. desde la ficha de alguien, pasarlo a Personal de liga.
Esperado: queda como Personal de liga.  Pasó: el servidor guarda tier_modo = fijo y la base solo acepta auto, quinde o mirlxs, así que se rechaza (lo encontró Claude al crear la liga de prueba).

## Preguntas
