import 'package:flutter/material.dart';

import 'flotante.dart';
import 'movimiento.dart';
import 'tema.dart';

/// Una pestaña de [TabsFlotantes].
class TabFlotante {
  const TabFlotante({required this.icono, required this.texto, this.iconoActivo, this.etiqueta, this.insignia, this.clave, this.iconoWidget});

  /// Ícono propio (por ejemplo el logo de un equipo).
  final Widget? iconoWidget;
  final IconData icono;

  /// Ícono de la elegida (por defecto el mismo, lleno).
  final IconData? iconoActivo;
  final String texto;

  /// Lo que se lee en la elegida, si no es [texto] (por ejemplo el mes en
  /// el Calendario).
  final Widget? etiqueta;

  /// Punto o número sobre el ícono.
  final Widget Function(Widget icono)? insignia;
  final Key? clave;
}

/// Pestañas flotantes (Victor, 2026-12-11): la misma transición que la barra
/// de abajo. La elegida es una pill en rojo sutil con su ícono lleno y su
/// nombre; las demás, solo el ícono. Calendario (Calendario, Novedades,
/// Tareas) y Progreso (Resumen, Evaluar, Contenidos).
class TabsFlotantes extends StatelessWidget {
  const TabsFlotantes({super.key, required this.tabs, required this.indice, required this.alElegir, this.alTocarElegida, this.ancho = false});
  final List<TabFlotante> tabs;
  final int indice;
  final ValueChanged<int> alElegir;

  /// Tocar la que ya está elegida (por ejemplo, abrir el calendario del mes).
  final VoidCallback? alTocarElegida;

  /// Ocupa todo el ancho y reparte el espacio (Progreso).
  final bool ancho;

  @override
  Widget build(BuildContext context) => PillFlotante(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: LayoutBuilder(
      builder: (context, c) {
        Widget item(int i) {
          final t = tabs[i];
          final elegida = i == indice;
          final pill = ItemPill(
            key: t.clave,
            icono: t.icono,
            iconoActivo: t.iconoActivo,
            iconoWidget: t.iconoWidget,
            texto: t.texto,
            etiqueta: t.etiqueta,
            insignia: t.insignia,
            activo: elegida,
            alto: PillFlotante.altoBase - 6,
            alTocar: elegida ? alTocarElegida : () => alElegir(i),
          );
          // La elegida puede encogerse hasta el ancho de la fila (su nombre se
          // achica, nunca se corta) para que el ícono de la pestaña de al lado
          // no quede debajo de los filtros en Liga (Victor, 2026-12-12).
          return ancho && elegida && c.hasBoundedWidth
              ? ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: c.maxWidth),
                  child: pill,
                )
              : pill;
        }

        final fila = Row(
          mainAxisSize: ancho ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: ancho ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
          children: [for (var i = 0; i < tabs.length; i++) item(i)],
        );
        // Sin ancho fijo (Calendario) no hay nada que repartir: la fila se
        // achica entera desde afuera, como siempre.
        if (!ancho || !c.hasBoundedWidth) return fila;
        // Con ancho: si la fila entra, se reparte como siempre; si no, se
        // desliza a los lados para ver la otra pestaña sin recortar nombres
        // ni taparla con los botones de al lado (Victor, 2026-12-12). El
        // gesto de deslizar de la sección sigue en el cuerpo de la pantalla.
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: fila,
          ),
        );
      },
    ),
  );
}

/// Ítem de una barra flotante (abajo o pestañas): ícono lleno y nombre en una
/// pill en rojo sutil cuando está activo; solo el ícono si no. El cambio se
/// anima (ancho, color y nombre).
class ItemPill extends StatelessWidget {
  const ItemPill({
    super.key,
    required this.icono,
    required this.texto,
    required this.activo,
    required this.alTocar,
    this.iconoActivo,
    this.etiqueta,
    this.insignia,
    this.alto = 48,
    this.iconoWidget,
    this.fondoActivo,
    this.colorActivo,
    this.colorInactivo,
  });

  /// Colores propios (la barra de abajo, que es roja).
  final Color? fondoActivo, colorActivo, colorInactivo;
  final IconData icono;
  final IconData? iconoActivo;

  /// Ícono propio (la barra de abajo recibe widgets de `NavigationDestination`).
  final Widget? iconoWidget;
  final String texto;
  final Widget? etiqueta;
  final Widget Function(Widget icono)? insignia;
  final bool activo;
  final VoidCallback? alTocar;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final color = activo ? (colorActivo ?? PivotExpresivo.sobreActivo(p)) : (colorInactivo ?? p.textoSecundario);
    final fondo = fondoActivo ?? PivotExpresivo.activo(p);
    Widget ic = IconTheme.merge(
      data: IconThemeData(color: color, fill: activo ? 1 : 0, size: 24),
      child: iconoWidget ?? Icon(activo ? (iconoActivo ?? icono) : icono),
    );
    if (insignia != null) ic = insignia!(ic);
    final contenido = AnimatedContainer(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      height: alto,
      padding: EdgeInsets.symmetric(horizontal: activo ? 14 : 10),
      decoration: BoxDecoration(color: activo ? fondo : fondo.withValues(alpha: 0), borderRadius: BorderRadius.circular(alto / 2)),
      child: AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        child: LayoutBuilder(
          builder: (context, c) {
            final nombre = DefaultTextStyle.merge(
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: color),
              maxLines: 1,
              child: etiqueta ?? Text(texto),
            );
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ic,
                if (activo) ...[
                  const SizedBox(width: 8),
                  // Con un ancho máximo (la fila de pestañas puede achicar la
                  // elegida para que entre la de al lado), el nombre se achica
                  // entero en vez de cortarse o de tapar lo que sigue
                  // (Victor, 2026-12-12).
                  if (c.hasBoundedWidth)
                    Flexible(
                      child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: nombre),
                    )
                  else
                    nombre,
                ],
              ],
            );
          },
        ),
      ),
    );
    return Semantics(
      selected: activo,
      button: true,
      label: texto,
      excludeSemantics: true,
      child: Tooltip(
        message: texto,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(borderRadius: BorderRadius.circular(alto / 2), onTap: alTocar, child: contenido),
        ),
      ),
    );
  }
}
