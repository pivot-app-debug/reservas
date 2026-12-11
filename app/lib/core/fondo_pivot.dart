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

  /// Deriva de los brillos según el reloj, no según cuándo se abrió cada
  /// pantalla: así todos los fondos (y sus copias bajo las navs) van iguales.
  static double deriva(bool quieto) {
    if (quieto || !moverse) return 0.5;
    final ciclo = Movimiento.derivaFondo.inMilliseconds;
    final x = (DateTime.now().millisecondsSinceEpoch % (2 * ciclo)) / ciclo;
    return Curves.easeInOutSine.transform(x <= 1 ? x : 2 - x);
  }

  @override
  State<FondoPivot> createState() => _FondoPivotState();
}

class _FondoPivotState extends State<FondoPivot> with SingleTickerProviderStateMixin {
  late final AnimationController _deriva = AnimationController(vsync: this, duration: Movimiento.derivaFondo);
  final _scroll = ValueNotifier<double>(0);
  final _caja = GlobalKey();
  double _lugar = 0;
  bool _quieto = false;
  Listenable get _repinte => Listenable.merge([_deriva, _scroll]);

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
    final quieto = _quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final fondo = RepaintBoundary(
      child: ValueListenableBuilder<String>(
        valueListenable: Navegacion.pestanaActual,
        builder: (context, seccion, _) => TweenAnimationBuilder<double>(
          // Cada sección deja los brillos en otro lugar; al cambiar, se deslizan.
          tween: Tween(end: (seccion.hashCode % 7) / 7),
          duration: Movimiento.cambioFondo,
          curve: Curves.easeInOutCubic,
          builder: (context, lugar, _) => AnimatedBuilder(
            animation: _repinte,
            builder: (context, _) => CustomPaint(
              painter: _Brillos(
                t: FondoPivot.deriva(quieto),
                lugar: _lugar = lugar,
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
      key: _caja,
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

/// Copia del fondo de la pantalla bajo las navs (Victor, 2026-12-11): desde el
/// borde de la pantalla hasta la mitad de los botones el contenido ya no se
/// ve, y de ahí se desvanece hasta el borde de los botones. Pinta el mismo
/// color y los mismos brillos que el `FondoPivot` de la pantalla, en el mismo
/// lugar, así no se nota una franja.
class FondoCopia extends StatelessWidget {
  const FondoCopia({super.key, required this.solido, required this.fundido, this.desdeAbajo = false});

  /// Píxeles desde el borde (arriba, o abajo con [desdeAbajo]) que se tapan del todo.
  final double solido;

  /// Píxeles que siguen, donde se desvanece.
  final double fundido;
  final bool desdeAbajo;

  @override
  Widget build(BuildContext context) {
    final st = context.findAncestorStateOfType<_FondoPivotState>();
    final p = context.pivot;
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _Copia(
          fondo: st,
          yo: context as Element,
          base: p.fondo,
          color1: PivotExpresivo.brilloFondo(p),
          color2: PivotExpresivo.brilloFondo2(p),
          solido: solido,
          fundido: fundido,
          desdeAbajo: desdeAbajo,
        ),
      ),
    );
  }
}

class _Copia extends CustomPainter {
  _Copia({
    required this.fondo,
    required this.yo,
    required this.base,
    required this.color1,
    required this.color2,
    required this.solido,
    required this.fundido,
    required this.desdeAbajo,
  }) : super(repaint: fondo?._repinte);
  final _FondoPivotState? fondo;
  final Element yo;
  final Color base, color1, color2;
  final double solido, fundido;
  final bool desdeAbajo;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.height <= 0) return;
    final r = Offset.zero & size;
    canvas.saveLayer(r, Paint());
    canvas.drawRect(r, Paint()..color = base);
    final cajaFondo = fondo?._caja.currentContext?.findRenderObject();
    final miCaja = yo.findRenderObject();
    if (fondo != null && cajaFondo is RenderBox && miCaja is RenderBox && cajaFondo.attached && miCaja.attached) {
      final o = MatrixUtils.transformPoint(miCaja.getTransformTo(cajaFondo), Offset.zero);
      canvas.save();
      canvas.translate(-o.dx, -o.dy);
      _Brillos(
        t: FondoPivot.deriva(fondo!._quieto),
        lugar: fondo!._lugar,
        scroll: fondo!._scroll.value,
        color1: color1,
        color2: color2,
      ).paint(canvas, cajaFondo.size);
      canvas.restore();
    }
    final h = size.height;
    final a = (solido / h).clamp(0.0, 1.0);
    final b = ((solido + fundido) / h).clamp(a, 1.0);
    canvas.drawRect(
      r,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = LinearGradient(
          begin: desdeAbajo ? Alignment.bottomCenter : Alignment.topCenter,
          end: desdeAbajo ? Alignment.topCenter : Alignment.bottomCenter,
          colors: [base, base, base.withValues(alpha: 0)],
          stops: [0, a, b],
        ).createShader(r),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Copia o) =>
      o.fondo != fondo || o.base != base || o.solido != solido || o.fundido != fundido || o.desdeAbajo != desdeAbajo || o.color1 != color1;
}
