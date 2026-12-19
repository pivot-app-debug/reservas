import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'fondo_pivot.dart';
import 'movimiento.dart';

/// Avance ondulado del estilo expresivo (Victor, 2026-12-10): la parte hecha
/// es una onda en [color] y lo que falta, una línea recta en [fondo].
/// [valor] va de 0 a 1. Más fina y suave, con un punto al final de lo que
/// falta, como el avance de la música (Victor, 18-12-2026).
class OndaAvance extends StatefulWidget {
  const OndaAvance({super.key, required this.valor, required this.color, required this.fondo, this.alto = 12, this.grosor = 3.5});
  final double valor;
  final Color color, fondo;
  final double alto, grosor;

  @override
  State<OndaAvance> createState() => _OndaAvanceState();
}

/// La onda se desplaza suave mientras hay avance (como el indicador ondulado
/// de Material 3 Expressive, Victor 2026-12-11). Al 100 % o en 0 es una línea
/// recta. Con «reducir animaciones» queda quieta y recta; en los tests
/// (`FondoPivot.moverse = false`) queda quieta.
class _OndaAvanceState extends State<OndaAvance> with SingleTickerProviderStateMixin {
  late final AnimationController _fase = AnimationController(vsync: this, duration: Movimiento.onda);

  bool get _avanza => widget.valor > 0 && widget.valor < 1;

  void _ajustar() {
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_avanza && !quieto && FondoPivot.moverse) {
      if (!_fase.isAnimating) _fase.repeat();
    } else {
      _fase.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(OndaAvance old) {
    super.didUpdateWidget(old);
    _ajustar();
  }

  @override
  void dispose() {
    _fase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.valor.clamp(0, 1).toDouble()),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => TweenAnimationBuilder<double>(
        // La amplitud entra y sale suave (recta al 100 %).
        tween: Tween(end: v > 0 && v < 1 && !quieto ? 1.0 : 0.0),
        duration: Movimiento.largo,
        builder: (_, amp, _) => RepaintBoundary(
          child: AnimatedBuilder(
            animation: _fase,
            builder: (_, _) => CustomPaint(
              size: Size(double.infinity, widget.alto),
              painter: _Onda(v, widget.color, widget.fondo, widget.grosor, fase: _fase.value, amplitud: amp),
            ),
          ),
        ),
      ),
    );
  }
}

class _Onda extends CustomPainter {
  _Onda(this.v, this.color, this.fondo, this.grosor, {this.fase = 0, this.amplitud = 1});
  final double v, grosor;

  /// Desplazamiento de la onda (0 a 1, una onda completa).
  final double fase;

  /// 0 = recta, 1 = onda entera.
  final double amplitud;
  final Color color, fondo;

  @override
  void paint(Canvas canvas, Size size) {
    final medio = size.height / 2;
    // Una onda baja y larga: se mueve suave, sin saltar.
    final amp = math.min(2.6, math.max(0.0, medio - grosor / 2 - 1)) * amplitud;
    final pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round;
    final inicio = grosor / 2, fin = size.width - grosor / 2;
    final corte = inicio + (fin - inicio) * v;
    // Un pequeño espacio entre la onda y la línea, como en el mockup.
    final hueco = v > 0 && v < 1 ? grosor * 2.4 : 0.0;
    if (corte + hueco < fin) {
      canvas.drawLine(Offset(math.min(fin, corte + hueco), medio), Offset(fin, medio), pincel..color = fondo);
      // El punto que marca el final.
      canvas.drawCircle(Offset(fin, medio), grosor * 0.75, Paint()..color = color);
    }
    if (v <= 0) return;
    final onda = Path()..moveTo(inicio, medio - amp * math.sin(-fase * 2 * math.pi));
    const largo = 30.0; // largo de cada onda completa
    for (double x = inicio; x <= corte; x += 1) {
      onda.lineTo(x, medio - amp * math.sin(((x - inicio) / largo - fase) * 2 * math.pi));
    }
    canvas.drawPath(onda, pincel..color = color);
  }

  @override
  bool shouldRepaint(_Onda o) => o.v != v || o.color != color || o.fondo != fondo || o.grosor != grosor || o.fase != fase || o.amplitud != amplitud;
}
