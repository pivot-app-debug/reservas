import 'package:flutter/material.dart';

import 'movimiento.dart';
import 'tema.dart';

/// Sección desplegable (Victor, 2026-12-05): la de Liga (Mirlxs, Quindes,
/// «Más sobre la liga») para usar en cualquier pantalla. Título a la
/// izquierda, número opcional, flecha que gira y contenido que se pliega.
/// Ver DISENO.md.
class SeccionDesplegable extends StatefulWidget {
  const SeccionDesplegable({super.key, required this.titulo, required this.hijo, this.cantidad, this.abierta = false, this.accion});
  final String titulo;
  final Widget hijo;
  final int? cantidad;

  /// Si empieza abierta.
  final bool abierta;

  /// Botón opcional a la derecha del título (por ejemplo «Crear»).
  final Widget? accion;

  @override
  State<SeccionDesplegable> createState() => _SeccionDesplegableState();
}

class _SeccionDesplegableState extends State<SeccionDesplegable> {
  late bool _abierta = widget.abierta;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            duration: Movimiento.largo,
            curve: Movimiento.curva,
            decoration: BoxDecoration(
              color: _abierta ? p.tarjeta : p.fondo,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              border: Border.all(color: _abierta ? p.tarjeta : p.suave),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                onTap: () => setState(() => _abierta = !_abierta),
                child: SizedBox(
                  height: 48,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14, right: 8),
                    child: Row(
                      children: [
                        AnimatedDefaultTextStyle(
                          duration: Movimiento.largo,
                          style: Theme.of(context).textTheme.titleMedium!
                              .copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: _abierta ? p.texto : p.textoSecundario),
                          child: Text(widget.titulo),
                        ),
                        if (widget.cantidad != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                            decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                            child: Text(
                              '${widget.cantidad}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.sobreSuave),
                            ),
                          ),
                        ],
                        const Spacer(),
                        ?widget.accion,
                        AnimatedRotation(
                          turns: _abierta ? 0.5 : 0,
                          duration: Movimiento.medio,
                          child: Icon(Icons.expand_more_rounded, color: p.textoSecundario),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: Movimiento.largo,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: _abierta ? Padding(padding: const EdgeInsets.only(top: 8), child: widget.hijo) : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}
