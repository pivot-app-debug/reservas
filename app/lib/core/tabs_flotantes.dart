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
class TabsFlotantes extends StatefulWidget {
  const TabsFlotantes({super.key, required this.tabs, required this.indice, required this.alElegir, this.alTocarElegida, this.ancho = false});
  final List<TabFlotante> tabs;
  final int indice;
  final ValueChanged<int> alElegir;

  /// Tocar la que ya está elegida (por ejemplo, abrir el calendario del mes).
  final VoidCallback? alTocarElegida;

  /// Ocupa todo el ancho y reparte el espacio (Progreso).
  final bool ancho;

  @override
  State<TabsFlotantes> createState() => _TabsFlotantesState();
}

class _TabsFlotantesState extends State<TabsFlotantes> {
  final _claveZona = GlobalKey();
  final _claveFila = GlobalKey();

  /// Si la fila de Liga no entra y se desliza a los lados, el arrastre sirve
  /// para recorrerla, no para cambiar de pestaña (Victor, 2026-12-15).
  bool _desborda = false;

  /// Última pestaña que marcó el dedo en este arrastre (Victor, 2026-12-15).
  int? _ultimaBarra;

  /// La fila se mide después de armarse; recién ahí se sabe si desborda
  /// (Victor, 2026-12-15).
  void _medirDesborde(double ancho) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final caja = _claveFila.currentContext?.findRenderObject();
      if (caja is! RenderBox || !caja.hasSize) return;
      final desborda = caja.size.width > ancho + 0.5;
      if (desborda != _desborda) setState(() => _desborda = desborda);
    });
  }

  /// Elige la pestaña que está debajo del dedo, como la barra de abajo
  /// (Victor, 2026-12-15).
  void _seguirBarra(double x) {
    final caja = _claveZona.currentContext?.findRenderObject();
    if (caja is! RenderBox || !caja.hasSize || caja.size.width <= 0) return;
    final i = (x / (caja.size.width / widget.tabs.length)).floor().clamp(0, widget.tabs.length - 1);
    if (i == _ultimaBarra) return;
    _ultimaBarra = i;
    if (i != widget.indice) widget.alElegir(i);
  }

  @override
  Widget build(BuildContext context) {
    final puedeArrastrar = widget.tabs.length > 1 && (!widget.ancho || !_desborda);
    final pildora = PillFlotante(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: LayoutBuilder(
        builder: (context, c) {
          Widget item(int i) {
            final t = widget.tabs[i];
            final elegida = i == widget.indice;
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
              alTocar: elegida ? widget.alTocarElegida : () => widget.alElegir(i),
            );
            // La elegida puede encogerse hasta el ancho de la fila (su nombre se
            // achica, nunca se corta) para que el ícono de la pestaña de al lado
            // no quede debajo de los filtros en Liga (Victor, 2026-12-12).
            // Se envuelve SIEMPRE (elegida o no), para que el árbol no cambie
            // de forma al cambiar de pestaña: si cambia, el AnimatedSize del
            // ItemPill se recrea y el agrandar/achicar salta de golpe en vez de
            // animarse como en Calendario (Victor, 2026-12-17).
            return ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.ancho && c.hasBoundedWidth ? c.maxWidth : double.infinity),
              child: pill,
            );
          }

          final fila = Row(
            key: _claveFila,
            mainAxisSize: widget.ancho ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: widget.ancho ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
            children: [for (var i = 0; i < widget.tabs.length; i++) item(i)],
          );
          // Sin ancho fijo (Calendario) no hay nada que repartir: la fila se
          // achica entera desde afuera, como siempre.
          if (!widget.ancho || !c.hasBoundedWidth) return fila;
          _medirDesborde(c.maxWidth);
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
    // Deslizar el dedo sobre las pestañas cambia de pestaña mientras se mueve,
    // como la barra de abajo (Victor, 2026-12-15).
    return GestureDetector(
      key: _claveZona,
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: puedeArrastrar
          ? (d) {
              _ultimaBarra = widget.indice;
              _seguirBarra(d.localPosition.dx);
            }
          : null,
      onHorizontalDragUpdate: puedeArrastrar ? (d) => _seguirBarra(d.localPosition.dx) : null,
      onHorizontalDragEnd: puedeArrastrar ? (_) => _ultimaBarra = null : null,
      onHorizontalDragCancel: puedeArrastrar ? () => _ultimaBarra = null : null,
      child: pildora,
    );
  }
}

