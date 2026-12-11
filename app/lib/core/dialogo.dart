import 'dart:ui';

import 'package:flutter/material.dart';

import 'tema.dart';

/// Ventanas de Pivot (Victor, 2026-12-11): como las hojas de abajo, vidrio
/// cálido sobre lo de atrás desenfocado, con radio grande (el color y la
/// forma vienen de `dialogTheme`). Mismos parámetros que `showDialog`.
Future<T?> mostrarDialogo<T>({required BuildContext context, required WidgetBuilder builder, bool barrierDismissible = true}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  builder: (c) => DialogoVidrio(child: builder(c)),
);

/// Desenfoca toda la pantalla detrás de la ventana. No toma los toques: tocar
/// fuera sigue cerrando la ventana como siempre.
class DialogoVidrio extends StatelessWidget {
  const DialogoVidrio({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: IgnorePointer(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: ColoredBox(color: PivotExpresivo.veloDialogo(context.pivot).withValues(alpha: 0)),
          ),
        ),
      ),
      child,
    ],
  );
}
