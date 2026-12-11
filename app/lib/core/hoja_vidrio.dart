import 'dart:ui';

import 'package:flutter/material.dart';

import 'tema.dart';

/// Hoja de abajo con vidrio (Victor, 2026-12-09): el fondo se desenfoca de
/// verdad en vez de quedar un color sólido. Se usa para las hojas que solo
/// eligen opciones; lo que se escribe con el teclado va en una subsección.
Future<T?> abrirHoja<T>(BuildContext context, {required WidgetBuilder builder, double? alto}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.pivot.velo.withValues(alpha: 0.35),
    // El tirador lo dibuja la propia hoja de vidrio, si no queda invisible
    // sobre el fondo transparente.
    showDragHandle: false,
    builder: (c) => HojaVidrio(
      alto: alto,
      child: Builder(builder: builder),
    ),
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
    final abajo = MediaQuery.paddingOf(context).bottom;
    // Estilo expresivo (mockup «Hoja de abajo», 2026-12-11): hoja flotante,
    // redonda, de vidrio cálido; las filas elegidas se ven como pill en rojo
    // sutil (ListTile con selected).
    return Padding(
      padding: EdgeInsets.fromLTRB(8, 0, 8, 8 + abajo),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PivotRadios.grande),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: PivotVidrio.desenfoque, sigmaY: PivotVidrio.desenfoque, tileMode: TileMode.mirror),
          child: Container(
            decoration: BoxDecoration(gradient: PivotExpresivo.hoja(p)),
            constraints: alto == null ? null : BoxConstraints(maxHeight: alto!),
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              // Material propio: si no, el color de las filas elegidas queda
              // debajo del vidrio y no se ve.
              child: Material(
                type: MaterialType.transparency,
                child: ListTileTheme(
                  shape: const StadiumBorder(),
                  selectedTileColor: PivotExpresivo.activo(p),
                  selectedColor: PivotExpresivo.sobreActivo(p),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 6),
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(color: p.textoSecundario.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(PivotRadios.chip)),
                        ),
                      ),
                      Flexible(
                        child: Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: child),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
