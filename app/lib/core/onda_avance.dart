import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Avance ondulado del estilo expresivo (Victor, 2026-12-10): la parte hecha
/// es una onda en [color] y lo que falta, una línea recta en [fondo].
/// [valor] va de 0 a 1.
class OndaAvance extends StatelessWidget {
  const OndaAvance({super.key, required this.valor, required this.color, required this.fondo, this.alto = 16, this.grosor = 5});
  final double valor;
  final Color color, fondo;
  final double alto, grosor;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: valor.clamp(0, 1).toDouble()),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => CustomPaint(size: Size(double.infinity, alto), painter: _Onda(v, color, fondo, grosor)),
    );
  }
}

class _Onda extends CustomPainter {
  _Onda(this.v, this.color, this.fondo, this.grosor);
  final double v, grosor;
  final Color color, fondo;

  @override
  void paint(Canvas canvas, Size size) {
    final medio = size.height / 2;
    final amp = math.max(0.0, medio - grosor / 2 - 1);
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
    }
    if (v <= 0) return;
    final onda = Path()..moveTo(inicio, medio);
    const largo = 20.0; // largo de cada onda completa
    for (double x = inicio; x <= corte; x += 1) {
      onda.lineTo(x, medio - amp * math.sin((x - inicio) / largo * 2 * math.pi));
    }
    canvas.drawPath(onda, pincel..color = color);
  }

  @override
  bool shouldRepaint(_Onda o) => o.v != v || o.color != color || o.fondo != fondo || o.grosor != grosor;
}
