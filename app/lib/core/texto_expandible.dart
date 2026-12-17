import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'movimiento.dart';
import 'tema.dart';

/// Texto de una regla que se corta si es largo (Victor, 2026-12-17): se ven
/// las primeras [maxLineas] líneas y debajo un botón Ver más con chevron.
/// Al abrirlo se ve completo, el botón pasa a Ver menos y el chevron gira
/// hacia arriba. Se usa en las tarjetas de la liga, de equipo y en sus
/// detalles.
class TextoExpandible extends StatefulWidget {
  const TextoExpandible({super.key, required this.texto, this.estilo, this.maxLineas = 5});

  final String texto;
  final TextStyle? estilo;

  /// Cuántas líneas se muestran cuando el texto está largo.
  final int maxLineas;

  @override
  State<TextoExpandible> createState() => _TextoExpandibleState();
}

class _TextoExpandibleState extends State<TextoExpandible> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final estilo = widget.estilo ?? TextStyle(height: 1.4, color: p.texto);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Sin ancho propio no se puede medir el corte; se muestra completo.
        if (!constraints.hasBoundedWidth) return Text(widget.texto, style: estilo);
        final medidor = TextPainter(
          text: TextSpan(text: widget.texto, style: estilo),
          maxLines: widget.maxLineas,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final largo = medidor.didExceedMaxLines;
        medidor.dispose();
        if (!largo) return Text(widget.texto, style: estilo);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedSize(
              duration: Movimiento.medio,
              curve: Movimiento.curva,
              alignment: Alignment.topCenter,
              child: Text(
                widget.texto,
                style: estilo,
                maxLines: _abierto ? null : widget.maxLineas,
                overflow: _abierto ? TextOverflow.visible : TextOverflow.ellipsis,
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36), alignment: Alignment.centerLeft),
                onPressed: () => setState(() => _abierto = !_abierto),
                icon: AnimatedRotation(
                  turns: _abierto ? 0.5 : 0,
                  duration: Movimiento.corto,
                  curve: Movimiento.curva,
                  child: const Icon(Symbols.expand_more_rounded),
                ),
                label: Text(_abierto ? 'Ver menos' : 'Ver más'),
              ),
            ),
          ],
        );
      },
    );
  }
}