/// Zona de arrastre lateral para cambiar de pestaña siguiendo al dedo, como la
/// barra de abajo (Victor, 2026-12-15). Mientras el dedo se mueve hacia un
/// lado, la pestaña vecina asoma y el contenido la acompaña; al soltar,
/// completa si el arrastre pasa el umbral o es rápido, y si no vuelve a la
/// pestaña de origen.
class ZonaArrastrePestanas extends StatefulWidget {
  const ZonaArrastrePestanas({
    super.key,
    required this.indice,
    required this.cantidad,
    required this.alElegir,
    required this.child,
    this.activo = true,
    this.umbral = 70,
  });

  /// Pestaña que se ve al empezar el gesto (Victor, 2026-12-15).
  final int indice;

  /// Cuántas pestañas hay (Victor, 2026-12-15).
  final int cantidad;

  /// Se llama cuando el dedo elige otra pestaña, incluso antes de soltar
  /// (Victor, 2026-12-15).
  final ValueChanged<int> alElegir;
  final Widget child;

  /// En false el gesto no cambia de pestaña (por ejemplo con el buscador
  /// abierto) (Victor, 2026-12-15).
  final bool activo;

  /// Distancia, en píxeles, para que al soltar quede la pestaña vecina
  /// (Victor, 2026-12-15).
  final double umbral;

  @override
  State<ZonaArrastrePestanas> createState() => _ZonaArrastrePestanasState();
}

class _ZonaArrastrePestanasState extends State<ZonaArrastrePestanas> {
  // Al llegar a esta distancia la vecina ya asoma; al soltar se decide si se
  // queda o vuelve (Victor, 2026-12-15).
  static const _asoma = 30.0;

  int? _origen;
  int? _ultima;
  double _distancia = 0;

  bool get _puede => widget.activo && widget.cantidad > 1;

  void _iniciar(DragStartDetails _) {
    if (!_puede) return;
    _origen = widget.indice;
    _ultima = widget.indice;
    _distancia = 0;
  }

  void _mover(DragUpdateDetails d) {
    final origen = _origen;
    if (origen == null || !_puede) return;
    _distancia += d.delta.dx;
    final maximo = widget.cantidad - 1;
    final candidata = _distancia <= -_asoma
        ? (origen + 1).clamp(0, maximo)
        : _distancia >= _asoma
        ? (origen - 1).clamp(0, maximo)
        : origen;
    if (candidata != _ultima) {
      _ultima = candidata;
      widget.alElegir(candidata);
    }
  }

  void _soltar(double velocidad) {
    final origen = _origen;
    final ultima = _ultima;
    final distancia = _distancia;
    _origen = null;
    _ultima = null;
    _distancia = 0;
    if (origen == null || !_puede) return;
    final califica = distancia.abs() >= widget.umbral || velocidad.abs() >= 450;
    final direccion = distancia + velocidad / 10 < 0 ? 1 : -1;
    final destino = califica ? (origen + direccion).clamp(0, widget.cantidad - 1) : origen;
    if (destino != ultima) widget.alElegir(destino);
  }

  void _cancelar() {
    final origen = _origen;
    final ultima = _ultima;
    _origen = null;
    _ultima = null;
    _distancia = 0;
    if (origen != null && ultima != origen && _puede) widget.alElegir(origen);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onHorizontalDragStart: _puede ? _iniciar : null,
    onHorizontalDragUpdate: _puede ? _mover : null,
    onHorizontalDragEnd: _puede ? (d) => _soltar(d.primaryVelocity ?? 0) : null,
    onHorizontalDragCancel: _puede ? _cancelar : null,
    child: widget.child,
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
