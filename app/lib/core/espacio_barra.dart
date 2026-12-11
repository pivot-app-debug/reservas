import 'package:flutter/material.dart';

import 'fondo_pivot.dart';
import 'movimiento.dart';
import 'tema.dart';

/// Pantallas que se abren dentro de una pestaña (Victor, 2026-12-11 noche,
/// definición global de navegación): el contenido llega hasta el borde de la
/// pantalla y pasa por detrás de la barra de abajo, igual que en la pantalla
/// principal de cada pestaña. La barra tapa con su copia del fondo
/// (`FondoCopia`) y no queda un corte sólido. `MediaQuery.padding.bottom`
/// sigue diciendo cuánto mide la barra: lo usan [aireAbajo], `SafeArea` y el
/// botón flotante para quedar encima.
///
/// Antes (hasta el 11/12) esta pieza encogía la pantalla hasta el borde de
/// arriba de la barra, y por eso el contenido se cortaba de golpe ahí
/// (detalle de eventos, fiestas, Reglamento).
class EspacioBarraAbajo extends StatelessWidget {
  const EspacioBarraAbajo({super.key, this.route, required this.child});

  /// Sin route, la de la pantalla (para rutas propias con PageRouteBuilder).
  final ModalRoute<dynamic>? route;
  final Widget child;

  // Siempre el mismo árbol: con el teclado abierto la pantalla no se vuelve a
  // crear ni pierde su estado (bug, Victor 2026-11-27: un medio de pago nuevo
  // no se guardaba).
  @override
  Widget build(BuildContext context) => KeyedSubtree(child: child);
}

/// Aire al final de una lista para que lo último quede encima de la barra de
/// abajo (o del botón fijo de la pantalla) y del botón flotante. Úsalo como
/// padding de abajo de todo scroll de pantalla.
double aireAbajo(BuildContext context) => MediaQuery.paddingOf(context).bottom + 72;

/// La transición de siempre, con [EspacioBarraAbajo] para cada pantalla.
class TransicionConBarra extends PageTransitionsBuilder {
  const TransicionConBarra(this.base);
  final PageTransitionsBuilder base;

  @override
  Duration get transitionDuration => base.transitionDuration;

  @override
  Duration get reverseTransitionDuration => base.reverseTransitionDuration;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      base.buildTransitions(
        route,
        context,
        animation,
        secondaryAnimation,
        FondoPivot(
          child: EspacioBarraAbajo(route: route, child: child),
        ),
      );
}

/// Transición entre pantallas de Pivot (Victor, 2026-12-11): la pantalla
/// nueva entra deslizándose desde la derecha, opaca (con su `FondoPivot`), y
/// tapa a la anterior, que se corre un poco a la izquierda y se oscurece.
/// Nunca hay dos pantallas a medio fundir a la vez (con el fundido de Android
/// se veían las dos superpuestas). Al volver, lo mismo al revés.
class TransicionPivot extends PageTransitionsBuilder {
  const TransicionPivot();

  @override
  Duration get transitionDuration => Movimiento.pantalla;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      DeslizarPagina(animacion: animation, secundaria: secondaryAnimation, child: child);
}

/// El movimiento de [TransicionPivot], para usarlo también en rutas propias.
class DeslizarPagina extends StatelessWidget {
  const DeslizarPagina({super.key, required this.animacion, required this.secundaria, required this.child});
  final Animation<double> animacion, secundaria;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final entra = CurvedAnimation(parent: animacion, curve: Curves.easeOutQuart, reverseCurve: Curves.easeInCubic);
    final tapa = CurvedAnimation(parent: secundaria, curve: Curves.easeOutQuart, reverseCurve: Curves.easeInCubic);
    final velo = PivotExpresivo.veloTransicion(context.pivot);
    return SlideTransition(
      position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(entra),
      child: SlideTransition(
        position: Tween(begin: Offset.zero, end: const Offset(-0.22, 0)).animate(tapa),
        child: DecoratedBox(
          // Sombra en el borde izquierdo mientras entra: separa las dos pantallas.
          decoration: BoxDecoration(boxShadow: [BoxShadow(color: PivotExpresivo.sombra(context.pivot), blurRadius: 24)]),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              child,
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: tapa,
                    builder: (context, _) => tapa.value == 0 ? const SizedBox.shrink() : ColoredBox(color: velo.withValues(alpha: velo.a * tapa.value)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ruta de Pivot para pantallas abiertas con su propia ruta (en vez de un
/// `PageRouteBuilder` suelto): misma transición, fondo opaco y espacio para
/// la barra de abajo.
class RutaPivot<T> extends PageRoute<T> {
  RutaPivot({required this.builder, super.settings, super.fullscreenDialog});
  final WidgetBuilder builder;

  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  bool get opaque => true;
  @override
  Duration get transitionDuration => Movimiento.pantalla;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => builder(context);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => DeslizarPagina(
    animacion: animation,
    secundaria: secondaryAnimation,
    child: FondoPivot(
      child: EspacioBarraAbajo(route: this, child: child),
    ),
  );
}

/// Botón fijo abajo de una pantalla (Guardar, Siguiente, Confirmar…). Va en
/// `Scaffold.bottomNavigationBar` (Victor, 2026-12-11 noche: definición global
/// de navegación). No tiene fondo propio: una copia del fondo de la pantalla
/// (`FondoCopia`) tapa desde el borde de abajo hasta el borde de arriba de la
/// barra y se desvanece [fundido] píxeles más arriba, sobre el contenido. Así
/// no queda un corte sólido ni una franja de otro color.
class BarraAbajo extends StatelessWidget {
  const BarraAbajo({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 12)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Alto del desvanecido sobre el contenido.
  static const fundido = 28.0;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned(
        left: 0,
        right: 0,
        top: -fundido,
        bottom: 0,
        child: LayoutBuilder(
          builder: (context, c) => FondoCopia(desdeAbajo: true, solido: c.maxHeight - fundido, fundido: fundido),
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(padding: padding, child: child),
      ),
    ],
  );
}
