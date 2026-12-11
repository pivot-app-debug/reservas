import 'dart:ui';

import 'package:flutter/material.dart';

import 'tema.dart';

/// Piezas flotantes del estilo expresivo (Victor, 2026-12-10; mockups en el
/// lienzo «Pivot — estilo nuevo»). Las barras de arriba dejan de ser una
/// franja: cada control flota en un pill de vidrio y el contenido pasa por
/// detrás. Ver DISENO.md, sección 0.

/// Pill de vidrio: fondo oscuro translúcido, desenfoque, tinte cálido muy
/// suave y sombra. Sin línea de luz en el borde.
class PillFlotante extends StatelessWidget {
  const PillFlotante({super.key, required this.child, this.alto = 48, this.padding = EdgeInsets.zero, this.circulo = false});
  final Widget child;
  final double alto;
  final EdgeInsetsGeometry padding;

  /// Botón redondo (ancho = alto).
  final bool circulo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final radio = BorderRadius.circular(alto / 2);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radio,
        boxShadow: [BoxShadow(color: PivotExpresivo.sombra(p), blurRadius: 26, offset: const Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: radio,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: PivotVidrio.desenfoque, sigmaY: PivotVidrio.desenfoque),
          child: DecoratedBox(
            decoration: BoxDecoration(color: PivotExpresivo.vidrio(p), gradient: PivotExpresivo.tinte(p)),
            child: SizedBox(
              height: alto,
              width: circulo ? alto : null,
              child: Padding(
                padding: padding,
                child: Center(widthFactor: circulo ? null : 1, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón de ícono redondo para usar dentro de un [PillFlotante].
class IconoFlotante extends StatelessWidget {
  const IconoFlotante({super.key, required this.icono, required this.alTocar, this.tooltip});
  final Widget icono;
  final VoidCallback? alTocar;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: alTocar,
    icon: icono,
    color: context.pivot.texto,
    constraints: const BoxConstraints.tightFor(width: 42, height: 42),
    padding: EdgeInsets.zero,
    style: IconButton.styleFrom(shape: const CircleBorder()),
  );
}

/// Velo de arriba: el contenido se desvanece contra el borde superior
/// para que los pills se lean sin una franja sólida.
class VeloArriba extends StatelessWidget {
  const VeloArriba({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final f = context.pivot.fondo;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [f.withValues(alpha: 0.92), f.withValues(alpha: 0.6), f.withValues(alpha: 0)],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: child,
    );
  }
}
