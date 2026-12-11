import 'package:flutter/material.dart';

import 'fondo_pivot.dart';
import 'movimiento.dart';
import 'tema.dart';

/// Subsecciones dentro de una pestaña (Victor, 2026-11-22: en la ficha de
/// emergencia lo último quedaba tapado por la barra de abajo y parecía que no
/// se podía bajar más). La barra de vidrio va encima del contenido; en la
/// pantalla principal de cada pestaña eso está bien, pero en las que se abren
/// encima el final de la lista quedaba debajo. Aquí esas pantallas terminan
/// justo arriba de la barra.
class EspacioBarraAbajo extends StatelessWidget {
  const EspacioBarraAbajo({super.key, this.route, required this.child});

  /// Sin route, la de la pantalla (para rutas propias con PageRouteBuilder).
  final ModalRoute<dynamic>? route;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final r = route ?? ModalRoute.of(context);
    if (r == null || r.isFirst) return child;
    final raiz = Navigator.maybeOf(context, rootNavigator: true);
    if (raiz == null || r.navigator == raiz) return child;
    // Siempre el mismo árbol (Padding + removePadding), aunque el alto sea 0:
    // con el teclado abierto el alto pasa a 0 y, si aquí se devolvía `child`
    // solo, la pantalla se volvía a crear y perdía su estado (bug, Victor
    // 2026-11-27: un medio de pago nuevo no se guardaba).
    final abajo = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: abajo),
      child: MediaQuery.removePadding(context: context, removeBottom: true, child: child),
    );
  }
}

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
