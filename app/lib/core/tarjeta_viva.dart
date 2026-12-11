import 'package:flutter/material.dart';

import 'tema.dart';

/// Reflejo vivo de las tarjetas de color (Victor, 2026-12-11): un brillo
/// muy suave encima de la tarjeta que se corre según dónde está en la
/// pantalla, así al hacer scroll se siente como luz sobre vidrio. Solo se
/// repinta el brillo (no la tarjeta ni su contenido) y nada cambia de tamaño.
class TarjetaViva extends StatefulWidget {
  const TarjetaViva({super.key, required this.child, required this.radio});
  final Widget child;
  final BorderRadius radio;

  @override
  State<TarjetaViva> createState() => _TarjetaVivaState();
}

class _TarjetaVivaState extends State<TarjetaViva> {
  ScrollPosition? _pos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pos = Scrollable.maybeOf(context)?.position;
  }

  /// Dónde está el centro de la tarjeta en la pantalla (0 arriba, 1 abajo).
  double _lugar() {
    final caja = context.findRenderObject();
    if (caja is! RenderBox || !caja.hasSize || !caja.attached) return 0.5;
    final alto = MediaQuery.sizeOf(context).height;
    if (alto <= 0) return 0.5;
    final y = caja.localToGlobal(Offset(0, caja.size.height / 2)).dy;
    return (y / alto).clamp(-0.2, 1.2);
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _Reflejo(lugar: _lugar, color: PivotExpresivo.reflejoTarjeta(context.pivot), radio: widget.radio, repaint: _pos),
    child: widget.child,
  );
}

class _Reflejo extends CustomPainter {
  _Reflejo({required this.lugar, required this.color, required this.radio, super.repaint});
  final double Function() lugar;
  final Color color;
  final BorderRadius radio;

  @override
  void paint(Canvas canvas, Size size) {
    final t = lugar();
    final r = Offset.zero & size;
    // El brillo baja en diagonal a medida que la tarjeta sube en la pantalla.
    final centro = Offset(size.width * (0.85 - 0.7 * t), size.height * (1.3 - 1.6 * t));
    final radioBrillo = size.width * 0.9;
    canvas.save();
    canvas.clipRRect(radio.toRRect(r));
    canvas.drawRect(
      r,
      Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: centro, radius: radioBrillo)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Reflejo o) => o.color != color || o.radio != radio;
}
