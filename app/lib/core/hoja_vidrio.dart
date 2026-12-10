import 'dart:ui';

import 'package:flutter/material.dart';

import 'tema.dart';

/// Hoja de abajo con vidrio (Victor, 2026-12-09): el fondo se desenfoca de
/// verdad en vez de quedar un color sólido. Se usa para las hojas que solo
/// eligen opciones; lo que se escribe con el teclado va en una subsección.
Future<T?> abrirHoja<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double? alto,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    // El tirador lo dibuja la propia hoja de vidrio, si no queda invisible
    // sobre el fondo transparente.
    showDragHandle: false,
    builder: (c) => HojaVidrio(alto: alto, child: Builder(builder: builder)),
  );
}

/// Cuerpo de una hoja de vidrio: esquinas de arriba, desenfoque de lo que hay
/// detrás, color del fondo al 90 % y su tirador.
class HojaVidrio extends StatelessWidget {
  const HojaVidrio({super.key, required this.child, this.alto});
  final Widget child;
  final double? alto;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return ClipRRect(
      borderRadius: BorderRadius.vertical(top: Radius.circular(PivotRadios.grande)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: PivotVidrio.desenfoque, sigmaY: PivotVidrio.desenfoque, tileMode: TileMode.mirror),
        child: Container(
          color: p.fondo.withValues(alpha: 0.9),
          constraints: alto == null ? null : BoxConstraints(maxHeight: alto!),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.textoSecundario.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Flexible(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
