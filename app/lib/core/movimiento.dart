import 'dart:math' as math;

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Movimiento de toda la app (Victor, 2026-12-05): duraciones, curvas y
/// transiciones en un solo lugar. Cambiar algo aquí lo cambia en todas las
/// pantallas. Ver DISENO.md.
abstract final class Movimiento {
  /// Cambios chicos: un ícono, un color, un contador.
  static const corto = Duration(milliseconds: 200);

  /// Lo normal: abrir o cerrar un bloque, cambiar de pestaña o de filtro.
  static const medio = Duration(milliseconds: 240);

  /// Cambios grandes: pasos de un asistente, pantallas completas.
  static const largo = Duration(milliseconds: 300);

  /// Curva de toda la app.
  /// Brillos del fondo (FondoPivot): ida y vuelta lenta, y el deslizamiento
  /// al cambiar de sección.
  static const derivaFondo = Duration(seconds: 18);
  static const cambioFondo = Duration(milliseconds: 900);

  /// Entrar o salir de una pantalla (`TransicionPivot`).
  static const pantalla = Duration(milliseconds: 340);

  /// Brillo que recorre los esqueletos de carga.
  static const brilloEsqueleto = Duration(milliseconds: 1600);

  /// Una vuelta de la onda de avance (`OndaAvance`).
  static const onda = Duration(milliseconds: 1500);

  static const curva = Curves.easeOutCubic;

  /// Curva de salida (lo que se va).
  static const curvaSalida = Curves.easeInCubic;

  /// Fundido con un leve deslizamiento: para cambiar contenido en el lugar.
  static Widget fundido(Widget hijo, Animation<double> a) => FadeTransition(
    opacity: a,
    child: SlideTransition(
      position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: curva)),
      child: hijo,
    ),
  );

  /// Pasos de un asistente: sale uno y después entra el otro (eje horizontal).
  static Widget pasoAsistente(Widget hijo, Animation<double> a, Animation<double> a2) => SharedAxisTransition(
    animation: a,
    secondaryAnimation: a2,
    transitionType: SharedAxisTransitionType.horizontal,
    fillColor: Colors.transparent,
    child: hijo,
  );

  /// Cambiar entre vistas del mismo nivel (pestañas, grupos): sale y entra.
  static Widget cambioVista(Widget hijo, Animation<double> a, Animation<double> a2) =>
      FadeThroughTransition(animation: a, secondaryAnimation: a2, fillColor: Colors.transparent, child: hijo);

  /// Abrir o cerrar un bloque plegable.
  static Widget plegable(Widget hijo, Animation<double> a) => FadeTransition(
    opacity: a,
    child: SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: hijo),
  );
}

/// Plegar o desplegar sin saltos (Victor, 2026-12-06): el contenido se queda
/// dibujado mientras se cierra, recortado y con fundido, en lugar de
/// desaparecer de golpe y después achicar una caja vacía.
class Plegable extends StatelessWidget {
  const Plegable({super.key, required this.abierto, required this.child});
  final bool abierto;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: abierto ? 1 : 0),
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      child: child,
      builder: (_, v, hijo) => v == 0
          ? const SizedBox(width: double.infinity)
          : ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: v,
                child: Opacity(opacity: v, child: hijo),
              ),
            ),
    );
  }
}

/// Plegar o desplegar un sliver sin saltos (Victor, 2026-12-16): igual que
/// [Plegable], pero para un trozo de lista. El hijo se queda montado mientras
/// se cierra y se recorta a la altura que va bajando.
class SliverPlegable extends SingleChildRenderObjectWidget {
  const SliverPlegable({super.key, required this.factor, super.child, this.desplazamientoPintado = 0});
  final double factor;

  /// Cuánto se dibuja el sliver más arriba (o abajo) sin cambiar su lugar en
  /// la lista. Lo usa el contenido que se está yendo cuando la sección cambia
  /// de lugar (Victor, 2026-12-17).
  final double desplazamientoPintado;

  @override
  RenderSliverPlegable createRenderObject(BuildContext context) => RenderSliverPlegable(factor, desplazamientoPintado: desplazamientoPintado);

  @override
  void updateRenderObject(BuildContext context, RenderSliverPlegable renderObject) {
    renderObject.factor = factor;
    renderObject.desplazamientoPintado = desplazamientoPintado;
  }
}

/// Aplica [SliverPlegable] a su sliver hijo.
class RenderSliverPlegable extends RenderProxySliver {
  RenderSliverPlegable(double factor, {double desplazamientoPintado = 0}) : _factor = factor.clamp(0.0, 1.0), _pintado = desplazamientoPintado;

  double _factor;
  double get factor => _factor;
  set factor(double value) {
    final nuevo = value.clamp(0.0, 1.0);
    if (nuevo == _factor) return;
    _factor = nuevo;
    markNeedsLayout();
    markNeedsPaint();
  }

  double _pintado;

  /// Cuánto se dibuja el sliver más arriba (o abajo) sin cambiar su lugar en
  /// la lista. Lo usa el contenido que se está yendo cuando la sección cambia
  /// de lugar (Victor, 2026-12-17).
  double get desplazamientoPintado => _pintado;
  set desplazamientoPintado(double value) {
    if (value == _pintado) return;
    _pintado = value;
    markNeedsPaint();
  }

  @override
  void performLayout() {
    final hijo = child;
    if (hijo == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    hijo.layout(constraints, parentUsesSize: true);
    final g = hijo.geometry!;
    if (_factor <= 0 || g.scrollExtent <= 0) {
      geometry = SliverGeometry.zero;
      return;
    }
    final paintExtent = math.min(g.paintExtent * _factor, constraints.remainingPaintExtent);
    final layoutExtent = math.min(g.layoutExtent * _factor, paintExtent);
    geometry = g.copyWith(
      scrollExtent: g.scrollExtent * _factor,
      paintExtent: paintExtent,
      layoutExtent: layoutExtent,
      maxPaintExtent: math.max(g.maxPaintExtent * _factor, paintExtent),
      hitTestExtent: math.min(g.hitTestExtent * _factor, paintExtent),
      cacheExtent: g.cacheExtent * _factor,
      visible: g.visible && paintExtent > 0,
      hasVisualOverflow: true,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final hijo = child;
    if (hijo == null || _factor <= 0 || geometry == null || !geometry!.visible || geometry!.paintExtent <= 0) return;
    final desplazado = offset + Offset(0, _pintado);
    context.pushClipRect(
      needsCompositing,
      desplazado,
      Rect.fromLTWH(0, 0, constraints.crossAxisExtent, geometry!.paintExtent),
      (context, offset) => context.paintChild(hijo, offset),
    );
  }

  @override
  bool hitTestChildren(SliverHitTestResult result, {required double mainAxisPosition, required double crossAxisPosition}) {
    final y = mainAxisPosition - _pintado;
    if (y < 0 || y > (geometry?.hitTestExtent ?? 0)) return false;
    return super.hitTestChildren(result, mainAxisPosition: y, crossAxisPosition: crossAxisPosition);
  }
}
