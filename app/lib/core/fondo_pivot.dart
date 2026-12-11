import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'movimiento.dart';
import 'navegacion.dart';
import 'tema.dart';

/// Fondo de cada pantalla (estilo expresivo, Victor 2026-12-10): el color de
/// la página con dos brillos difusos de la marca que se mueven despacio, se
/// corren un poco al hacer scroll y se reacomodan al cambiar de sección. Da
/// profundidad detrás de las barras de vidrio. Va en `TransicionConBarra`,
/// así lo tiene toda pantalla sin tocarla.
class FondoPivot extends StatefulWidget {
  const FondoPivot({super.key, required this.child});
  final Widget child;

  /// En los tests va quieto (un movimiento sin fin no deja terminar
  /// `pumpAndSettle`): lo apaga test/flutter_test_config.dart.
  static bool moverse = true;

  @override
  State<FondoPivot> createState() => _FondoPivotState();
}

class _FondoPivotState extends State<FondoPivot> with SingleTickerProviderStateMixin {
  late final AnimationController _deriva = AnimationController(vsync: this, duration: Movimiento.derivaFondo);
  final _scroll = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    if (FondoPivot.moverse) _deriva.repeat(reverse: true);
  }

  @override
  void dispose() {
    _deriva.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool _alScroll(ScrollNotification n) {
    if (n.metrics.axis == Axis.vertical && n.depth == 0) _scroll.value = n.metrics.pixels.clamp(0, 2000).toDouble();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final fondo = RepaintBoundary(
      child: ValueListenableBuilder<String>(
        valueListenable: Navegacion.pestanaActual,
        builder: (context, seccion, _) => TweenAnimationBuilder<double>(
          // Cada sección deja los brillos en otro lugar; al cambiar, se deslizan.
          tween: Tween(end: (seccion.hashCode % 7) / 7),
          duration: Movimiento.cambioFondo,
          curve: Curves.easeInOutCubic,
          builder: (context, lugar, _) => AnimatedBuilder(
            animation: Listenable.merge([_deriva, _scroll]),
            builder: (context, _) => CustomPaint(
              painter: _Brillos(
                t: quieto ? 0.5 : Curves.easeInOutSine.transform(_deriva.value),
                lugar: lugar,
                scroll: _scroll.value,
                color1: PivotExpresivo.brilloFondo(p),
                color2: PivotExpresivo.brilloFondo2(p),
              ),
            ),
          ),
        ),
      ),
    );
    return ColoredBox(
      color: p.fondo,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(child: IgnorePointer(child: fondo)),
          NotificationListener<ScrollNotification>(onNotification: _alScroll, child: widget.child),
        ],
      ),
    );
  }
}

class _Brillos extends CustomPainter {
  _Brillos({required this.t, required this.lugar, required this.scroll, required this.color1, required this.color2});
  final double t, lugar, scroll;
  final Color color1, color2;

  void _mancha(Canvas c, Offset centro, double radio, Color color) {
    c.drawCircle(
      centro,
      radio,
      Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: centro, radius: radio)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final a = lugar * math.pi * 2;
    final par = scroll * 0.12;
    _mancha(canvas, Offset(w * (0.1 + 0.15 * math.cos(a)) + 46 * t, h * 0.06 + 38 * t - par), w * 0.75, color1);
    _mancha(canvas, Offset(w * (0.9 - 0.15 * math.sin(a)) - 40 * t, h * 0.62 - 30 * t - par * 0.5), w * 0.7, color2);
  }

  @override
  bool shouldRepaint(_Brillos o) => o.t != t || o.lugar != lugar || o.scroll != scroll || o.color1 != color1 || o.color2 != color2;
}
